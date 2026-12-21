import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/comment.dart';
import '../../data/models/community.dart';
import '../../data/models/enums.dart';
import '../../data/models/person.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/deletion_label.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/post_card.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

/// Searches posts and comments scoped to a single community.
class CommunitySearchScreen extends StatefulWidget {
  const CommunitySearchScreen({super.key, required this.community});

  final CommunityView community;

  @override
  State<CommunitySearchScreen> createState() => _CommunitySearchScreenState();
}

class _CommunitySearchScreenState extends State<CommunitySearchScreen> {
  static const int _pageSize = 20;

  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scroll = ScrollController();

  Timer? _debounce;
  SearchType _type = SearchType.posts;
  String _query = '';
  int _page = 1;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  Object? _error;
  Object? _loadMoreError;
  List<PostView> _posts = <PostView>[];
  List<CommentView> _comments = <CommentView>[];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) _loadMore();
  }

  void _onQueryChanged(String value) {
    _query = value;
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _posts = <PostView>[];
        _comments = <CommentView>[];
        _error = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 380), _runSearch);
  }

  bool _isCurrent(String text) => _query.trim() == text;

  Future<void> _runSearch() async {
    final text = _query.trim();
    if (text.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _loadMoreError = null;
      _posts = <PostView>[];
      _comments = <CommentView>[];
      _page = 1;
      _hasMore = true;
    });
    try {
      final results = await context.read<LemmyRepository>().search(
            query: text,
            type: _type,
            page: 1,
            limit: _pageSize,
            communityId: widget.community.community.id,
          );
      if (!_isCurrent(text) || !mounted) return;
      setState(() {
        _posts = results.posts;
        _comments = results.comments;
        _page = 2;
        _hasMore = results.posts.length + results.comments.length >= _pageSize;
        _loading = false;
      });
    } on Object catch (error) {
      if (!_isCurrent(text) || !mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _query.trim().isEmpty) return;
    final text = _query.trim();
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final results = await context.read<LemmyRepository>().search(
            query: text,
            type: _type,
            page: _page,
            limit: _pageSize,
            communityId: widget.community.community.id,
          );
      if (!_isCurrent(text) || !mounted) return;
      setState(() {
        final postIds = _posts.map((p) => p.post.id).toSet();
        for (final p in results.posts) {
          if (postIds.add(p.post.id)) _posts.add(p);
        }
        final commentIds = _comments.map((c) => c.comment.id).toSet();
        for (final c in results.comments) {
          if (commentIds.add(c.comment.id)) _comments.add(c);
        }
        _page += 1;
        _hasMore = results.posts.length + results.comments.length >= _pageSize;
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!_isCurrent(text) || !mounted) return;
      setState(() {
        _loadingMore = false;
        if (isEndOfListError(error)) {
          _hasMore = false;
          _loadMoreError = null;
        } else {
          _loadMoreError = error;
        }
      });
    }
  }

  void _removePost(int postId) {
    setState(() => _posts.removeWhere((p) => p.post.id == postId));
  }

  void _replacePost(PostView updated) {
    final index = _posts.indexWhere((p) => p.post.id == updated.post.id);
    if (index == -1) return;
    setState(() => _posts[index] = updated);
  }

  Future<void> _vote(PostView post, int direction) async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'vote on posts',
    );
    if (!allowed || !mounted) return;
    hapticTap(context);
    final newVote = post.myVote == direction ? 0 : direction;
    final delta = newVote - post.myVote;
    _replacePost(
      post.copyWith(
        myVote: newVote,
        counts: post.counts.copyWith(score: post.counts.score + delta),
      ),
    );
    try {
      final updated =
          await context.read<LemmyRepository>().votePost(post.post.id, newVote);
      _replacePost(updated);
    } on Object catch (error) {
      _replacePost(post);
      if (mounted) _showError(error);
    }
  }

  Future<void> _save(PostView post) async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'save posts',
    );
    if (!allowed || !mounted) return;
    hapticTap(context);
    final target = !post.saved;
    _replacePost(post.copyWith(saved: target));
    try {
      final updated =
          await context.read<LemmyRepository>().savePost(post.post.id, target);
      _replacePost(updated);
    } on Object catch (error) {
      _replacePost(post);
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content:
              Text(friendlyLocalized(AppLocalizations.of(context), error))),
    );
  }

  void _openPost(PostView post) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: post.post.id,
          initialPost: post,
          onPostChanged: _replacePost,
          onPostDeleted: _removePost,
        ),
      ),
    );
  }

  void _openUser(Person person) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: person),
      ),
    );
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final policy = ContentPolicy.of(context);
    final posts = policy.visiblePosts(_posts);
    final comments = _comments
        .where(
          (c) => policy.allows(c.post.isNsfw || c.community.isNsfw),
        )
        .toList(growable: false);
    final hasResults = posts.isNotEmpty || comments.isNotEmpty;

    return Scaffold(
      appBar: DetailAppBar(
        title: 'c/${widget.community.community.name}',
        session: session,
        onProfile: _openProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: TextField(
                    controller: _search,
                    focusNode: _searchFocus,
                    textInputAction: TextInputAction.search,
                    onChanged: _onQueryChanged,
                    onSubmitted: (_) => _runSearch(),
                    decoration: InputDecoration(
                      hintText: l
                          .searchCommunityHint(widget.community.community.name),
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: l.clearSearch,
                              icon: Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _search.clear();
                                _onQueryChanged('');
                              },
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Row(
                    children: [
                      for (final type in [
                        SearchType.posts,
                        SearchType.comments,
                        SearchType.all,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            label: Text(switch (type) {
                              SearchType.posts => l.searchPosts,
                              SearchType.comments => l.commentsHeader,
                              _ => l.searchAll,
                            }),
                            selected: _type == type,
                            onSelected: (_) {
                              if (_type == type) return;
                              setState(() => _type = type);
                              if (_query.trim().isNotEmpty) _runSearch();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _buildResults(
                      session, policy, posts, comments, hasResults),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResults(
    SessionController session,
    ContentPolicy policy,
    List<PostView> posts,
    List<CommentView> comments,
    bool hasResults,
  ) {
    final l = AppLocalizations.of(context);
    if (_loading) {
      return LoadingView(message: l.searchingLabel);
    }
    if (_query.trim().isEmpty) {
      return EmptyView(
        icon: Icons.search_rounded,
        title: l.searchThisCommunity,
        message: l.resultsCommunityOnly,
      );
    }
    if (_error != null && !hasResults) {
      return ErrorView(
        message: friendlyLocalized(AppLocalizations.of(context), _error!),
        onRetry: _runSearch,
      );
    }
    if (!hasResults) {
      return EmptyView(
        icon: Icons.search_off_rounded,
        title: l.noMatches,
        message: l.tryDifferentPhrase,
      );
    }
    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _runSearch,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: posts.length + comments.length + 1,
        itemBuilder: (context, index) {
          if (index == posts.length + comments.length) {
            if (_loadingMore) return const ListFooterLoading();
            if (_loadMoreError != null) {
              return LoadMoreError(
                message: friendlyLocalized(
                    AppLocalizations.of(context), _loadMoreError!),
                onRetry: _loadMore,
              );
            }
            return const SizedBox(height: 24);
          }
          if (index < posts.length) {
            final post = posts[index];
            return PostCard(
              key: ValueKey('cs-post-${post.post.id}'),
              post: post,
              session: session,
              sensitiveBlur: policy.shouldBlurPost(post),
              onPostChanged: _replacePost,
              onPostDeleted: _removePost,
              onOpen: () => _openPost(post),
              onComments: () => _openPost(post),
              onCommunityTap: () {},
              onUserTap: () => _openUser(post.creator),
              onVote: (direction) => _vote(post, direction),
              onSave: () => _save(post),
            );
          }
          final comment = comments[index - posts.length];
          return _CommentResultTile(
            view: comment,
            instanceBase: session.instanceUrl ?? '',
            onTap: () => _openPost(
              PostView(
                post: comment.post,
                creator: comment.creator,
                community: comment.community,
                counts: PostCounts(
                  comments: 0,
                  score: 0,
                  published: comment.post.published,
                ),
                subscription: comment.subscription,
              ),
            ),
            onUser: () => _openUser(comment.creator),
          );
        },
      ),
    );
  }
}

Widget _commentBody(
  BuildContext context,
  CommentView view,
  String instanceBase,
) {
  final l = AppLocalizations.of(context);
  final notice = deletionNotice(
    l,
    removed: view.comment.isRemoved,
    deleted: view.comment.isDeleted,
  );
  if (notice != null) {
    return Text(
      notice,
      style: TextStyle(
        color: context.colors.textFaint,
        fontSize: 12,
        fontStyle: FontStyle.italic,
      ),
    );
  }
  if (view.comment.content.trim().isEmpty) {
    return Text(
      l.deletedLabel,
      style: TextStyle(
        color: context.colors.textFaint,
        fontSize: 12,
        fontStyle: FontStyle.italic,
      ),
    );
  }
  return MarkdownView(
    data: view.comment.content,
    instanceBase: instanceBase,
    compact: true,
    selectable: true,
  );
}

class _CommentResultTile extends StatelessWidget {
  const _CommentResultTile({
    required this.view,
    required this.instanceBase,
    required this.onTap,
    required this.onUser,
  });

  final CommentView view;
  final String instanceBase;
  final VoidCallback onTap;
  final VoidCallback onUser;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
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
                    size: 28,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'u/${view.creator.name} · ${RelativeTime.short(view.comment.published)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  l.inCommunity(view.community.name),
                  style: TextStyle(
                    color: context.colors.textFaint,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 37, top: 6),
              child: _commentBody(context, view, instanceBase),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Divider(height: 1),
            ),
          ],
        ),
      ),
    );
  }
}
