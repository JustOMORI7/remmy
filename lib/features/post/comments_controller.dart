import '../../core/api/api_exception.dart';
import '../../core/state/base_controller.dart';
import '../../data/models/comment.dart';
import '../../data/models/enums.dart';
import '../../data/models/responses.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../communities/communities_controller.dart';
import '../shell/session_controller.dart';

/// A comment plus its visible child comments.
class CommentNode {
  CommentNode({required this.view, List<CommentNode>? children})
      : children = children ?? <CommentNode>[];

  CommentView view;
  List<CommentNode> children;
}

/// Loads, threads and mutates the comments for a single post.
class CommentsController extends BaseController {
  CommentsController({
    required LemmyRepository repository,
    required SessionController session,
    CommunitiesController? communities,
    required this.postId,
    CommentSortType sort = CommentSortType.hot,
    this.targetCommentId,
  })  : _repository = repository,
        _session = session,
        _communities = communities,
        _sort = sort;

  final LemmyRepository _repository;
  final SessionController _session;
  final CommunitiesController? _communities;
  final int postId;
  final int? targetCommentId;

  static const int _pageSize = 50;

  CommentSortType _sort;
  List<CommentView> _raw = <CommentView>[];
  List<CommentNode> _roots = <CommentNode>[];
  final Set<int> _collapsed = <int>{};
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  Object? _error;
  Object? _loadMoreError;
  bool _submitting = false;

  List<CommentNode> get roots => List<CommentNode>.unmodifiable(_roots);
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  Object? get error => _error;
  Object? get loadMoreError => _loadMoreError;
  bool get submitting => _submitting;
  CommentSortType get sort => _sort;

  int get loadedCount => _flattened.length;

  List<CommentNode> get _flattened {
    final output = <CommentNode>[];
    void walk(List<CommentNode> nodes) {
      for (final node in nodes) {
        output.add(node);
        walk(node.children);
      }
    }

    walk(_roots);
    return output;
  }

  bool isCollapsed(int id) => _collapsed.contains(id);

  bool containsComment(int id) => _raw.any((view) => view.comment.id == id);

  void toggleCollapsed(int id) {
    if (!_collapsed.add(id)) _collapsed.remove(id);
    notifySafely();
  }

  static const int _maxPages = 20;

  int get _orphanCount {
    final ids = _raw.map((v) => v.comment.id).toSet();
    return _raw.where((v) {
      final parent = v.comment.parentId;
      return parent != null && !ids.contains(parent);
    }).length;
  }

  Future<CommentPage> _fetchPage(int page) {
    return _repository.getComments(
      postId: postId,
      sort: _sort,
      page: page,
      limit: _pageSize,
    );
  }

  void _mergePage(List<CommentView> incoming) {
    final seen = _raw.map((v) => v.comment.id).toSet();
    _raw = <CommentView>[
      ..._raw,
      ...incoming.where((v) => seen.add(v.comment.id)),
    ];
  }

  /// Fetches pages starting at [_page] until every loaded comment's parent
  /// is also loaded (no orphan roots), an optional target comment appears,
  /// at least [minPages] pages were fetched, or the server runs out.
  Future<void> _fetchUntilResolved({int? targetId, int minPages = 1}) async {
    var fetched = 0;
    while (fetched < _maxPages) {
      final page = await _fetchPage(_page);
      _mergePage(page.comments);
      fetched += 1;
      _hasMore = page.comments.length >= _pageSize;
      _page += 1;
      final resolved =
          _orphanCount == 0 && (targetId == null || containsComment(targetId));
      if (resolved && fetched >= minPages) break;
      if (!_hasMore) break;
    }
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    _raw = <CommentView>[];
    _page = 1;
    notifySafely();
    try {
      await _fetchUntilResolved(targetId: targetCommentId);
      _roots = _buildTree(_raw);
      _loading = false;
      notifySafely();
    } on Object catch (error) {
      _loading = false;
      _error = error;
      notifySafely();
    }
  }

  Future<void> refresh() => _loadQuietly();

  Future<void> setSort(CommentSortType sort) async {
    if (_sort == sort) return;
    _sort = sort;
    await _loadQuietly();
  }

  Future<void> _loadQuietly() async {
    _error = null;
    notifySafely();
    try {
      final previousPages = (_page - 1).clamp(1, _maxPages);
      _raw = <CommentView>[];
      _page = 1;
      await _fetchUntilResolved(minPages: previousPages);
      _roots = _buildTree(_raw);
      notifySafely();
    } on Object catch (error) {
      _error = error;
      notifySafely();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    _loadMoreError = null;
    notifySafely();
    try {
      await _fetchUntilResolved();
      _roots = _buildTree(_raw);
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

  Future<void> vote(CommentView comment, int direction) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to vote on comments.');
    }
    final current = _find(comment.comment.id) ?? comment;
    final newVote = current.myVote == direction ? 0 : direction;
    final delta = newVote - current.myVote;
    final optimistic = current.copyWith(
      myVote: newVote,
      counts: current.counts.copyWith(score: current.counts.score + delta),
    );
    _replace(optimistic);
    try {
      final updated =
          await _repository.voteComment(comment.comment.id, newVote);
      _replace(updated);
    } on Object {
      _replace(current);
      rethrow;
    }
  }

  Future<void> toggleSave(CommentView comment) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to save comments.');
    }
    final current = _find(comment.comment.id) ?? comment;
    final target = !current.saved;
    _replace(current.copyWith(saved: target));
    try {
      final updated = await _repository.saveComment(comment.comment.id, target);
      _replace(updated);
    } on Object {
      _replace(current);
      rethrow;
    }
  }

  CommentView? findById(int id) => _find(id);

  /// Finds a node (with its subtree) by comment id.
  CommentNode? findNode(int id) {
    CommentNode? found;
    void walk(List<CommentNode> nodes) {
      for (final node in nodes) {
        if (found != null) return;
        if (node.view.comment.id == id) {
          found = node;
          return;
        }
        walk(node.children);
      }
    }

    walk(_roots);
    return found;
  }

  /// Loaded ancestors of [id] from the root down to its parent.
  List<CommentView> ancestorsOf(int id) {
    final view = _find(id);
    if (view == null) return const [];
    final result = <CommentView>[];
    for (final ancestorId in view.comment.pathIds) {
      if (ancestorId == id) break;
      final ancestor = _find(ancestorId);
      if (ancestor != null) result.add(ancestor);
    }
    return result;
  }

  Future<void> edit(CommentView comment, String content) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to edit comments.');
    }
    final current = _find(comment.comment.id) ?? comment;
    final editedComment = current.comment.copyWith(
      content: content.trim(),
    );
    _replace(current.copyWith(comment: editedComment));
    try {
      final updated =
          await _repository.editComment(comment.comment.id, content);
      _replace(updated);
    } on Object {
      _replace(current);
      rethrow;
    }
  }

  Future<void> delete(CommentView comment) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to delete comments.');
    }
    final savedRaw = List<CommentView>.of(_raw);
    final savedRoots = _roots;
    _raw = _raw.where((v) => v.comment.id != comment.comment.id).toList();
    _roots = _buildTree(_raw);
    notifySafely();
    try {
      await _repository.deleteComment(comment.comment.id);
    } on Object {
      _raw = savedRaw;
      _roots = savedRoots;
      notifySafely();
      rethrow;
    }
  }

  Future<CommentView> reply({
    required String content,
    required int postId,
    int? parentId,
  }) async {
    if (!_session.isAuthenticated) {
      throw const ApiException('Sign in to comment.');
    }
    _submitting = true;
    notifySafely();
    try {
      final created = await _repository.createComment(
        postId: postId,
        content: content,
        parentId: parentId,
      );
      await _loadQuietly();
      if (!containsComment(created.comment.id)) {
        _mergePage([created]);
        _roots = _buildTree(_raw);
        notifySafely();
      }
      return created;
    } finally {
      _submitting = false;
      notifySafely();
    }
  }

  /// Drops comments matching filter rules and their whole subtrees.
  List<CommentView> _applyCommentFilters(List<CommentView> comments) {
    final communities = _communities;
    if (communities == null || communities.filterRules.isEmpty) {
      return comments;
    }
    final hiddenIds = <int>{};
    for (final view in comments) {
      if (communities.commentMatchesFilters(view)) {
        hiddenIds.add(view.comment.id);
      }
    }
    if (hiddenIds.isEmpty) return comments;
    bool isHidden(CommentView view) {
      for (final id in view.comment.pathIds) {
        if (hiddenIds.contains(id)) return true;
      }
      return false;
    }

    return comments.where((v) => !isHidden(v)).toList(growable: false);
  }

  List<CommentNode> _buildTree(List<CommentView> comments) {
    comments = _applyCommentFilters(comments);
    final nodes = <int, CommentNode>{
      for (final view in comments) view.comment.id: CommentNode(view: view),
    };
    final roots = <CommentNode>[];
    for (final view in comments) {
      final node = nodes[view.comment.id]!;
      final parent = _nearestLoadedAncestor(view, nodes);
      if (parent != null) {
        parent.children.add(node);
      } else {
        roots.add(node);
      }
    }
    void sortNodes(List<CommentNode> list) {
      list.sort(_compare);
      for (final node in list) {
        sortNodes(node.children);
      }
    }

    sortNodes(roots);
    return roots;
  }

  /// The deepest ancestor of [view] (by its path) present in [nodes], or
  /// null for roots. Falls back past a missing immediate parent (e.g. a
  /// deleted parent the server omitted) so replies stay in their thread.
  CommentNode? _nearestLoadedAncestor(
    CommentView view,
    Map<int, CommentNode> nodes,
  ) {
    final pathIds = view.comment.pathIds;
    for (var i = pathIds.length - 2; i >= 0; i--) {
      final ancestor = nodes[pathIds[i]];
      if (ancestor != null) return ancestor;
    }
    return null;
  }

  int _compare(CommentNode a, CommentNode b) {
    final timeA = a.view.comment.published ?? a.view.counts.published;
    final timeB = b.view.comment.published ?? b.view.counts.published;
    switch (_sort) {
      case CommentSortType.newest:
        return (timeB ?? DateTime(0)).compareTo(timeA ?? DateTime(0));
      case CommentSortType.old:
        return (timeA ?? DateTime(0)).compareTo(timeB ?? DateTime(0));
      case CommentSortType.top:
        return b.view.counts.score.compareTo(a.view.counts.score);
      case CommentSortType.controversial:
        return a.view.counts.score.compareTo(b.view.counts.score);
      case CommentSortType.hot:
        final score = b.view.counts.score.compareTo(a.view.counts.score);
        if (score != 0) return score;
        return (timeB ?? DateTime(0)).compareTo(timeA ?? DateTime(0));
    }
  }

  CommentView? _find(int id) {
    for (final node in _flattened) {
      if (node.view.comment.id == id) return node.view;
    }
    return null;
  }

  void _replace(CommentView view) {
    void walk(List<CommentNode> nodes) {
      for (final node in nodes) {
        if (node.view.comment.id == view.comment.id) {
          node.view = view;
          return;
        }
        walk(node.children);
      }
    }

    walk(_roots);
    notifySafely();
  }
}
