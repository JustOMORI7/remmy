import 'dart:async';

import '../../core/api/api_exception.dart';
import '../../core/state/base_controller.dart';
import '../../data/models/community.dart';
import '../../data/models/comment.dart';
import '../../data/models/enums.dart';
import '../../data/models/person.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../shell/session_controller.dart';

/// Backs the Discover tab: browse popular communities or search the instance.
class DiscoverController extends BaseController {
  DiscoverController({
    required LemmyRepository repository,
    required SessionController session,
  })  : _repository = repository,
        _session = session;

  static const int _pageSize = 20;

  final LemmyRepository _repository;
  final SessionController _session;

  Timer? _debounce;
  String _query = '';
  SearchType _searchType = SearchType.all;

  bool _loadingBrowse = true;
  bool _loadingSearch = false;
  bool _loadingMore = false;
  bool _hasMoreBrowse = true;
  bool _hasMoreSearch = true;
  int _browsePage = 1;
  int _searchPage = 1;

  Object? _browseError;
  Object? _searchError;
  Object? _loadMoreError;

  List<CommunityView> _browse = <CommunityView>[];
  List<PostView> _posts = <PostView>[];
  List<CommentView> _comments = <CommentView>[];
  List<CommunityView> _communities = <CommunityView>[];
  List<PersonView> _users = <PersonView>[];

  bool get searching => _query.trim().isNotEmpty;
  String get query => _query;
  SearchType get searchType => _searchType;
  bool get loadingBrowse => _loadingBrowse;
  bool get loadingSearch => _loadingSearch;
  bool get loadingMore => _loadingMore;
  bool get hasMore => searching ? _hasMoreSearch : _hasMoreBrowse;
  Object? get browseError => _browseError;
  Object? get searchError => _searchError;
  Object? get loadMoreError => _loadMoreError;

  List<CommunityView> get browseCommunities =>
      List<CommunityView>.unmodifiable(_browse);
  List<PostView> get posts => List<PostView>.unmodifiable(_posts);
  List<CommentView> get comments => List<CommentView>.unmodifiable(_comments);
  List<CommunityView> get communities =>
      List<CommunityView>.unmodifiable(_communities);
  List<PersonView> get users => List<PersonView>.unmodifiable(_users);

  bool get hasSearchResults =>
      _posts.isNotEmpty ||
      _comments.isNotEmpty ||
      _communities.isNotEmpty ||
      _users.isNotEmpty;

  Future<void> loadBrowse({bool bypassCache = false}) async {
    _loadingBrowse = true;
    _browseError = null;
    notifySafely();
    try {
      final page = await _repository.listCommunities(
        page: 1,
        limit: _pageSize,
        bypassCache: bypassCache,
      );
      _browse = page.communities.toList();
      _browsePage = 2;
      _hasMoreBrowse = page.communities.length >= _pageSize;
      _loadingBrowse = false;
      notifySafely();
    } on Object catch (error) {
      _loadingBrowse = false;
      _browseError = error;
      notifySafely();
    }
  }

  void onQueryChanged(String value) {
    _query = value;
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _posts = <PostView>[];
      _comments = <CommentView>[];
      _communities = <CommunityView>[];
      _users = <PersonView>[];
      _searchError = null;
      _loadingSearch = false;
      notifySafely();
      return;
    }
    notifySafely();
    _debounce = Timer(const Duration(milliseconds: 380), () {
      _runSearch();
    });
  }

  void submitQuery(String value) {
    _query = value;
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      notifySafely();
      return;
    }
    _runSearch();
  }

  Future<void> setSearchType(SearchType type) async {
    if (_searchType == type) return;
    _searchType = type;
    if (searching) {
      await _runSearch();
    } else {
      notifySafely();
    }
  }

  Future<void> retry() async {
    if (searching) {
      await _runSearch();
    } else {
      await loadBrowse();
    }
  }

  Future<void> refresh() async {
    if (searching) {
      await _runSearch();
    } else {
      await loadBrowse(bypassCache: true);
    }
  }

  Future<void> _runSearch() async {
    final text = _query.trim();
    if (text.isEmpty) return;
    _loadingSearch = true;
    _searchError = null;
    _loadMoreError = null;
    _posts = <PostView>[];
    _comments = <CommentView>[];
    _communities = <CommunityView>[];
    _users = <PersonView>[];
    _searchPage = 1;
    _hasMoreSearch = true;
    notifySafely();
    try {
      final results = await _repository.search(
        query: text,
        type: _searchType,
        page: 1,
        limit: _pageSize,
      );
      if (!_isCurrent(text)) return;
      _applyResults(
        results.posts,
        results.comments,
        results.communities,
        results.users,
      );
      _searchPage = 2;
      _loadingSearch = false;
      notifySafely();
    } on Object catch (error) {
      if (!_isCurrent(text)) return;
      _loadingSearch = false;
      _searchError = error;
      notifySafely();
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore) return;
    if (searching) {
      if (!_hasMoreSearch) return;
      _loadingMore = true;
      _loadMoreError = null;
      notifySafely();
      final text = _query.trim();
      try {
        final results = await _repository.search(
          query: text,
          type: _searchType,
          page: _searchPage,
          limit: _pageSize,
        );
        if (!_isCurrent(text)) return;
        _applyResults(
          results.posts,
          results.comments,
          results.communities,
          results.users,
        );
        _searchPage += 1;
        _loadingMore = false;
        notifySafely();
      } on Object catch (error) {
        if (!_isCurrent(text)) return;
        _loadingMore = false;
        if (isEndOfListError(error)) {
          _hasMoreSearch = false;
          _loadMoreError = null;
        } else {
          _loadMoreError = error;
        }
        notifySafely();
      }
      return;
    }

    if (!_hasMoreBrowse) return;
    _loadingMore = true;
    _loadMoreError = null;
    notifySafely();
    try {
      final page = await _repository.listCommunities(
        page: _browsePage,
        limit: _pageSize,
      );
      final seen = _browse.map((item) => item.community.id).toSet();
      for (final community in page.communities) {
        if (seen.add(community.community.id)) {
          _browse.add(community);
        }
      }
      _browsePage += 1;
      _hasMoreBrowse = page.communities.length >= _pageSize;
      _loadingMore = false;
      notifySafely();
    } on Object catch (error) {
      _loadingMore = false;
      if (isEndOfListError(error)) {
        _hasMoreBrowse = false;
        _loadMoreError = null;
      } else {
        _loadMoreError = error;
      }
      notifySafely();
    }
  }

  void _applyResults(
    List<PostView> posts,
    List<CommentView> comments,
    List<CommunityView> communities,
    List<PersonView> users,
  ) {
    final postIds = _posts.map((post) => post.post.id).toSet();
    for (final post in posts) {
      if (postIds.add(post.post.id)) _posts.add(post);
    }
    final commentIds = _comments.map((item) => item.comment.id).toSet();
    for (final comment in comments) {
      if (commentIds.add(comment.comment.id)) _comments.add(comment);
    }
    final communityIds = _communities.map((item) => item.community.id).toSet();
    for (final community in communities) {
      if (communityIds.add(community.community.id)) {
        _communities.add(community);
      }
    }
    final userIds = _users.map((item) => item.person.id).toSet();
    for (final user in users) {
      if (userIds.add(user.person.id)) _users.add(user);
    }
    final resultCount =
        posts.length + comments.length + communities.length + users.length;
    _hasMoreSearch = resultCount >= _pageSize;
  }

  bool _isCurrent(String text) => _query.trim() == text;

  bool removePost(int postId) {
    final index = _posts.indexWhere((post) => post.post.id == postId);
    if (index == -1) return false;
    _posts.removeAt(index);
    notifySafely();
    return true;
  }

  Future<void> deletePost(PostView post) async {
    final index = _posts.indexWhere((p) => p.post.id == post.post.id);
    PostView? removed;
    if (index >= 0) {
      removed = _posts.removeAt(index);
      notifySafely();
    }
    try {
      await _repository.deletePost(post.post.id);
    } on Object {
      if (removed != null) {
        _posts.insert(index.clamp(0, _posts.length), removed);
        notifySafely();
      }
      rethrow;
    }
  }

  void replacePost(PostView updated) {
    final index = _posts.indexWhere((post) => post.post.id == updated.post.id);
    if (index == -1) return;
    _posts[index] = updated;
    notifySafely();
  }

  void replaceCommunity(CommunityView updated) {
    for (final list in [_browse, _communities]) {
      final index =
          list.indexWhere((item) => item.community.id == updated.community.id);
      if (index != -1) list[index] = updated;
    }
    notifySafely();
  }

  Future<CommunityView> toggleFollow(CommunityView community) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to follow communities.');
    }
    final target = !community.isSubscribed;
    final optimistic = community.copyWith(
      subscription: target
          ? SubscriptionState.subscribed
          : SubscriptionState.notSubscribed,
    );
    replaceCommunity(optimistic);
    try {
      final updated = await _repository.followCommunity(
        community.community.id,
        target,
      );
      replaceCommunity(updated);
      return updated;
    } on Object {
      replaceCommunity(community);
      rethrow;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
