import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/enum_labels.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/comment.dart';
import '../../data/models/enums.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/action_pills.dart';
import '../../widgets/avatars.dart';
import '../../widgets/deletion_label.dart';
import '../../widgets/markdown_toolbar.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/nsfw_badge.dart';
import '../../widgets/post_media.dart';
import '../../widgets/sensitive_reveal.dart';
import '../../widgets/video_player_view.dart';
import '../../widgets/swipe_actions.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../create/edit_post_screen.dart';
import '../communities/communities_controller.dart';
import '../community/community_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';
import 'comments_controller.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    this.initialPost,
    this.targetCommentId,
    this.onPostChanged,
    this.onPostDeleted,
  });

  final int postId;
  final PostView? initialPost;
  final int? targetCommentId;
  final ValueChanged<PostView>? onPostChanged;
  final ValueChanged<int>? onPostDeleted;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class CommentRowData {
  const CommentRowData({
    required this.node,
    required this.depth,
    this.isExpander = false,
    this.hiddenCount = 0,
    this.continuationOf,
    this.continuationOfId,
  });

  final CommentNode node;

  /// Display depth (rebased, capped at [kMaxDisplayDepth]).
  final int depth;

  /// True for the "show more replies" placeholder row under a boundary node.
  final bool isExpander;
  final int hiddenCount;

  /// Creator name of the boundary parent when this row was re-based.
  final String? continuationOf;
  final int? continuationOfId;
}

/// Maximum indent level rendered before deeper replies hide behind an
/// expander row. Display depth resets below an expanded boundary, so very
/// deep threads stay readable without shrinking text or indent steps.
const int kMaxDisplayDepth = 4;

int _subtreeCount(CommentNode node) {
  var count = 1;
  for (final child in node.children) {
    count += _subtreeCount(child);
  }
  return count;
}

/// Flattens a comment tree for display with progressive disclosure: beyond
/// [kMaxDisplayDepth], descendants are hidden behind an expander row until
/// their boundary ancestor is in [expandedSegments], then they render with
/// display depth re-based at the cap (with a continuation breadcrumb).
List<CommentRowData> buildCommentRows(
  List<CommentNode> roots, {
  required bool Function(int id) isCollapsed,
  required Set<int> expandedSegments,
}) {
  final rows = <CommentRowData>[];

  void walk(
    List<CommentNode> nodes,
    int displayDepth,
    String? continuationOf,
    int? continuationOfId,
  ) {
    for (final node in nodes) {
      rows.add(
        CommentRowData(
          node: node,
          depth: displayDepth,
          continuationOf: continuationOf,
          continuationOfId: continuationOfId,
        ),
      );
      if (isCollapsed(node.view.comment.id)) continue;
      if (node.children.isEmpty) continue;
      if (displayDepth >= kMaxDisplayDepth &&
          !expandedSegments.contains(node.view.comment.id)) {
        rows.add(
          CommentRowData(
            node: node,
            depth: displayDepth,
            isExpander: true,
            hiddenCount: _subtreeCount(node) - 1,
          ),
        );
        continue;
      }
      final childDepth = displayDepth >= kMaxDisplayDepth
          ? kMaxDisplayDepth
          : displayDepth + 1;
      final childContinuation = displayDepth >= kMaxDisplayDepth
          ? node.view.creator.displayNameOrName
          : null;
      final childContinuationId =
          displayDepth >= kMaxDisplayDepth ? node.view.comment.id : null;
      walk(node.children, childDepth, childContinuation, childContinuationId);
    }
  }

  walk(roots, 0, null, null);
  return rows;
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late final CommentsController _comments;
  late final ScrollController _scroll;
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  final GlobalKey _commentsHeaderKey = GlobalKey();
  final GlobalKey _targetCommentKey = GlobalKey();
  final Map<int, GlobalKey> _rootCommentKeys = {};
  final List<int> _windowStack = <int>[];
  bool _scrolledToTarget = false;

  PostView? _post;
  List<PostView> _crossPosts = const [];
  bool _loadingPost = false;
  Object? _postError;
  int? _replyToId;
  CommentView? _editingComment;
  String? _replyToName;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _loadingPost = _post == null;
    _scroll = ScrollController()..addListener(_onScroll);
    _comments = CommentsController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
      communities: context.read<CommunitiesController>(),
      postId: widget.postId,
      sort: context.read<SettingsController>().defaultCommentSort,
      targetCommentId: widget.targetCommentId,
    );
    _comments.addListener(_maybeScrollToTargetComment);
    _comments.load();
    _loadPost(silent: _post != null);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 900) {
      _comments.loadMore();
    }
  }

  @override
  void dispose() {
    _comments.removeListener(_maybeScrollToTargetComment);
    _composer.dispose();
    _composerFocus.dispose();
    _scroll.dispose();
    _comments.dispose();
    super.dispose();
  }

  void _maybeScrollToTargetComment() {
    final targetId = widget.targetCommentId;
    if (targetId == null || _scrolledToTarget || _comments.loading) return;
    if (!_comments.containsComment(targetId)) return;
    _scrolledToTarget = true;
    _scrollToComment(targetId);
  }

  Future<void> _loadPost({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loadingPost = true;
        _postError = null;
      });
    }
    try {
      final detail =
          await context.read<LemmyRepository>().getPostDetail(widget.postId);
      if (!mounted) return;
      setState(() {
        _post = detail.post;
        _crossPosts = detail.crossPosts
            .where((cp) => cp.post.id != widget.postId)
            .toList();
        _loadingPost = false;
      });
      widget.onPostChanged?.call(detail.post);
    } on Object catch (error) {
      if (!mounted || silent) return;
      setState(() {
        _loadingPost = false;
        _postError = error;
      });
    }
  }

  GlobalKey _keyForComment(int commentId) {
    if (commentId == widget.targetCommentId) return _targetCommentKey;
    return _rootCommentKeys.putIfAbsent(commentId, GlobalKey.new);
  }

  GlobalKey _rootKeyFor(int commentId) => _keyForComment(commentId);

  /// Positions the window stack so [id] is visible (deep targets open
  /// inside successive windows), then scrolls to it.
  void _scrollToComment(int id) {
    final ancestors = _comments.ancestorsOf(id);
    final targetDepth = ancestors.length;
    final newStack = <int>[];
    var base = 0;
    while (targetDepth - base > kMaxDisplayDepth) {
      base += kMaxDisplayDepth;
      newStack.add(ancestors[base].comment.id);
    }
    var changed = newStack.length != _windowStack.length;
    if (!changed) {
      for (var i = 0; i < newStack.length; i++) {
        if (newStack[i] != _windowStack[i]) {
          changed = true;
          break;
        }
      }
    }
    if (changed && mounted) {
      setState(() {
        _windowStack
          ..clear()
          ..addAll(newStack);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final rows = _flattenComments();
      final idx = rows.indexWhere((r) => r.node.view.comment.id == id);
      if (idx < 0) return;
      final approx =
          (420.0 + idx * 120.0).clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.jumpTo(approx);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _keyForComment(id).currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: 0.14,
          );
        }
      });
    });
  }

  /// The comment nodes currently shown as top-level roots: the full thread,
  /// or the single window-root subtree when a window is active.
  List<CommentNode> _visibleRoots() {
    if (_windowStack.isEmpty) return _comments.roots;
    final node = _comments.findNode(_windowStack.last);
    return node == null ? const [] : [node];
  }

  void _pushWindow(int commentId) {
    if (_comments.findNode(commentId) == null) return;
    setState(() => _windowStack.add(commentId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _popWindow() {
    if (_windowStack.isEmpty) return;
    final popped = _windowStack.last;
    _scrollToComment(popped);
  }

  void _openThread(int commentId) => _pushWindow(commentId);

  void _scrollToNextRootComment() {
    final rows = _flattenComments();
    for (final row in rows) {
      if (row.depth != 0) continue;
      final key = _rootKeyFor(row.node.view.comment.id);
      final ctx = key.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top > 130) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: 0.08,
        );
        return;
      }
    }
    if (_scroll.hasClients) {
      final target =
          (_scroll.offset + _scroll.position.viewportDimension * 0.75)
              .clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _applyPost(PostView post) {
    if (!mounted) return;
    setState(() => _post = post);
    widget.onPostChanged?.call(post);
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content:
              Text(friendlyLocalized(AppLocalizations.of(context), error))),
    );
  }

  Future<bool> _ensureSignedIn(String action) {
    return requireAuthentication(
      context,
      context.read<SessionController>(),
      action: action,
    );
  }

  Future<void> _votePost(int direction) async {
    final post = _post;
    if (post == null) return;
    if (!await _ensureSignedIn('vote on posts') || !mounted) return;
    hapticTap(context);
    final newVote = post.myVote == direction ? 0 : direction;
    final delta = newVote - post.myVote;
    final optimistic = post.copyWith(
      myVote: newVote,
      counts: post.counts.copyWith(score: post.counts.score + delta),
    );
    _applyPost(optimistic);
    try {
      final updated =
          await context.read<LemmyRepository>().votePost(post.post.id, newVote);
      _applyPost(updated);
    } on Object catch (error) {
      _applyPost(post);
      _showError(error);
    }
  }

  Future<void> _savePost() async {
    final l = AppLocalizations.of(context);
    final post = _post;
    if (post == null) return;
    if (!await _ensureSignedIn('save posts') || !mounted) return;
    hapticTap(context);
    final target = !post.saved;
    _applyPost(post.copyWith(saved: target));
    try {
      final updated =
          await context.read<LemmyRepository>().savePost(post.post.id, target);
      _applyPost(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(target ? l.postSavedMsg : l.postUnsavedMsg)),
      );
    } on Object catch (error) {
      _applyPost(post);
      _showError(error);
    }
  }

  Future<void> _voteComment(CommentView comment, int direction) async {
    if (!await _ensureSignedIn('vote on comments') || !mounted) return;
    hapticTap(context);
    try {
      await _comments.vote(comment, direction);
    } on Object catch (error) {
      _showError(error);
    }
  }

  Future<void> _saveComment(CommentView comment) async {
    if (!await _ensureSignedIn('save comments') || !mounted) return;
    hapticTap(context);
    try {
      await _comments.toggleSave(comment);
    } on Object catch (error) {
      _showError(error);
    }
  }

  void _startReply(CommentView? comment) {
    setState(() {
      _replyToId = comment?.comment.id;
      _replyToName = comment?.creator.name;
    });
    _composerFocus.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyToId = null;
      _replyToName = null;
    });
    _composerFocus.unfocus();
  }

  void _startEdit(CommentView comment) {
    setState(() {
      _editingComment = comment;
      _replyToId = null;
      _replyToName = null;
      _composer.text = comment.comment.content;
    });
    _composerFocus.requestFocus();
  }

  void _cancelEdit() {
    setState(() {
      _editingComment = null;
      _composer.clear();
    });
    _composerFocus.unfocus();
  }

  Future<void> _deleteComment(CommentView comment) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteCommentQuestion),
        content: Text(
          l.deleteCommentBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_editingComment?.comment.id == comment.comment.id) _cancelEdit();
    try {
      await _comments.delete(comment);
      if (!mounted) return;
      final post = _post;
      if (post != null) {
        _applyPost(
          post.copyWith(
            counts: post.counts.copyWith(
              comments: (post.counts.comments - 1).clamp(0, 1 << 30),
            ),
          ),
        );
      }
    } on Object catch (error) {
      _showError(error);
    }
  }

  Future<void> _editOwnPost() async {
    final post = _post;
    if (post == null) return;
    final updated = await Navigator.of(context).push<PostView>(
      MaterialPageRoute(builder: (_) => EditPostScreen(post: post)),
    );
    if (updated != null && mounted) _applyPost(updated);
  }

  Future<String?> _promptReportReason(String title) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).reportReasonHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(AppLocalizations.of(context).reportAction),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty) return null;
    return reason;
  }

  Future<void> _reportPost() async {
    final l = AppLocalizations.of(context);
    final post = _post;
    if (post == null) return;
    final reason = await _promptReportReason(l.reportPost);
    if (reason == null || !mounted) return;
    try {
      await context.read<LemmyRepository>().createPostReport(
            postId: post.post.id,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.postReported)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    }
  }

  Future<void> _blacklistPostCommunity() async {
    final post = _post;
    if (post == null) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final ok = await context.read<CommunitiesController>().blacklistCommunity(
            CommunitySummary.fromCommunitySummary(post.community),
          );
      if (!mounted) return;
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(l.blacklistedMsg(post.community.name))),
      );
      navigator.pop();
    } on Object catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyLocalized(l, error))),
      );
    }
  }

  Future<void> _hidePost() async {
    final l = AppLocalizations.of(context);
    final post = _post;
    if (post == null) return;
    try {
      await context
          .read<LemmyRepository>()
          .hidePost(post.post.id, !post.hidden);
      if (!mounted) return;
      _applyPost(post.copyWith(hidden: !post.hidden));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(post.hidden ? l.postUnhiddenMsg : l.postHiddenMsg)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    }
  }

  Future<void> _reportComment(CommentView comment) async {
    final l = AppLocalizations.of(context);
    final reason = await _promptReportReason(l.reportComment);
    if (reason == null || !mounted) return;
    try {
      await context.read<LemmyRepository>().createCommentReport(
            commentId: comment.comment.id,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.commentReported)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    }
  }

  Future<void> _deleteOwnPost() async {
    final l = AppLocalizations.of(context);
    final post = _post;
    if (post == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deletePostQuestion),
        content: Text(
          l.deletePostBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<LemmyRepository>().deletePost(post.post.id);
      if (!mounted) return;
      widget.onPostDeleted?.call(post.post.id);
      Navigator.of(context).pop();
    } on Object catch (error) {
      _showError(error);
    }
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    if (!await _ensureSignedIn('comment') || !mounted) return;
    setState(() => _sending = true);
    try {
      if (_editingComment != null) {
        await _comments.edit(_editingComment!, text);
        if (!mounted) return;
        _cancelEdit();
        return;
      }
      await _comments.reply(
        content: text,
        postId: widget.postId,
        parentId: _replyToId,
      );
      if (!mounted) return;
      _composer.clear();
      _cancelReply();
      final post = _post;
      if (post != null) {
        _applyPost(
          post.copyWith(
            counts: post.counts.copyWith(comments: post.counts.comments + 1),
          ),
        );
      }
    } on Object catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openExternal(String? url) async {
    if (url == null || url.isEmpty) return;
    final session = context.read<SessionController>();
    await LinkHandler.open(
      context,
      url,
      instanceBase: session.instanceUrl ?? '',
    );
  }

  void _openCommunity(PostView post) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommunityScreen(
          communityId: post.community.id,
          communityName: post.community.name,
        ),
      ),
    );
  }

  void _openUser(PostView post) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: post.creator),
      ),
    );
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _scrollToComments() {
    final context = _commentsHeaderKey.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0,
    );
  }

  List<CommentRowData> _flattenComments() => buildCommentRows(
        _visibleRoots(),
        isCollapsed: _comments.isCollapsed,
        expandedSegments: const {},
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();

    return PopScope(
      canPop: _windowStack.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _popWindow();
      },
      child: Scaffold(
        appBar: DetailAppBar(
          title: l.postTitle,
          session: session,
          onProfile: _openProfile,
          actions: [
            if (_post != null)
              PopupMenuButton<String>(
                tooltip: l.postOptions,
                icon: const Icon(Icons.more_horiz_rounded, size: 21),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      _editOwnPost();
                    case 'delete':
                      _deleteOwnPost();
                    case 'hide':
                      _hidePost();
                    case 'report':
                      _reportPost();
                    case 'copy_link':
                      final link = _post!.link;
                      if (link.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: link));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l.linkCopied)),
                        );
                      }
                    case 'copy_title':
                      if (_post!.post.name.trim().isNotEmpty) {
                        Clipboard.setData(
                          ClipboardData(text: _post!.post.name),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l.titleCopied)),
                        );
                      }
                    case 'blacklist':
                      _blacklistPostCommunity();
                    case 'copy_body':
                      if (_post!.post.body.trim().isNotEmpty) {
                        Clipboard.setData(
                          ClipboardData(text: _post!.post.body),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l.bodyCopied)),
                        );
                      }
                  }
                },
                itemBuilder: (context) {
                  final isOwn = session.myUser?.person.id == _post!.creator.id;
                  return [
                    if (isOwn) ...[
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(l.editPostTitle),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(l.deletePost),
                      ),
                    ],
                    if (session.isAuthenticated) ...[
                      PopupMenuItem(
                        value: 'hide',
                        child: Text(_post!.hidden
                            ? l.unhidePostAction
                            : l.hidePostAction),
                      ),
                      if (!isOwn)
                        PopupMenuItem(
                          value: 'report',
                          child: Text(l.reportPost),
                        ),
                    ],
                    if (_post!.link.isNotEmpty)
                      PopupMenuItem(
                        value: 'copy_link',
                        child: Text(l.copyLink),
                      ),
                    if (_post!.post.name.trim().isNotEmpty)
                      PopupMenuItem(
                        value: 'copy_title',
                        child: Text(l.copyTitle),
                      ),
                    if (_post!.post.body.trim().isNotEmpty)
                      PopupMenuItem(
                        value: 'copy_body',
                        child: Text(l.copyBody),
                      ),
                    PopupMenuItem(
                      value: 'blacklist',
                      child: Text(l.blacklistCommunity),
                    ),
                  ];
                },
              ),
            IconButton(
              tooltip: l.conversationRefresh,
              onPressed: () {
                _loadPost();
                _comments.refresh();
              },
              icon: Icon(Icons.refresh_rounded, size: 21),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: _comments,
                builder: (context, _) => _buildBody(_post, session),
              ),
            ),
            _buildComposer(session),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(PostView? post, SessionController session) {
    final l = AppLocalizations.of(context);
    if (_loadingPost && post == null) {
      return LoadingView(message: l.loadingPost);
    }
    if (_postError != null && post == null) {
      return ErrorView(
        message: friendlyLocalized(AppLocalizations.of(context), _postError!),
        onRetry: _loadPost,
      );
    }
    if (post == null) {
      return EmptyView(
        icon: Icons.article_outlined,
        message: l.postNotAvailable,
      );
    }
    final policy = ContentPolicy.of(context);
    if (post.isNsfw && policy.hidesSensitive) {
      return EmptyView(
        icon: Icons.visibility_off_outlined,
        title: l.postHiddenTitle,
        message: l.postHiddenSensitive,
      );
    }

    final rows = _flattenComments();
    final content = RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: () async {
        await Future.wait([_loadPost(), _comments.refresh()]);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                  child: _PostHeader(
                post: post,
                session: session,
                onVote: _votePost,
                onSave: _savePost,
                onCommunity: () => _openCommunity(post),
                onUser: () => _openUser(post),
                onComments: _scrollToComments,
                onOpenLink: () => _openExternal(post.post.url),
                onOpenImage: () {
                  final image = post.detailImageUrl;
                  if (image == null) return;
                  Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ImagePreviewScreen(
                        imageUrl: image,
                        altText: post.post.altText,
                      ),
                    ),
                  );
                },
              )),
              if (_crossPosts.isNotEmpty)
                SliverToBoxAdapter(
                  child: _CrossPostsBar(
                    crossPosts: _crossPosts,
                    onOpen: (cp) {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => PostDetailScreen(
                            postId: cp.post.id,
                            initialPost: cp,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              SliverToBoxAdapter(
                child: _CommentsHeader(
                  key: _commentsHeaderKey,
                  controller: _comments,
                  fallbackCount: post.counts.comments,
                  onSort: (sort) => _comments.setSort(sort),
                  onReply: () => _startReply(null),
                ),
              ),
              if (_comments.loading && rows.isEmpty)
                SliverToBoxAdapter(
                  child: LoadingView(message: l.loadingComments),
                )
              else if (_comments.error != null && rows.isEmpty)
                SliverToBoxAdapter(
                  child: ErrorView(
                    compact: true,
                    message: friendlyLocalized(
                        AppLocalizations.of(context), _comments.error!),
                    onRetry: _comments.load,
                  ),
                )
              else if (rows.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 34),
                    child: EmptyView(
                      icon: Icons.mode_comment_outlined,
                      title: l.noCommentsYet,
                      message: l.startConversation,
                    ),
                  ),
                )
              else if (_windowStack.isNotEmpty)
                SliverToBoxAdapter(
                  child: _WindowHeaderBar(onBack: _popWindow),
                ),
              SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final row = rows[index];
                  if (row.isExpander) {
                    return _CommentExpanderTile(
                      count: row.hiddenCount,
                      depth: row.depth,
                      onTap: () => _pushWindow(
                        row.node.view.comment.id,
                      ),
                    );
                  }
                  final isTarget =
                      row.node.view.comment.id == widget.targetCommentId;
                  return _CommentTile(
                    key: _keyForComment(row.node.view.comment.id),
                    node: row.node,
                    depth: row.depth,
                    highlighted: isTarget,
                    collapsed: _comments.isCollapsed(
                      row.node.view.comment.id,
                    ),
                    onToggle: () => _comments.toggleCollapsed(
                      row.node.view.comment.id,
                    ),
                    onVote: (direction) =>
                        _voteComment(row.node.view, direction),
                    onReply: () => _startReply(row.node.view),
                    isOwn:
                        session.myUser?.person.id == row.node.view.creator.id,
                    onEdit: () => _startEdit(row.node.view),
                    onDelete: () => _deleteComment(row.node.view),
                    onViewThread: row.node.children.isNotEmpty ||
                            row.node.view.comment.parentId != null
                        ? () => _openThread(row.node.view.comment.id)
                        : null,
                    onReport: session.isAuthenticated
                        ? () => _reportComment(row.node.view)
                        : null,
                    onSave: () => _saveComment(row.node.view),
                    onUser: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            UserProfileScreen(person: row.node.view.creator),
                      ),
                    ),
                    instanceBase: session.instanceUrl ?? '',
                    isPostAuthor: row.node.view.creator.id == post.creator.id,
                  );
                },
              ),
              if (rows.isNotEmpty)
                SliverToBoxAdapter(
                  child: _CommentsFooter(controller: _comments),
                ),
              SliverToBoxAdapter(child: SizedBox(height: 22)),
            ],
          ),
        ),
      ),
    );
    final hasRootComments = rows.any((r) => r.depth == 0);
    Widget body = content;
    if (post.isNsfw && policy.blursSensitive) {
      body = SensitiveReveal(
        label: l.sensitivePost,
        borderRadius: 0,
        child: content,
      );
    }
    if (!hasRootComments) return body;
    return Stack(
      children: [
        body,
        Positioned(
          right: 16,
          bottom: 16,
          child: Tooltip(
            message: l.nextThread,
            child: Material(
              color: context.colors.surfaceRaised,
              elevation: 3,
              shape: CircleBorder(
                side: BorderSide(color: context.colors.border),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _scrollToNextRootComment,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComposer(SessionController session) {
    final l = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: session.isAuthenticated
            ? Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_editingComment != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 15,
                              color: context.colors.accent,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l.editingComment,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            InkResponse(
                              onTap: _cancelEdit,
                              radius: 16,
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: context.colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_replyToName != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.reply_rounded,
                              size: 15,
                              color: context.colors.accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l.replyingTo(_replyToName!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            InkResponse(
                              onTap: _cancelReply,
                              radius: 16,
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: context.colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _composer,
                            focusNode: _composerFocus,
                            enabled: !_sending,
                            minLines: 1,
                            maxLines: 5,
                            textCapitalization: TextCapitalization.sentences,
                            keyboardType: TextInputType.multiline,
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: InputDecoration(
                              hintText: _replyToId == null
                                  ? l.addCommentHint
                                  : l.writeReplyHint,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 42,
                          height: 42,
                          child: FilledButton(
                            onPressed: _sending ? null : _send,
                            style: FilledButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(42, 42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: _sending
                                ? SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.colors.onAccent,
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    size: 18,
                                    color: context.colors.onAccent,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: MarkdownToolbar(
                        controller: _composer,
                        enabled: !_sending,
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.signInToCommentShare,
                        style: TextStyle(
                          color: context.colors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    FilledButton(
                      onPressed: () => _ensureSignedIn('comment'),
                      style: FilledButton.styleFrom(
                        minimumSize: Size(48, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: Text(l.signIn),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _PostHeader extends StatelessWidget {
  const _PostHeader({
    required this.post,
    required this.session,
    required this.onVote,
    required this.onSave,
    required this.onCommunity,
    required this.onUser,
    required this.onComments,
    required this.onOpenLink,
    required this.onOpenImage,
  });

  final PostView post;
  final SessionController session;
  final ValueChanged<int> onVote;
  final VoidCallback onSave;
  final VoidCallback onCommunity;
  final VoidCallback onUser;
  final VoidCallback onComments;
  final VoidCallback onOpenLink;
  final VoidCallback onOpenImage;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final body = post.post.body.trim();
    final image = post.detailImageUrl;
    final host = post.externalHost;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onCommunity,
            child: Row(
              children: [
                CommunityAvatar(
                  name: post.community.name,
                  imageUrl: post.community.icon,
                  size: 29,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'c/${post.community.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: onUser,
                        child: Text(
                          l.postedByLine(
                              post.creator.name,
                              RelativeTime.longLocalized(
                                  l,
                                  post.counts.published ??
                                      post.post.published)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  post.post.name,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.26,
                    letterSpacing: -0.25,
                  ),
                ),
              ),
              if (post.isNsfw) ...[
                SizedBox(width: 8),
                Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: NsfwBadge(),
                ),
              ],
            ],
          ),
          if (post.isRemoved || post.isAuthorDeleted) ...[
            SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.block_rounded,
                  size: 15,
                  color: context.colors.textMuted,
                ),
                SizedBox(width: 7),
                Text(
                  post.isRemoved ? l.postRemovedBanner : l.postDeletedBanner,
                  style: TextStyle(
                    color: context.colors.textMuted,
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
          if (body.isNotEmpty && !post.isRemoved) ...[
            const SizedBox(height: 12),
            MarkdownView(
              data: body,
              instanceBase: session.instanceUrl ?? '',
              selectable: true,
            ),
          ],
          if (post.isVideoPost && post.videoUrl != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: VideoPlayerView(
                url: post.videoUrl!,
                posterUrl: post.post.thumbnailUrl ?? image,
                autoplay: (maybeSettings(context)?.videoAutoplay ?? false) &&
                    !(maybeSettings(context)?.isDataSaver ?? false),
              ),
            ),
          ] else if (image != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: PostMedia(
                imageUrl: image,
                aspectRatio: (maybeSettings(context)?.imageHeightMode ??
                            PostImageHeight.cropped) ==
                        PostImageHeight.natural
                    ? (post.imageAspectRatio ?? (16 / 9))
                        .clamp(0.6, 2.2)
                        .toDouble()
                    : 16 / 9,
                altText: post.post.altText,
                blurred: maybeSettings(context)?.blurMedia ?? false,
                onTap: onOpenImage,
              ),
            ),
          ],
          if (post.post.url != null && host != null) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: onOpenLink,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: context.colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.colors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: context.colors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: context.colors.textFaint,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (post.post.isLocked) ...[
            SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.lock_outline_rounded,
                    size: 14, color: context.colors.textMuted),
                SizedBox(width: 6),
                Text(
                  l.postLocked,
                  style: TextStyle(
                      color: context.colors.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ],
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 116,
                child: VotePill(
                  score: post.counts.score,
                  myVote: post.myVote,
                  onVote: onVote,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 92,
                child: CountPill(
                  icon: Icons.mode_comment_outlined,
                  count: post.counts.comments,
                  semanticLabel: l.jumpToComments,
                  onTap: onComments,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 56,
                child: IconActionPill(
                  icon: Icons.ios_share_rounded,
                  tooltip: l.copyLink,
                  onTap: post.link.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: post.link));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l.linkCopied)),
                          );
                        },
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 56,
                child: IconActionPill(
                  icon: post.saved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  tooltip: post.saved ? 'Unsave' : l.saveAction,
                  active: post.saved,
                  onTap: onSave,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _CommentsFooter extends StatelessWidget {
  const _CommentsFooter({required this.controller});

  final CommentsController controller;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (controller.loadingMore) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (controller.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                friendlyLocalized(
                    AppLocalizations.of(context), controller.loadMoreError!),
                style: TextStyle(
                  color: context.colors.textMuted,
                  fontSize: 11,
                ),
              ),
            ),
            TextButton(
              onPressed: controller.loadMore,
              child: Text(l.retryAction),
            ),
          ],
        ),
      );
    }
    if (!controller.hasMore) {
      return SizedBox(height: 8);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: OutlinedButton.icon(
        onPressed: controller.loadMore,
        icon: Icon(Icons.expand_more_rounded, size: 18),
        label: Text(l.loadMoreComments),
        style: OutlinedButton.styleFrom(
          minimumSize: Size(48, 42),
        ),
      ),
    );
  }
}

class _CommentsHeader extends StatelessWidget {
  const _CommentsHeader({
    super.key,
    required this.controller,
    required this.fallbackCount,
    required this.onSort,
    required this.onReply,
  });

  final CommentsController controller;
  final int fallbackCount;
  final ValueChanged<CommentSortType> onSort;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 2),
      child: Row(
        children: [
          Text(
            l.commentsHeader,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          SizedBox(width: 7),
          Text(
            '${math.max(controller.loadedCount, fallbackCount)}',
            style: TextStyle(
              color: context.colors.textMuted,
              fontSize: 12,
            ),
          ),
          Spacer(),
          TextButton.icon(
            onPressed: onReply,
            icon: Icon(Icons.reply_rounded, size: 16),
            label: Text(l.commentAction),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
          PopupMenuButton<CommentSortType>(
            tooltip: l.sortComments,
            initialValue: controller.sort,
            color: context.colors.surfaceRaised,
            onSelected: onSort,
            itemBuilder: (context) => [
              for (final sort in CommentSortType.values)
                PopupMenuItem(
                  value: sort,
                  child: Text(
                    commentSortLabel(l, sort),
                    style: TextStyle(
                      color: sort == controller.sort
                          ? context.colors.accent
                          : context.colors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Icon(
                Icons.sort_rounded,
                size: 19,
                color: context.colors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    super.key,
    required this.node,
    required this.depth,
    required this.collapsed,
    required this.onToggle,
    required this.onVote,
    required this.onReply,
    required this.onSave,
    required this.onUser,
    required this.instanceBase,
    required this.isPostAuthor,
    this.isOwn = false,
    this.highlighted = false,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.onViewThread,
  });

  final CommentNode node;
  final int depth;
  final bool collapsed;
  final VoidCallback onToggle;
  final ValueChanged<int> onVote;
  final VoidCallback onReply;
  final VoidCallback onSave;
  final VoidCallback onUser;
  final String instanceBase;
  final bool isPostAuthor;
  final bool isOwn;
  final bool highlighted;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onViewThread;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = node.view;
    final comment = view.comment;
    final deletionText = deletionNotice(
      l,
      removed: comment.isRemoved,
      deleted: comment.isDeleted,
    );
    final indent = math.min(depth, 6) * 14.0;
    final scoreColor = view.myVote == 1
        ? context.colors.accent
        : view.myVote == -1
            ? context.colors.downvote
            : context.colors.textMuted;

    final swipeSettings = maybeSettings(context);
    final swipeEnabled = swipeSettings?.swipeEnabled ?? true;
    return SwipeActions(
      enabled: swipeEnabled && !collapsed,
      lightFactor: swipeSettings?.swipeLightFactor ?? 0.25,
      heavyFactor: swipeSettings?.swipeHeavyFactor ?? 0.5,
      startToEnd: SwipeActionSpec(
        icon: Icons.reply_rounded,
        label: l.replyAction,
        onTrigger: onReply,
      ),
      startToEndHeavy: SwipeActionSpec(
        icon: Icons.arrow_upward_rounded,
        label: l.swipeUpvote,
        color: context.colors.accent,
        onTrigger: () => onVote(1),
      ),
      endToStartHeavy: SwipeActionSpec(
        icon: Icons.arrow_downward_rounded,
        label: l.swipeDownvote,
        color: context.colors.downvote,
        onTrigger: () => onVote(-1),
      ),
      endToStart: SwipeActionSpec(
        icon: view.saved
            ? Icons.bookmark_remove_rounded
            : Icons.bookmark_add_rounded,
        label: view.saved ? 'Unsave' : l.saveAction,
        onTrigger: onSave,
      ),
      child: Stack(
        children: [
          if (depth > 0)
            Positioned(
              left: 16 + indent - 9,
              top: 0,
              bottom: 0,
              child: Container(width: 1.4, color: context.colors.border),
            ),
          Container(
            decoration: highlighted
                ? BoxDecoration(
                    color: context.colors.accent.withValues(alpha: 0.08),
                    border: Border(
                      left: BorderSide(
                        color: context.colors.accent,
                        width: 3,
                      ),
                    ),
                  )
                : null,
            padding: EdgeInsets.fromLTRB(16 + indent, 10, 12, 4),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: onUser,
                        child: UserAvatar(
                          name: view.creator.name,
                          imageUrl: view.creator.avatar,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: onUser,
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  view.creator.displayNameOrName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.colors.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (view.creatorIsModerator ||
                                  view.creatorIsAdmin) ...[
                                SizedBox(width: 5),
                                _Badge(
                                  label: 'MOD',
                                  color: Color(0xFF57A773),
                                ),
                              ],
                              if (isPostAuthor) ...[
                                SizedBox(width: 5),
                                _Badge(
                                  label: 'OP',
                                  color: context.colors.accent,
                                ),
                              ],
                              SizedBox(width: 5),
                              Text(
                                '· ${RelativeTime.short(comment.published)}',
                                style: TextStyle(
                                  color: context.colors.textFaint,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: l.commentOptions,
                        padding: EdgeInsets.zero,
                        iconSize: 20,
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          color: context.colors.textMuted,
                        ),
                        onSelected: (value) {
                          switch (value) {
                            case 'toggle':
                              onToggle();
                            case 'copy':
                              if (comment.content.trim().isNotEmpty) {
                                Clipboard.setData(
                                  ClipboardData(text: comment.content),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(l.commentCopied)),
                                );
                              }
                            case 'edit':
                              onEdit?.call();
                            case 'delete':
                              onDelete?.call();
                            case 'report':
                              onReport?.call();
                            case 'thread':
                              onViewThread?.call();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(
                              collapsed ? l.expandComment : l.collapseComment,
                            ),
                          ),
                          if (comment.content.trim().isNotEmpty)
                            PopupMenuItem(
                              value: 'copy',
                              child: Text(l.copyCommentBody),
                            ),
                          if (isOwn && onEdit != null)
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(l.editAction),
                            ),
                          if (isOwn && onDelete != null)
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(l.deleteAction),
                            ),
                          if (!isOwn && onReport != null)
                            PopupMenuItem(
                              value: 'report',
                              child: Text(l.reportAction),
                            ),
                          if (onViewThread != null)
                            PopupMenuItem(
                              value: 'thread',
                              child: Text(l.viewThread),
                            ),
                        ],
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: Duration(milliseconds: 220),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topCenter,
                    child: collapsed
                        ? Padding(
                            key: ValueKey('collapsed'),
                            padding: const EdgeInsets.only(
                              left: 31,
                              top: 6,
                              bottom: 4,
                            ),
                            child: Text(
                              node.children.isEmpty
                                  ? l.commentHiddenTap
                                  : '${node.children.length} ${node.children.length == 1 ? 'reply' : 'replies'} hidden · tap to expand',
                              style: TextStyle(
                                color: context.colors.textFaint,
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          )
                        : Column(
                            key: const ValueKey('expanded'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 31, top: 1),
                                child: (deletionText ??
                                            (comment.content.trim().isEmpty
                                                ? l.deletedLabel
                                                : null)) !=
                                        null
                                    ? Text(
                                        deletionText ?? l.deletedLabel,
                                        style: TextStyle(
                                          color: context.colors.textFaint,
                                          fontSize: 12,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      )
                                    : MarkdownView(
                                        data: comment.content,
                                        instanceBase: instanceBase,
                                        compact: true,
                                        selectable: true,
                                      ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 26, top: 2),
                                child: Row(
                                  children: [
                                    _VoteIcon(
                                      icon: Icons.arrow_upward_rounded,
                                      color: view.myVote == 1
                                          ? context.colors.accent
                                          : context.colors.textSecondary,
                                      activeColor: view.myVote == 1
                                          ? context.colors.accent
                                          : null,
                                      onTap: () => onVote(1),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5),
                                      child: Text(
                                        RelativeTime.compactCount(
                                            view.counts.score),
                                        style: TextStyle(
                                          color: scoreColor,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    _VoteIcon(
                                      icon: Icons.arrow_downward_rounded,
                                      color: view.myVote == -1
                                          ? context.colors.downvote
                                          : context.colors.textSecondary,
                                      activeColor: view.myVote == -1
                                          ? context.colors.downvote
                                          : null,
                                      onTap: () => onVote(-1),
                                    ),
                                    SizedBox(width: 8),
                                    _CommentAction(
                                      icon: Icons.reply_rounded,
                                      label: l.replyAction,
                                      onTap: onReply,
                                    ),
                                    _CommentAction(
                                      icon: view.saved
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                      label: view.saved
                                          ? l.savedAction
                                          : l.saveAction,
                                      active: view.saved,
                                      onTap: onSave,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoteIcon extends StatelessWidget {
  const _VoteIcon({
    required this.icon,
    required this.color,
    required this.onTap,
    this.activeColor,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  /// Non-null when active: tints the circular backdrop behind the arrow.
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: activeColor?.withValues(alpha: 0.14) ?? Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 20, color: color),
      ),
    );
  }
}

class _CommentAction extends StatelessWidget {
  const _CommentAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color:
                  active ? context.colors.accent : context.colors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active
                    ? context.colors.accent
                    : context.colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
    );
  }
}

class _CrossPostsBar extends StatelessWidget {
  const _CrossPostsBar({
    required this.crossPosts,
    required this.onOpen,
  });

  final List<PostView> crossPosts;
  final ValueChanged<PostView> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.call_split_rounded,
                size: 14,
                color: context.colors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                l.alsoPostedIn,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final cp in crossPosts)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: context.colors.surfaceRaised,
                  side: BorderSide(color: context.colors.border),
                  label: Text(
                    'c/${cp.community.name} (${cp.counts.comments})',
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => onOpen(cp),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Slim bar shown while a thread window is active: the deeper replies
/// replace the ancestors above them; tapping returns to the parent window.
class _WindowHeaderBar extends StatelessWidget {
  const _WindowHeaderBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Material(
      color: context.colors.surfaceRaised,
      child: InkWell(
        onTap: onBack,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Icon(
                Icons.arrow_upward_rounded,
                size: 17,
                color: context.colors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.showingDeeperReplies,
                  style: TextStyle(
                    color: context.colors.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Show N more replies" placeholder shown under a boundary comment whose
/// subtree is hidden by progressive disclosure.
class _CommentExpanderTile extends StatelessWidget {
  const _CommentExpanderTile({
    required this.count,
    required this.depth,
    required this.onTap,
  });

  final int count;
  final int depth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final indent = math.min(depth, 6) * 14.0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 + indent, 2, 16, 8),
        child: Row(
          children: [
            Icon(
              Icons.unfold_more_rounded,
              size: 16,
              color: context.colors.accent,
            ),
            const SizedBox(width: 6),
            Text(
              l.showMoreReplies(count),
              style: TextStyle(
                color: context.colors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
