import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_exception.dart';
import '../../data/models/community.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../shell/session_controller.dart';
import 'package:flutter/foundation.dart';

/// A lightweight community record used by the drawer and favorites list.
@immutable
class CommunitySummary {
  const CommunitySummary({
    required this.id,
    required this.name,
    required this.title,
    this.icon,
    this.actorId = '',
    this.subscribers = 0,
    this.isNsfw = false,
  });

  final int id;
  final String name;
  final String title;
  final String? icon;
  final String actorId;
  final int subscribers;
  final bool isNsfw;

  String get handle => 'c/$name';

  factory CommunitySummary.fromView(CommunityView view) {
    return CommunitySummary(
      id: view.community.id,
      name: view.community.name,
      title: view.community.title,
      icon: view.community.icon,
      actorId: view.community.actorId,
      subscribers: view.counts.subscribers,
      isNsfw: view.community.isNsfw,
    );
  }

  /// Builds a summary from a bare [Community] (e.g. a post's community,
  /// where subscriber counts are unavailable).
  factory CommunitySummary.fromCommunitySummary(Community community) {
    return CommunitySummary(
      id: community.id,
      name: community.name,
      title: community.title,
      icon: community.icon,
      actorId: community.actorId,
      isNsfw: community.isNsfw,
    );
  }

  factory CommunitySummary.fromJson(Map<String, dynamic> json) {
    return CommunitySummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      title: json['title'] as String? ?? '',
      icon: json['icon'] as String?,
      actorId: json['actorId'] as String? ?? '',
      subscribers: (json['subscribers'] as num?)?.toInt() ?? 0,
      isNsfw: json['isNsfw'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'title': title,
        if (icon != null) 'icon': icon,
        'actorId': actorId,
        'subscribers': subscribers,
        'isNsfw': isNsfw,
      };
}

/// Tracks joined communities (from the instance) and favorites (local,
/// because Lemmy has no favorite-community API).
///
/// Cached copies are written to prefs so the drawer opens instantly; the list
/// is then revalidated in the background.
class CommunitiesController extends ChangeNotifier {
  CommunitiesController({
    required LemmyRepository repository,
    required SessionController session,
  })  : _repository = repository,
        _session = session {
    _session.addListener(_onSessionChanged);
    _host = _session.instanceHost;
    _activeAccountId = _session.activeAccountId;
    _wasAuthenticated = _session.isAuthenticated;
    loadFavorites();
    if (_session.isAuthenticated) {
      refreshJoined();
    }
  }

  static const _favoritesPrefix = 'communities.favorites.';
  static const _joinedPrefix = 'communities.joined.';
  static const _blacklistPrefix = 'communities.blacklist.';

  final LemmyRepository _repository;
  final SessionController _session;

  String _host = '';
  String? _activeAccountId;
  bool _wasAuthenticated = false;
  bool _loadingJoined = false;
  Object? _joinedError;
  List<CommunitySummary> _joined = <CommunitySummary>[];
  List<CommunitySummary> _favorites = <CommunitySummary>[];
  Set<int> _favoriteIds = <int>{};
  List<CommunitySummary> _blacklist = <CommunitySummary>[];
  Set<int> _blacklistIds = <int>{};
  int _generation = 0;

  List<CommunitySummary> get joined => List.unmodifiable(_joined);
  List<CommunitySummary> get favorites => List.unmodifiable(_favorites);
  bool get loadingJoined => _loadingJoined;
  Object? get joinedError => _joinedError;
  bool get hasJoined => _joined.isNotEmpty;
  bool isFavorite(int communityId) => _favoriteIds.contains(communityId);
  bool isJoined(int communityId) =>
      _joined.any((item) => item.id == communityId);
  List<int> get joinedIds =>
      _joined.map((item) => item.id).toList(growable: false);

  /// Locally blacklisted communities (hidden from feeds). Mirror of the
  /// server-side blocks for signed-in users; the only store when anonymous.
  List<CommunitySummary> get blacklistedCommunities =>
      List.unmodifiable(_blacklist);
  Set<int> get blacklistedIds => Set.unmodifiable(_blacklistIds);
  bool isBlacklisted(int communityId) => _blacklistIds.contains(communityId);

  String get _blacklistScope =>
      '${_session.instanceHost}.${_session.activeAccountId ?? 'anon'}';

  Future<void> loadFavorites() async {
    final host = _session.instanceHost;
    if (host != _host) _host = host;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_favoritesPrefix$host');
    final joinedRaw = prefs.getString('$_joinedPrefix$host');
    final blacklistRaw = prefs.getString('$_blacklistPrefix$_blacklistScope');
    _favorites = _decodeList(raw);
    _joined = _decodeList(joinedRaw);
    _blacklist = _decodeList(blacklistRaw);
    _blacklistIds = _blacklist.map((item) => item.id).toSet();
    _favoriteIds = _favorites.map((item) => item.id).toSet();
    notifyListeners();
  }

  /// Blacklists a community: server-side via the Lemmy block API when
  /// signed in, local-only when anonymous. Returns true on success.
  Future<bool> blacklistCommunity(CommunitySummary community) async {
    if (isBlacklisted(community.id)) return true;
    if (_session.isAuthenticated) {
      final blocked = await _repository.blockCommunity(community.id, true);
      if (!blocked) return false;
    }
    _blacklist = <CommunitySummary>[community, ..._blacklist]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _blacklistIds = _blacklist.map((item) => item.id).toSet();
    notifyListeners();
    await _persistBlacklist();
    return true;
  }

  /// Removes a community from the blacklist (server unblock when signed in).
  Future<bool> removeFromBlacklist(int communityId) async {
    if (!isBlacklisted(communityId)) return true;
    if (_session.isAuthenticated) {
      final blocked = await _repository.blockCommunity(communityId, false);
      if (blocked) return false;
    }
    _blacklist = _blacklist.where((item) => item.id != communityId).toList();
    _blacklistIds = _blacklist.map((item) => item.id).toSet();
    notifyListeners();
    await _persistBlacklist();
    return true;
  }

  Future<void> _persistBlacklist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_blacklistPrefix$_blacklistScope',
      jsonEncode(_blacklist.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> refreshJoined({bool bypassCache = false}) async {
    if (!_session.isAuthenticated) {
      _joined = <CommunitySummary>[];
      _loadingJoined = false;
      notifyListeners();
      return;
    }
    final generation = ++_generation;
    _loadingJoined = _joined.isEmpty;
    _joinedError = null;
    notifyListeners();
    try {
      final page = await _repository.getSubscribedCommunities(
        limit: 50,
        bypassCache: bypassCache,
      );
      if (generation != _generation) return;
      _joined = page.communities.map(CommunitySummary.fromView).toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      _loadingJoined = false;
      notifyListeners();
      await _persistJoined();
    } on Object catch (error) {
      if (generation != _generation) return;
      _loadingJoined = false;
      _joinedError = error;
      notifyListeners();
    }
  }

  Future<void> refreshJoinedQuietly() async {
    if (!_session.isAuthenticated) return;
    try {
      final page = await _repository.getSubscribedCommunities(
        limit: 50,
        bypassCache: true,
      );
      _joined = page.communities.map(CommunitySummary.fromView).toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      notifyListeners();
      await _persistJoined();
    } on ApiException {
      // Keep the cached list.
    }
  }

  Future<void> toggleFavorite(CommunitySummary community) async {
    if (_favoriteIds.contains(community.id)) {
      _favoriteIds.remove(community.id);
      _favorites.removeWhere((item) => item.id == community.id);
    } else {
      _favoriteIds.add(community.id);
      _favorites = <CommunitySummary>[
        community,
        ..._favorites.where((item) => item.id != community.id),
      ];
    }
    notifyListeners();
    await _persistFavorites();
  }

  Future<void> addAndFollow(CommunityView view) async {
    final summary = CommunitySummary.fromView(view);
    if (!_favoriteIds.contains(summary.id)) {
      _favoriteIds.add(summary.id);
      _favorites = <CommunitySummary>[
        summary,
        ..._favorites.where((item) => item.id != summary.id),
      ];
      notifyListeners();
      await _persistFavorites();
    }
    if (!_joined.any((item) => item.id == summary.id)) {
      _joined = <CommunitySummary>[
        summary,
        ..._joined,
      ]..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      notifyListeners();
      await _persistJoined();
    }
  }

  Future<CommunityView> toggleLocalSubscription(CommunityView view) async {
    final currentlyJoined = isJoined(view.community.id);
    final updated = view.copyWith(
      subscription: currentlyJoined
          ? SubscriptionState.notSubscribed
          : SubscriptionState.subscribed,
    );
    noteSubscriptionChanged(updated);
    return updated;
  }

  void noteSubscriptionChanged(CommunityView view) {
    final summary = CommunitySummary.fromView(view);
    if (view.isSubscribed) {
      if (!_joined.any((item) => item.id == summary.id)) {
        _joined = <CommunitySummary>[summary, ..._joined]..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
      } else {
        _joined = _joined
            .map((item) => item.id == summary.id ? summary : item)
            .toList();
      }
    } else {
      _joined = _joined.where((item) => item.id != summary.id).toList();
    }
    notifyListeners();
    _persistJoined();
  }

  void _onSessionChanged() {
    final host = _session.instanceHost;
    final authenticated = _session.isAuthenticated;
    final hostChanged = host != _host;
    if (hostChanged) {
      _host = host;
      _joined = <CommunitySummary>[];
      _favorites = <CommunitySummary>[];
      _favoriteIds = <int>{};
      loadFavorites();
    }
    final accountChanged = _session.activeAccountId != _activeAccountId;
    _activeAccountId = _session.activeAccountId;
    if (authenticated &&
        (!_wasAuthenticated || hostChanged || accountChanged)) {
      refreshJoined(bypassCache: true);
    } else if (!authenticated && _wasAuthenticated && _joined.isNotEmpty) {
      _joined = <CommunitySummary>[];
      notifyListeners();
    }
    _wasAuthenticated = authenticated;
  }

  Future<void> _persistFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_favoritesPrefix$_host',
      jsonEncode(_favorites.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> _persistJoined() async {
    if (_host.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_joinedPrefix$_host',
      jsonEncode(_joined.map((item) => item.toJson()).toList()),
    );
  }

  List<CommunitySummary> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return <CommunitySummary>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <CommunitySummary>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CommunitySummary.fromJson)
          .where((item) => item.id != 0 && item.name.isNotEmpty)
          .toList();
    } on Object {
      return <CommunitySummary>[];
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }
}
