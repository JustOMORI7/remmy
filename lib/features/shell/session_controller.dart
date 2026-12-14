import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/storage/preferences_store.dart';
import '../../core/storage/secure_token_store.dart';
import '../../core/utils/instance_url.dart';
import '../../data/models/account.dart';
import '../../data/models/site.dart';
import '../../data/repositories/lemmy_repository.dart';

/// Owns instance configuration, the account list, the active authenticated
/// session and secure token persistence. No password is ever stored.
///
/// Signing out removes the active account entirely (entry + token).
/// Accounts whose token the instance no longer accepts are discarded the
/// same way, without touching other accounts.
class SessionController extends ChangeNotifier {
  SessionController({
    required LemmyRepository repository,
    required ApiClient apiClient,
    required PreferencesStore preferences,
    required SecureTokenStore tokenStore,
  })  : _repository = repository,
        _api = apiClient,
        _preferences = preferences,
        _tokenStore = tokenStore {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final LemmyRepository _repository;
  final ApiClient _api;
  final PreferencesStore _preferences;
  final SecureTokenStore _tokenStore;

  bool _initializing = true;
  bool _onboardingComplete = false;
  String? _instanceUrl;
  String? _startupError;
  String? _profileError;
  SiteInfo? _site;
  MyUser? _myUser;
  String? _token;
  UnreadCount _unread = UnreadCount();
  bool _sessionExpired = false;

  List<Account> _accounts = <Account>[];
  String? _activeAccountId;

  bool get isInitializing => _initializing;
  bool get onboardingComplete => _onboardingComplete;
  String? get instanceUrl => _instanceUrl;
  String get instanceHost =>
      _instanceUrl == null ? '' : InstanceUrl.hostOf(_instanceUrl!);
  String? get startupError => _startupError;
  String? get profileError => _profileError;
  SiteInfo? get site => _site;
  MyUser? get myUser => _myUser;
  bool get isAuthenticated => _token != null;
  UnreadCount get unread => _unread;
  bool get sessionExpired => _sessionExpired;

  bool get hasInstance => _instanceUrl != null;

  /// All stored accounts (metadata only; tokens stay in secure storage).
  List<Account> get accounts => List.unmodifiable(_accounts);

  String? get activeAccountId => _activeAccountId;

  Account? get activeAccount {
    for (final account in _accounts) {
      if (account.id == _activeAccountId) return account;
    }
    return null;
  }

  /// The active account's token, for the live notification service.
  String? get activeToken => _token;

  bool get hasMultipleAccounts => _accounts.length > 1;
  bool isActiveAccount(String accountId) => accountId == _activeAccountId;

  Future<void> bootstrap() async {
    _initializing = true;
    notifyListeners();

    String? token;
    try {
      final legacyInstance = await _preferences.readInstanceUrl();
      _onboardingComplete = await _preferences.readOnboardingComplete();
      final stored = await _preferences.readAccounts();
      _accounts = stored.accounts;
      _activeAccountId = stored.activeId;

      if (_accounts.isEmpty &&
          legacyInstance != null &&
          legacyInstance.isNotEmpty) {
        // Legacy single-account install: migrate in place. The default
        // account keeps the legacy token key, so nothing is copied.
        final legacyToken =
            await _tokenStore.readTokenForAccount(Account.defaultAccountId);
        final normalized =
            InstanceUrl.tryNormalize(legacyInstance) ?? legacyInstance;
        if (legacyToken != null && legacyToken.isNotEmpty) {
          _accounts = <Account>[
            Account(
              id: Account.defaultAccountId,
              instanceUrl: normalized,
              username: '',
            ),
          ];
          _activeAccountId = Account.defaultAccountId;
        }
        _instanceUrl = normalized;
      } else if (_activeAccountId != null) {
        _instanceUrl = activeAccount?.instanceUrl;
      }
      _instanceUrl ??= (legacyInstance != null && legacyInstance.isNotEmpty)
          ? (InstanceUrl.tryNormalize(legacyInstance) ?? legacyInstance)
          : null;

      if (_instanceUrl != null) {
        _api.configure(_instanceUrl!);
        final activeId = _activeAccountId;
        if (activeId != null) {
          token = await _tokenStore.readTokenForAccount(activeId);
          if (token != null && token.isNotEmpty) {
            _token = token;
            _api.setToken(token);
          }
        }
        try {
          final response = await _repository.getSite();
          _site = response.site;
          _myUser = response.myUser;
          if (_token != null && _myUser == null) {
            // Stored token no longer recognised: drop only this account.
            await _dropActiveAccount();
          } else if (_myUser != null) {
            _syncActiveAccountFromUser(_myUser!);
          }
          _startupError = null;
        } on ApiException catch (error) {
          _startupError = error.message;
        }
        await _persistAccounts();
      } else {
        _onboardingComplete = false;
      }
    } on Object catch (error) {
      _startupError = ApiException.friendly(error);
    }

    _initializing = false;
    notifyListeners();

    if (token != null && _token != null) {
      unawaited(refreshUnreadCounts());
    }
  }

  /// Connects to an instance without changing the onboarding flag. The user
  /// can then browse anonymously or sign in. Stored accounts on other
  /// instances are kept; the active account becomes anonymous here.
  Future<SiteInfo> connectToInstance(String input) async {
    final normalized = InstanceUrl.normalize(input);
    final previousInstance = _instanceUrl;
    final previousSite = _site;
    final previousUser = _myUser;
    final previousToken = _token;
    final previousActiveId = _activeAccountId;
    final previousAccounts = List<Account>.of(_accounts);
    final changed = _instanceUrl != null && _instanceUrl != normalized;

    if (changed && previousActiveId != null) {
      // Anonymous on the new instance; the old account stays stored.
      _activeAccountId = null;
      _token = null;
      _api.setToken(null);
      _myUser = null;
      _unread = const UnreadCount();
    }
    _site = null;
    _myUser = previousActiveId == null || !changed ? _myUser : null;

    _api.configure(normalized);
    _repository.clearCache();
    try {
      final response = await _repository.getSite();
      _instanceUrl = normalized;
      _site = response.site;
      // Only an anonymous connect replaces the user view.
      _myUser = _activeAccountId == null ? null : (response.myUser ?? _myUser);
      _startupError = null;
      _profileError = null;
      await _preferences.writeInstanceUrl(normalized);
      await _persistAccounts();
      notifyListeners();
      return response.site;
    } on Object {
      // Restore the previous working configuration if the new instance failed.
      if (previousInstance != null) {
        _api.configure(previousInstance);
      }
      _instanceUrl = previousInstance;
      _site = previousSite;
      _myUser = previousUser;
      _activeAccountId = previousActiveId;
      _accounts = previousAccounts;
      if (previousToken != null) {
        _token = previousToken;
        _api.setToken(previousToken);
      } else {
        _token = null;
        _api.setToken(null);
      }
      _repository.clearCache();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> completeOnboarding() async {
    _onboardingComplete = true;
    await _preferences.writeOnboardingComplete(true);
    notifyListeners();
  }

  /// Signs in on [instanceUrl] (defaults to the active instance) and makes
  /// that account active. Used both for the normal sign-in and for adding
  /// an account on another instance; on failure the previous configuration
  /// is restored exactly.
  Future<void> signIn({
    required String usernameOrEmail,
    required String password,
    String? totpToken,
    String? instanceUrl,
  }) async {
    final normalizedInput = instanceUrl ?? _instanceUrl;
    if (normalizedInput == null || normalizedInput.isEmpty) {
      throw const ApiException('Connect to an instance first.');
    }
    final target = InstanceUrl.normalize(normalizedInput);

    final previousInstance = _instanceUrl;
    final previousSite = _site;
    final previousUser = _myUser;
    final previousToken = _token;
    final previousActiveId = _activeAccountId;
    final previousAccounts = List<Account>.of(_accounts);
    final previousUnread = _unread;

    // Never send the previous account's token to a (possibly new) instance.
    _api.configure(target);
    _api.setToken(null);
    _token = null;
    _repository.clearCache();

    try {
      final response = await _repository.login(
        usernameOrEmail: usernameOrEmail,
        password: password,
        totpToken: totpToken,
      );
      if (response.jwt.isEmpty) {
        throw const ApiException(
            'The instance did not return a session token.');
      }

      _token = response.jwt;
      _api.setToken(response.jwt);
      _sessionExpired = false;
      _profileError = null;

      MyUser? user;
      try {
        final siteResponse = await _repository.getSite();
        _site = siteResponse.site;
        user = siteResponse.myUser;
        if (user == null) {
          throw const ApiException(
            'The instance did not accept the new session. Try signing in again.',
            isUnauthorized: true,
          );
        }
        try {
          _unread = await _repository.getUnreadCount();
        } on Object {
          _unread = const UnreadCount();
        }
      } on ApiException catch (error) {
        if (error.isUnauthorized) rethrow;
        // Login succeeded but loading the profile failed; keep the session.
        _profileError = error.message;
      }
      _myUser = user;

      // Register (or refresh) the account and activate it.
      final username =
          user?.person.name ?? usernameOrEmail.trim().split('@').first;
      final avatar = user?.person.avatar;
      Account? match;
      for (final account in _accounts) {
        if (account.instanceUrl == target &&
            account.username.toLowerCase() == username.toLowerCase()) {
          match = account;
          break;
        }
      }
      final account = match == null
          ? Account(
              id: Account.newAccountId(),
              instanceUrl: target,
              username: username,
              avatarUrl: avatar,
            )
          : match.copyWith(
              username: username,
              avatarUrl: avatar,
              clearAvatar: avatar == null,
            );
      if (match == null) {
        _accounts = <Account>[..._accounts, account];
      } else {
        _accounts =
            _accounts.map((a) => a.id == account.id ? account : a).toList();
      }
      await _tokenStore.writeTokenForAccount(account.id, response.jwt);
      _activeAccountId = account.id;
      _instanceUrl = target;
      await _persistAccounts();
      notifyListeners();
    } on Object {
      // Roll back to the previous working configuration.
      _accounts = previousAccounts;
      _activeAccountId = previousActiveId;
      _instanceUrl = previousInstance;
      _site = previousSite;
      _myUser = previousUser;
      _unread = previousUnread;
      _token = previousToken;
      if (previousInstance != null) {
        _api.configure(previousInstance);
      }
      _api.setToken(previousToken);
      _repository.clearCache();
      notifyListeners();
      rethrow;
    }
  }

  /// Makes an existing stored account active, reloading its session.
  /// Falls back to the previously active account (or anonymous browsing)
  /// when the target account's token is no longer valid.
  Future<void> switchAccount(String accountId) async {
    if (accountId == _activeAccountId) return;
    final target = _accounts.where((a) => a.id == accountId).firstOrNull;
    if (target == null) return;
    final previousId = _activeAccountId;

    final valid = await _activateAccount(target);
    if (valid) return;

    // Target invalid: its entry was already dropped by _activateAccount.
    if (previousId != null && _accounts.any((a) => a.id == previousId)) {
      final previous = _accounts.firstWhere((a) => a.id == previousId);
      await _activateAccount(previous);
    } else {
      _becomeAnonymousOn(target.instanceUrl);
      await _persistAccounts();
      notifyListeners();
    }
  }

  /// Removes an account entirely: entry and token are deleted. Removing
  /// the active account falls back to the next stored account, or to
  /// anonymous browsing on the removed account's instance.
  Future<void> removeAccount(String accountId) async {
    final removed = _accounts.where((a) => a.id == accountId).firstOrNull;
    if (removed == null) return;
    await _tokenStore.clearTokenForAccount(accountId);
    _accounts = _accounts.where((a) => a.id != accountId).toList();

    if (accountId != _activeAccountId) {
      await _persistAccounts();
      notifyListeners();
      return;
    }
    _becomeAnonymousOn(removed.instanceUrl);
    if (_accounts.isNotEmpty) {
      await _activateAccount(_accounts.first);
    } else {
      await _persistAccounts();
      notifyListeners();
    }
  }

  /// Updates the active account's cached identity (after profile edits).
  Future<void> updateActiveAccountProfile({
    required String username,
    String? avatarUrl,
  }) async {
    final activeId = _activeAccountId;
    if (activeId == null) return;
    _accounts = _accounts
        .map(
          (a) => a.id == activeId
              ? a.copyWith(
                  username: username,
                  avatarUrl: avatarUrl,
                  clearAvatar: avatarUrl == null,
                )
              : a,
        )
        .toList();
    await _persistAccounts();
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    if (_token == null || _instanceUrl == null) return;
    _profileError = null;
    try {
      final response = await _repository.getSite();
      _site = response.site;
      _myUser = response.myUser;
      if (_myUser == null) {
        await _dropActiveAccount();
      } else {
        _syncActiveAccountFromUser(_myUser!);
        await _persistAccounts();
      }
      notifyListeners();
    } on ApiException catch (error) {
      _profileError = error.message;
      notifyListeners();
    }
  }

  Future<void> refreshUnreadCounts() async {
    if (!isAuthenticated) return;
    try {
      final unread = await _repository.getUnreadCount();
      _unread = unread;
      notifyListeners();
    } on Object {
      // Badges are non-critical; screens surface actionable API errors.
    }
  }

  Future<void> setPrivateMessagesRead(int count) async {
    if (!isAuthenticated || count <= 0) return;
    final remaining = (_unread.privateMessages - count).clamp(0, 1 << 30);
    _unread = UnreadCount(
      replies: _unread.replies,
      mentions: _unread.mentions,
      privateMessages: remaining,
    );
    notifyListeners();
  }

  /// Signs out by removing the active account entirely.
  Future<void> logout() async {
    final activeId = _activeAccountId;
    _profileError = null;
    _sessionExpired = false;
    if (activeId != null) {
      await removeAccount(activeId);
    } else {
      _token = null;
      _api.setToken(null);
      _myUser = null;
      _unread = const UnreadCount();
      await _tokenStore.clearTokenForAccount(Account.defaultAccountId);
      notifyListeners();
    }
  }

  /// Changes the active instance and removes the active account. Callers
  /// should warn the user before invoking this.
  Future<SiteInfo> switchInstance(String input) async {
    final normalized = InstanceUrl.normalize(input);
    if (normalized == _instanceUrl) {
      return _site ?? await connectToInstance(input);
    }
    await logout();
    final site = await connectToInstance(normalized);
    return site;
  }

  bool consumeSessionExpired() {
    if (!_sessionExpired) return false;
    _sessionExpired = false;
    return true;
  }

  /// Loads [account]'s token and site. Returns false (and drops the
  /// account) when a stored token is rejected.
  Future<bool> _activateAccount(Account account) async {
    _activeAccountId = account.id;
    _instanceUrl = account.instanceUrl;
    _site = null;
    _myUser = null;
    _unread = const UnreadCount();
    _profileError = null;
    _api.configure(account.instanceUrl);
    _repository.clearCache();

    final token = await _tokenStore.readTokenForAccount(account.id);
    _token = (token != null && token.isNotEmpty) ? token : null;
    _api.setToken(_token);

    try {
      final response = await _repository.getSite();
      _site = response.site;
      _myUser = response.myUser;
      if (_token != null && _myUser == null) {
        await _dropAccount(account.id, keepInstance: account.instanceUrl);
        notifyListeners();
        return false;
      }
      if (_myUser != null) {
        _syncActiveAccountFromUser(_myUser!);
      }
      _startupError = null;
      await _persistAccounts();
      notifyListeners();
      if (_token != null) {
        unawaited(refreshUnreadCounts());
      }
      return true;
    } on ApiException catch (error) {
      if (error.isUnauthorized && _token == null) {
        // ApiClient already fired onUnauthorized, which may have dropped
        // this account; reload its site anonymously on the same instance.
        _site = null;
        try {
          final response = await _repository.getSite();
          _site = response.site;
          _myUser = null;
          _activeAccountId = null;
          await _persistAccounts();
        } on Object {
          _startupError = error.message;
        }
        notifyListeners();
        return false;
      }
      if (error.isUnauthorized) {
        notifyListeners();
        return false;
      }
      _startupError = error.message;
      await _persistAccounts();
      notifyListeners();
      return true;
    }
  }

  void _becomeAnonymousOn(String instanceUrl) {
    _activeAccountId = null;
    _token = null;
    _api.setToken(null);
    _myUser = null;
    _unread = const UnreadCount();
    _instanceUrl = instanceUrl;
    _api.configure(instanceUrl);
    _repository.clearCache();
  }

  /// Drops the active account (entry + token), staying on its instance
  /// anonymously.
  Future<void> _dropActiveAccount() async {
    final activeId = _activeAccountId;
    final instance = _instanceUrl;
    _token = null;
    _api.setToken(null);
    _myUser = null;
    _unread = const UnreadCount();
    if (activeId != null) {
      await _tokenStore.clearTokenForAccount(activeId);
      _accounts = _accounts.where((a) => a.id != activeId).toList();
      _activeAccountId = null;
    }
    if (instance != null) {
      _instanceUrl = instance;
    }
    await _persistAccounts();
  }

  Future<void> _dropAccount(String accountId, {String? keepInstance}) async {
    await _tokenStore.clearTokenForAccount(accountId);
    _accounts = _accounts.where((a) => a.id != accountId).toList();
    if (_activeAccountId == accountId) {
      _activeAccountId = null;
      _token = null;
      _api.setToken(null);
      _myUser = null;
      _unread = const UnreadCount();
    }
    if (keepInstance != null) {
      _instanceUrl = keepInstance;
      _api.configure(keepInstance);
    }
    _repository.clearCache();
    await _persistAccounts();
  }

  void _syncActiveAccountFromUser(MyUser user) {
    final activeId = _activeAccountId;
    if (activeId == null) return;
    _accounts = _accounts
        .map(
          (a) => a.id == activeId
              ? a.copyWith(
                  username: user.person.name,
                  avatarUrl: user.person.avatar,
                  clearAvatar: user.person.avatar == null,
                )
              : a,
        )
        .toList();
  }

  Future<void> _persistAccounts() async {
    await _preferences.writeAccounts(_accounts, activeId: _activeAccountId);
    final effectiveInstance = activeAccount?.instanceUrl ?? _instanceUrl;
    if (effectiveInstance != null) {
      await _preferences.writeInstanceUrl(effectiveInstance);
    }
  }

  void _handleUnauthorized() {
    if (_token == null && _activeAccountId == null) return;
    if (_token == null) return;
    final activeId = _activeAccountId;
    _token = null;
    _myUser = null;
    _unread = const UnreadCount();
    _sessionExpired = true;
    if (activeId != null) {
      _accounts = _accounts.where((a) => a.id != activeId).toList();
      _activeAccountId = null;
      unawaited(
        _tokenStore.clearTokenForAccount(activeId).then(
              (_) => _persistAccounts(),
            ),
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _api.onUnauthorized = null;
    super.dispose();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
