import '../../core/api/api_exception.dart';
import '../../core/state/base_controller.dart';
import '../../data/models/enums.dart';
import '../../data/models/post.dart';
import '../../data/models/responses.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../communities/communities_controller.dart';
import '../shell/session_controller.dart';

/// Paginated post feed used by Home, communities and saved posts.
///
/// Blacklisted communities (see CommunitiesController) are filtered out
/// with a bounded fill-up loop: filtered pages keep fetching the next
/// cursor until a full visible batch arrives or the server ends, so feeds
/// never render short/empty just because a whole page was blacklisted.
class PostFeedController extends BaseController {
  PostFeedController({
    required LemmyRepository repository,
    required SessionController session,
    CommunitiesController? communities,
    PostListingType listingType = PostListingType.all,
    PostSortType sort = PostSortType.hot,
    this.communityId,
    this.savedOnly = false,
    this.pageSize = 20,
  })  : _repository = repository,
        _session = session,
        _communities = communities,
        _listingType = listingType,
        _sort = sort;

  final LemmyRepository _repository;
  final SessionController _session;
  final CommunitiesController? _communities;
  final int? communityId;
  final bool savedOnly;
  final int pageSize;

  PostListingType _listingType;
  PostSortType _sort;
  final List<PostView> _posts = <PostView>[];
  Set<int> _seenIds = <int>{};
  final Set<int> _exhaustedCommunityIds = <int>{};

  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _cursor;
  int _nextPage = 1;
  Object? _error;
  Object? _loadMoreError;

  List<PostView> get posts => List<PostView>.unmodifiable(_posts);
  bool get initialLoading => _initialLoading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  bool get isEmpty => !_initialLoading && _error == null && _posts.isEmpty;
  Object? get error => _error;
  Object? get loadMoreError => _loadMoreError;
  PostListingType get listingType => _listingType;
  PostSortType get sort => _sort;

  Future<void> loadInitial() => _loadFirstPage(showSpinner: true);

  Future<void> refresh() => _loadFirstPage(showSpinner: false);

  bool get _isLocalSubscribedFeed =>
      !_session.isAuthenticated &&
      communityId == null &&
      !savedOnly &&
      _listingType == PostListingType.subscribed;

  /// Max server pages fetched per user-triggered load while filling a
  /// batch past blacklisted posts (bounds network use).
  static const int _maxFillFetches = 5;

  /// True when this feed should hide blacklisted communities. A dedicated
  /// community feed always shows its own community's posts.
  bool get _applyBlacklist => communityId == null;

  List<PostView> _visibleOnly(List<PostView> posts) {
    if (!_applyBlacklist) return posts;
    final communities = _communities;
    if (communities == null || communities.filterRules.isEmpty) {
      return posts;
    }
    return posts
        .where((post) => !communities.postMatchesFilters(post))
        .toList(growable: false);
  }

  /// Fetches pages (starting at [page]/[cursor]) until [target] fresh
  /// visible posts are collected, the server ends, or [_maxFillFetches]
  /// requests were made. Returns the fresh posts plus pagination state.
  /// [firstPage]/[firstCursor] seed a page already fetched by the caller.
  Future<
      ({
        List<PostView> fresh,
        String? cursor,
        bool hasMore,
        int pagesFetched
      })> _fetchFilledBatch({
    required int page,
    required String? cursor,
    required bool firstPage,
    PostPage? firstResult,
  }) async {
    final fresh = <PostView>[];
    var currentPage = page;
    var currentCursor = cursor;
    var result = firstResult;
    var fetches = 0;
    var lastServerHasMore = true;
    while (fresh.length < pageSize) {
      result ??= await _repository.getPosts(
        listingType: _listingType,
        sort: _sort,
        page: currentPage,
        limit: pageSize,
        communityId: communityId,
        savedOnly: savedOnly,
        pageCursor: firstPage && fetches == 0 ? null : currentCursor,
      );
      fetches++;
      final visible = _visibleOnly(result.posts)
          .where((post) => _seenIds.add(post.post.id))
          .toList(growable: false);
      fresh.addAll(visible);
      currentCursor = result.nextCursor;
      lastServerHasMore =
          result.nextCursor != null || result.posts.length >= pageSize;
      currentPage += 1;
      result = null;
      firstPage = false;
      if (fresh.length >= pageSize) {
        // Batch full; keep hasMore from the server's last page signal,
        // but do not fetch further just to fill.
        break;
      }
      if (!lastServerHasMore || fetches >= _maxFillFetches) break;
    }
    return (
      fresh: fresh,
      cursor: currentCursor,
      hasMore: lastServerHasMore,
      pagesFetched: fetches,
    );
  }

  Future<({List<PostView> posts, String? nextCursor, bool hasMore})>
      _fetchLocalSubscribedPage(int page) async {
    final ids = (_communities?.joinedIds ?? const <int>[])
        .where((id) => !_exhaustedCommunityIds.contains(id))
        .toList();
    if (ids.isEmpty) {
      return (posts: <PostView>[], nextCursor: null, hasMore: false);
    }
    final perCommunityLimit = (pageSize / ids.length).ceil().clamp(6, 20);
    final pages = await Future.wait(
      ids.map((id) async {
        try {
          final result = await _repository.getPosts(
            listingType: PostListingType.all,
            sort: _sort,
            page: page,
            limit: perCommunityLimit,
            communityId: id,
          );
          if (result.posts.length < perCommunityLimit) {
            _exhaustedCommunityIds.add(id);
          }
          return result;
        } on Object catch (error) {
          // One exhausted/failing community must not sink the whole feed.
          if (isEndOfListError(error)) {
            _exhaustedCommunityIds.add(id);
          }
          return PostPage(posts: const []);
        }
      }),
    );
    final merged = _deduplicate(pages.expand((p) => p.posts).toList());
    merged.sort((a, b) {
      final timeA = a.counts.published ?? a.post.published ?? DateTime(0);
      final timeB = b.counts.published ?? b.post.published ?? DateTime(0);
      return switch (_sort) {
        PostSortType.old => timeA.compareTo(timeB),
        PostSortType.newest => timeB.compareTo(timeA),
        PostSortType.mostComments =>
          b.counts.comments.compareTo(a.counts.comments),
        PostSortType.topDay ||
        PostSortType.topWeek ||
        PostSortType.topMonth ||
        PostSortType.topYear ||
        PostSortType.topAll =>
          b.counts.score.compareTo(a.counts.score),
        _ => timeB.compareTo(timeA),
      };
    });
    final anyMore = pages.any((p) => p.posts.length >= perCommunityLimit);
    return (posts: merged, nextCursor: null, hasMore: anyMore);
  }

  Future<void> _loadFirstPage({required bool showSpinner}) async {
    if (showSpinner) {
      _initialLoading = true;
    }
    _error = null;
    _loadMoreError = null;
    _seenIds = <int>{};
    notifySafely();

    try {
      if (_isLocalSubscribedFeed) {
        final local = await _fetchLocalSubscribedPage(1);
        _posts
          ..clear()
          ..addAll(local.posts);
        _seenIds = _posts.map((post) => post.post.id).toSet();
        _cursor = null;
        _nextPage = 2;
        _hasMore = local.hasMore;
        _initialLoading = false;
        notifySafely();
        return;
      }
      final batch = await _fetchFilledBatch(
        page: 1,
        cursor: null,
        firstPage: true,
      );
      _posts
        ..clear()
        ..addAll(batch.fresh);
      _cursor = batch.cursor;
      _nextPage = 1 + batch.pagesFetched;
      _hasMore = batch.hasMore;
      _initialLoading = false;
      notifySafely();
    } on Object catch (error) {
      _initialLoading = false;
      _error = error;
      notifySafely();
    }
  }

  Future<void> loadMore() async {
    if (_initialLoading || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    _loadMoreError = null;
    notifySafely();

    try {
      if (_isLocalSubscribedFeed) {
        final local = await _fetchLocalSubscribedPage(_nextPage);
        final fresh = local.posts
            .where((post) => _seenIds.add(post.post.id))
            .toList(growable: false);
        _posts.addAll(fresh);
        _cursor = null;
        _hasMore = local.hasMore && fresh.isNotEmpty;
        _nextPage += 1;
        _loadingMore = false;
        notifySafely();
        return;
      }
      final batch = await _fetchFilledBatch(
        page: _nextPage,
        cursor: _cursor,
        firstPage: false,
      );
      final fresh = batch.fresh;
      _posts.addAll(fresh);
      _cursor = batch.cursor;
      _hasMore = batch.hasMore;
      _nextPage += batch.pagesFetched;
      _loadingMore = false;
      notifySafely();
    } on Object catch (error) {
      _loadingMore = false;
      if (isEndOfListError(error)) {
        _hasMore = false;
        _loadMoreError = null;
      } else {
        _loadMoreError = error;
      }
      notifySafely();
    }
  }

  Future<void> setListing(PostListingType listingType) async {
    if (_listingType == listingType) return;
    _listingType = listingType;
    _resetPagination();
    await _loadFirstPage(showSpinner: true);
  }

  Future<void> setSort(PostSortType sort) async {
    if (_sort == sort) return;
    _sort = sort;
    _resetPagination();
    await _loadFirstPage(showSpinner: true);
  }

  void _resetPagination() {
    _exhaustedCommunityIds.clear();
    _posts.clear();
    _seenIds = <int>{};
    _cursor = null;
    _nextPage = 1;
    _hasMore = true;
    _error = null;
    _loadMoreError = null;
  }

  /// Drops loaded posts from newly blacklisted communities and refills
  /// from the current position. Called after a blacklist change.
  Future<void> pruneBlacklisted() async {
    if (!_applyBlacklist) return;
    final communities = _communities;
    if (communities == null || communities.filterRules.isEmpty) return;
    final before = _posts.length;
    _posts.removeWhere((post) => communities.postMatchesFilters(post));
    for (final post in _posts) {
      _seenIds.add(post.post.id);
    }
    notifySafely();
    if (_posts.length != before) {
      await loadMore();
    }
  }

  bool removePost(int postId) {
    final index = _posts.indexWhere((post) => post.post.id == postId);
    if (index == -1) return false;
    _posts.removeAt(index);
    _seenIds.remove(postId);
    notifySafely();
    return true;
  }

  Future<void> deletePost(PostView post) async {
    final index = _posts.indexWhere((p) => p.post.id == post.post.id);
    PostView? removed;
    if (index >= 0) {
      removed = _posts.removeAt(index);
      _seenIds.remove(post.post.id);
      notifySafely();
    }
    try {
      await _repository.deletePost(post.post.id);
    } on Object {
      if (removed != null) {
        _posts.insert(index.clamp(0, _posts.length), removed);
        _seenIds.add(post.post.id);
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

  Future<void> vote(PostView post, int direction) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to vote on posts.');
    }
    final current = _posts.firstWhere(
      (item) => item.post.id == post.post.id,
      orElse: () => post,
    );
    final newVote = current.myVote == direction ? 0 : direction;
    final delta = newVote - current.myVote;
    final optimistic = current.copyWith(
      myVote: newVote,
      counts: current.counts.copyWith(score: current.counts.score + delta),
    );
    replacePost(optimistic);
    try {
      final updated = await _repository.votePost(current.post.id, newVote);
      replacePost(updated);
    } on Object {
      replacePost(current);
      rethrow;
    }
  }

  Future<void> toggleSave(PostView post) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to save posts.');
    }
    final current = _posts.firstWhere(
      (item) => item.post.id == post.post.id,
      orElse: () => post,
    );
    final target = !current.saved;
    replacePost(current.copyWith(saved: target));
    try {
      final updated = await _repository.savePost(current.post.id, target);
      replacePost(updated);
    } on Object {
      replacePost(current);
      rethrow;
    }
  }

  List<PostView> _deduplicate(List<PostView> input) {
    final seen = <int>{};
    final output = <PostView>[];
    for (final post in input) {
      if (seen.add(post.post.id)) output.add(post);
    }
    return output;
  }
}
