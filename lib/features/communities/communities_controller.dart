import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_exception.dart';
import '../../data/models/community.dart';
import '../../data/models/filter_rule.dart';
import '../../data/models/post.dart';
import '../../data/models/comment.dart';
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
  List<FilterRule> _filterRules = <FilterRule>[];
  final Map<String, CompiledTextRule> _compiledTextRules =
      <String, CompiledTextRule>{};

  static const int maxFilterRules = 500;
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

  /// All filter rules (communities, people, keywords, regex).
  List<FilterRule> get filterRules => List.unmodifiable(_filterRules);

  List<FilterRule> rulesOfType(FilterRuleType type) =>
      List.unmodifiable(_filterRules.where((r) => r.type == type));

  /// Locally blacklisted communities (hidden from feeds). Mirror of the
  /// server-side blocks for signed-in users; the only store when anonymous.
  /// Compatibility view over community-type filter rules.
  List<CommunitySummary> get blacklistedCommunities => List.unmodifiable(
        _filterRules
            .where((r) => r.type == FilterRuleType.community)
            .map(
              (r) => CommunitySummary(
                id: r.communityId ?? 0,
                name: r.communityName,
                title: r.communityTitle.isEmpty
                    ? r.communityName
                    : r.communityTitle,
                icon: r.communityIcon,
              ),
            )
            .where((c) => c.id != 0)
            .toList(growable: false),
      );

  Set<int> get blacklistedIds => Set.unmodifiable(
        _filterRules
            .where((r) => r.type == FilterRuleType.community)
            .map((r) => r.communityId ?? 0)
            .where((id) => id != 0),
      );

  bool isBlacklisted(int communityId) => blacklistedIds.contains(communityId);

  bool isPersonBlocked(int personId) => _filterRules.any(
        (r) => r.type == FilterRuleType.person && r.personId == personId,
      );

  /// True when any rule hides this post (community/person/keyword/regex).
  bool postMatchesFilters(PostView view) {
    if (_filterRules.isEmpty) return false;
    for (final rule in _filterRules) {
      switch (rule.type) {
        case FilterRuleType.community:
          if (rule.communityId == view.community.id) return true;
        case FilterRuleType.person:
          if (rule.personId == view.creator.id) return true;
        case FilterRuleType.keyword:
        case FilterRuleType.regex:
          final compiled = _compiledTextRules[rule.id];
          if (compiled != null &&
              compiled.matchesPosts(view.post.name, view.post.body)) {
            return true;
          }
      }
    }
    return false;
  }

  /// True when any rule hides this comment (person/keyword/regex).
  /// Callers hide the whole subtree rooted at a matching comment.
  bool commentMatchesFilters(CommentView view) {
    if (_filterRules.isEmpty) return false;
    for (final rule in _filterRules) {
      switch (rule.type) {
        case FilterRuleType.person:
          if (rule.personId == view.creator.id) return true;
        case FilterRuleType.keyword:
        case FilterRuleType.regex:
          final compiled = _compiledTextRules[rule.id];
          if (compiled != null &&
              compiled.matchesComment(view.comment.content)) {
            return true;
          }
        case FilterRuleType.community:
          break;
      }
    }
    return false;
  }

  String get _blacklistScope =>
      '${_session.instanceHost}.${_session.activeAccountId ?? 'anon'}';
  String get _filtersKey => 'filters.v1.$_blacklistScope';

  void _compileTextRules() {
    _compiledTextRules.clear();
    for (final rule in _filterRules) {
      if (rule.type == FilterRuleType.keyword ||
          rule.type == FilterRuleType.regex) {
        final compiled = compileTextRule(rule);
        if (compiled != null) _compiledTextRules[rule.id] = compiled;
      }
    }
  }

  List<FilterRule> _decodeRules(String? raw) {
    if (raw == null || raw.isEmpty) return <FilterRule>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <FilterRule>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(FilterRule.fromJson)
          .where((rule) => rule.id.isNotEmpty)
          .toList();
    } on Object {
      return <FilterRule>[];
    }
  }

  /// Migrates the legacy community-only blacklist (CommunitySummary JSON)
  /// into community filter rules, once.
  List<FilterRule> _migrateLegacyBlacklist(String? legacyRaw) {
    final summaries = _decodeList(legacyRaw);
    return summaries
        .map(
          (c) => FilterRule(
            id: 'legacy-${c.id}',
            type: FilterRuleType.community,
            communityId: c.id,
            communityName: c.name,
            communityTitle: c.title,
            communityIcon: c.icon,
          ),
        )
        .toList();
  }

  Future<void> loadFavorites() async {
    final host = _session.instanceHost;
    if (host != _host) _host = host;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_favoritesPrefix$host');
    final joinedRaw = prefs.getString('$_joinedPrefix$host');
    final filtersRaw = prefs.getString(_filtersKey);
    if (filtersRaw != null) {
      _filterRules = _decodeRules(filtersRaw);
    } else {
      final legacyRaw = prefs.getString('$_blacklistPrefix$_blacklistScope');
      _filterRules = _migrateLegacyBlacklist(legacyRaw);
      if (_filterRules.isNotEmpty) {
        await prefs.setString(
          _filtersKey,
          jsonEncode(_filterRules.map((r) => r.toJson()).toList()),
        );
      }
    }
    _compileTextRules();
    _favorites = _decodeList(raw);
    _joined = _decodeList(joinedRaw);
    _favoriteIds = _favorites.map((item) => item.id).toSet();
    notifyListeners();
  }

  /// Adds a filter rule. Community/person rules also call the Lemmy
  /// block API when signed in. Returns true on success.
  Future<bool> addFilterRule(FilterRule rule) async {
    if (_filterRules.length >= maxFilterRules) return false;
    if (_filterRules.any((r) => r.id == rule.id)) return true;
    switch (rule.type) {
      case FilterRuleType.community:
        if (rule.communityId == null) return false;
        if (isBlacklisted(rule.communityId!)) return true;
        if (_session.isAuthenticated) {
          final blocked =
              await _repository.blockCommunity(rule.communityId!, true);
          if (!blocked) return false;
        }
      case FilterRuleType.person:
        if (rule.personId == null) return false;
        if (isPersonBlocked(rule.personId!)) return true;
        if (_session.isAuthenticated) {
          final blocked = await _repository.blockPerson(rule.personId!, true);
          if (!blocked) return false;
        }
      case FilterRuleType.keyword:
      case FilterRuleType.regex:
        if (rule.pattern.trim().isEmpty) return false;
        if (rule.type == FilterRuleType.regex &&
            compileTextRule(rule) == null) {
          return false;
        }
        final duplicate = _filterRules.any(
          (r) =>
              r.type == rule.type &&
              r.pattern == rule.pattern &&
              r.target == rule.target,
        );
        if (duplicate) return true;
    }
    _filterRules = <FilterRule>[..._filterRules, rule];
    _compileTextRules();
    notifyListeners();
    await _persistFilters();
    return true;
  }

  /// Removes a filter rule by id (server unblock for community/person
  /// rules when signed in). Returns true on success.
  Future<bool> removeFilterRule(String ruleId) async {
    final rule = _filterRules.where((r) => r.id == ruleId).firstOrNull;
    if (rule == null) return true;
    switch (rule.type) {
      case FilterRuleType.community:
        if (_session.isAuthenticated && rule.communityId != null) {
          final blocked =
              await _repository.blockCommunity(rule.communityId!, false);
          if (blocked) return false;
        }
      case FilterRuleType.person:
        if (_session.isAuthenticated && rule.personId != null) {
          final blocked = await _repository.blockPerson(rule.personId!, false);
          if (blocked) return false;
        }
      case FilterRuleType.keyword:
      case FilterRuleType.regex:
        break;
    }
    _filterRules = _filterRules.where((r) => r.id != ruleId).toList();
    _compiledTextRules.remove(ruleId);
    notifyListeners();
    await _persistFilters();
    return true;
  }

  Future<void> _persistFilters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _filtersKey,
      jsonEncode(_filterRules.map((r) => r.toJson()).toList()),
    );
  }

  /// Blacklists a community: server-side via the Lemmy block API when
  /// signed in, local-only when anonymous. Returns true on success.
  /// Kept as the entry point for post/community menus.
  Future<bool> blacklistCommunity(CommunitySummary community) {
    return addFilterRule(
      FilterRule(
        id: 'community-${community.id}',
        type: FilterRuleType.community,
        communityId: community.id,
        communityName: community.name,
        communityTitle: community.title,
        communityIcon: community.icon,
      ),
    );
  }

  /// Removes a community from the blacklist (server unblock when signed in).
  Future<bool> removeFromBlacklist(int communityId) {
    final rule = _filterRules
        .where(
          (r) =>
              r.type == FilterRuleType.community &&
              r.communityId == communityId,
        )
        .firstOrNull;
    if (rule == null) return Future<bool>.value(true);
    return removeFilterRule(rule.id);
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
