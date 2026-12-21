import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/enum_labels.dart';
import 'package:provider/provider.dart';

import '../../core/utils/haptics.dart';
import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/comment.dart';
import '../../data/models/enums.dart';
import '../../data/models/filter_rule.dart';
import '../communities/communities_controller.dart';
import '../../data/models/person.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/expandable_markdown.dart';
import '../../widgets/deletion_label.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/post_media.dart';
import '../../widgets/post_card.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../chat/conversation_screen.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import 'edit_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key, required this.person});

  final Person person;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  PersonView? _personView;
  List<PostView> _posts = <PostView>[];
  List<CommentView> _comments = <CommentView>[];
  bool _loading = true;
  Object? _error;
  int _tab = 0;
  final ScrollController _scroll = ScrollController();
  bool _loadingMore = false;
  bool _hasMorePosts = true;
  bool _hasMoreComments = true;
  int _postsPage = 1;
  int _commentsPage = 1;
  PostSortType _postSort = PostSortType.hot;
  CommentSortType _commentSort = CommentSortType.hot;
  Object? _loadMoreError;

  @override
  @override
  void initState() {
    super.initState();
    _postSort = context.read<SettingsController>().defaultPostSort;
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 700) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _loadMoreError != null) return;
    final forPosts = _tab == 0;
    final hasMore = forPosts ? _hasMorePosts : _hasMoreComments;
    if (!hasMore) return;
    final nextPage = (forPosts ? _postsPage : _commentsPage) + 1;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final response = await context.read<LemmyRepository>().getUser(
            id: widget.person.id,
            page: nextPage,
            sort: _postSort,
          );
      if (!mounted) return;
      setState(() {
        final postIds = _posts.map((p) => p.post.id).toSet();
        for (final p in response.posts) {
          if (postIds.add(p.post.id)) _posts.add(p);
        }
        final commentIds = _comments.map((c) => c.comment.id).toSet();
        for (final c in response.comments) {
          if (commentIds.add(c.comment.id)) _comments.add(c);
        }
        if (forPosts) {
          _hasMorePosts = response.posts.length >= 20;
          _postsPage = nextPage;
        } else {
          _hasMoreComments = response.comments.length >= 20;
          _commentsPage = nextPage;
        }
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        if (isEndOfListError(error)) {
          _hasMorePosts = false;
          _hasMoreComments = false;
          _loadMoreError = null;
        } else {
          _loadMoreError = error;
        }
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await context.read<LemmyRepository>().getUser(
            id: widget.person.id,
            sort: _postSort,
          );
      if (!mounted) return;
      setState(() {
        _personView = response.personView;
        _posts = response.posts;
        _comments = response.comments;
        _hasMorePosts = response.posts.length >= 20;
        _hasMoreComments = response.comments.length >= 20;
        _postsPage = 1;
        _commentsPage = 1;
        _loadMoreError = null;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  Future<void> _message() async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'send private messages',
    );
    if (!allowed || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ConversationScreen(person: _personView?.person ?? widget.person),
      ),
    );
  }

  void _openPost(int postId, [PostView? initial]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: postId,
          initialPost: initial,
          onPostChanged: (updated) {
            final index =
                _posts.indexWhere((post) => post.post.id == updated.post.id);
            if (index == -1) return;
            setState(() => _posts[index] = updated);
          },
          onPostDeleted: _removeLocalPost,
        ),
      ),
    );
  }

  Future<void> _votePost(PostView post, int direction) async {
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
    final optimistic = post.copyWith(
      myVote: newVote,
      counts: post.counts.copyWith(score: post.counts.score + delta),
    );
    _replacePost(optimistic);
    try {
      final updated =
          await context.read<LemmyRepository>().votePost(post.post.id, newVote);
      _replacePost(updated);
    } on Object catch (error) {
      _replacePost(post);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  Future<void> _savePost(PostView post) async {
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  void _replacePost(PostView post) {
    final index = _posts.indexWhere((item) => item.post.id == post.post.id);
    if (index == -1) return;
    setState(() => _posts[index] = post);
  }

  Future<void> _toggleBlockUser(Person person) async {
    final l = AppLocalizations.of(context);
    final communities = context.read<CommunitiesController>();
    if (communities.isPersonBlocked(person.id)) {
      try {
        final ok = await communities.removeFilterRule('person-${person.id}');
        if (!mounted || !ok) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.filterRemoved)),
        );
        Navigator.of(context).maybePop();
      } on Object catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error)),
          ),
        );
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.blockUserQuestion(person.name)),
        content: Text(
          l.blockUserBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.blockUser),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final ok = await communities.addFilterRule(
        FilterRule(
          id: 'person-${person.id}',
          type: FilterRuleType.person,
          personId: person.id,
          personName: person.name,
          personAvatar: person.avatar,
        ),
      );
      if (!ok) throw const ApiException('Could not block this user.');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.blockedUser(person.name))),
      );
      Navigator.of(context).maybePop();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final person = _personView?.person ?? widget.person;
    final isSelf = session.myUser?.person.id == person.id;

    return Scaffold(
      appBar: DetailAppBar(
        title: 'u/${person.name}',
        session: session,
        onProfile: _openProfile,
        actions: [
          if (!isSelf)
            IconButton(
              tooltip: l.userSendMessage,
              onPressed: _message,
              icon: const Icon(Icons.mail_outline_rounded, size: 21),
            ),
          if (!isSelf)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded, size: 21),
              onSelected: (value) {
                if (value == 'block') _toggleBlockUser(person);
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    context
                            .read<CommunitiesController>()
                            .isPersonBlocked(person.id)
                        ? l.removeFromBlacklist
                        : l.blockUser,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? LoadingView(message: l.loadingProfile)
          : _error != null
              ? ErrorView(
                  message:
                      friendlyLocalized(AppLocalizations.of(context), _error!),
                  onRetry: _load,
                )
              : _buildContent(person, session),
    );
  }

  Widget _buildContent(Person person, SessionController session) {
    final isSelf = session.myUser?.person.id == person.id;
    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _UserHeader(
                  person: person,
                  counts: _personView?.counts,
                  isAdmin: _personView?.isAdmin ?? false,
                  host: session.instanceHost,
                  onMessage: isSelf ? null : _message,
                  onEditProfile: isSelf
                      ? () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          )
                      : null,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TabSwitcher(
                          selected: _tab,
                          postCount: _personView?.counts.postCount ??
                              ContentPolicy.of(context)
                                  .visiblePosts(_posts)
                                  .length,
                          commentCount: _personView?.counts.commentCount ??
                              _comments.length,
                          onChanged: (value) => setState(() => _tab = value),
                        ),
                      ),
                      _profileSortButton(context),
                    ],
                  ),
                ),
              ),
              if (_tab == 0)
                ..._buildPosts(session)
              else
                ..._buildComments(session),
              if (_loadingMore)
                const SliverToBoxAdapter(child: ListFooterLoading()),
              if (_loadMoreError != null)
                SliverToBoxAdapter(
                  child: LoadMoreError(
                    message: friendlyLocalized(
                        AppLocalizations.of(context), _loadMoreError!),
                    onRetry: () {
                      setState(() => _loadMoreError = null);
                      _loadMore();
                    },
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }

  void _replaceLocalPost(PostView updated) {
    final index = _posts.indexWhere((p) => p.post.id == updated.post.id);
    if (index == -1) return;
    setState(() => _posts[index] = updated);
  }

  void _removeLocalPost(int postId) {
    final index = _posts.indexWhere((p) => p.post.id == postId);
    if (index == -1) return;
    setState(() => _posts.removeAt(index));
  }

  Widget _profileSortButton(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_tab == 0) {
      return PopupMenuButton<PostSortType>(
        tooltip: l.sortPosts,
        initialValue: _postSort,
        color: context.colors.surfaceRaised,
        constraints: const BoxConstraints(minWidth: 180),
        onSelected: (value) {
          if (value == _postSort) return;
          setState(() => _postSort = value);
          _load();
        },
        itemBuilder: (context) => [
          for (final value in PostSortType.values)
            PopupMenuItem<PostSortType>(
              value: value,
              child: Text(postSortLabel(l, value)),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            Icons.sort_rounded,
            size: 20,
            color: context.colors.textMuted,
          ),
        ),
      );
    }
    return PopupMenuButton<CommentSortType>(
      tooltip: l.sortComments,
      initialValue: _commentSort,
      color: context.colors.surfaceRaised,
      constraints: const BoxConstraints(minWidth: 180),
      onSelected: (value) => setState(() => _commentSort = value),
      itemBuilder: (context) => [
        for (final value in CommentSortType.values)
          PopupMenuItem<CommentSortType>(
            value: value,
            child: Text(commentSortLabel(l, value)),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(
          Icons.sort_rounded,
          size: 20,
          color: context.colors.textMuted,
        ),
      ),
    );
  }

  List<CommentView> _sortedComments(List<CommentView> items) {
    final sorted = List<CommentView>.of(items);
    int byTime(CommentView a, CommentView b) =>
        (b.comment.published ?? DateTime(0))
            .compareTo(a.comment.published ?? DateTime(0));
    switch (_commentSort) {
      case CommentSortType.newest:
        sorted.sort(byTime);
      case CommentSortType.old:
        sorted.sort((a, b) => -byTime(a, b));
      case CommentSortType.top:
        sorted.sort((a, b) => b.counts.score.compareTo(a.counts.score));
      case CommentSortType.controversial:
        sorted.sort((a, b) => a.counts.score.compareTo(b.counts.score));
      case CommentSortType.hot:
        sorted.sort((a, b) {
          final byScore = b.counts.score.compareTo(a.counts.score);
          return byScore != 0 ? byScore : byTime(a, b);
        });
    }
    return sorted;
  }

  List<Widget> _buildPosts(SessionController session) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final posts = policy.visiblePosts(_posts);
    if (posts.length < 6 &&
        _hasMorePosts &&
        !_loadingMore &&
        !_loading &&
        _loadMoreError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMore();
      });
    }
    if (posts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyView(
            icon: Icons.article_outlined,
            title: l.userNoPosts,
            message: l.userNoPostsBody,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: posts.length,
        itemBuilder: (context, index) {
          final post = posts[index];
          return PostCard(
            key: ValueKey(post.post.id),
            post: post,
            session: session,
            sensitiveBlur: policy.shouldBlurPost(post),
            onPostChanged: _replaceLocalPost,
            onPostDeleted: _removeLocalPost,
            onOpen: () => _openPost(post.post.id, post),
            onComments: () => _openPost(post.post.id, post),
            onCommunityTap: () {},
            onVote: (direction) => _votePost(post, direction),
            onSave: () => _savePost(post),
          );
        },
      ),
    ];
  }

  List<Widget> _buildComments(SessionController session) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final comments = _sortedComments(
      _comments
          .where((view) => policy.allows(
                view.post.isNsfw || view.community.isNsfw,
              ))
          .toList(growable: false),
    );
    if (comments.length < 6 &&
        _hasMoreComments &&
        !_loadingMore &&
        !_loading &&
        _loadMoreError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMore();
      });
    }
    if (comments.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyView(
            icon: Icons.mode_comment_outlined,
            title: l.userNoComments,
            message: l.userNoCommentsBody,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: comments.length,
        itemBuilder: (context, index) {
          final view = comments[index];
          return _UserCommentTile(
            view: view,
            instanceBase: session.instanceUrl ?? '',
            onTap: () => _openPost(view.post.id),
          );
        },
      ),
    ];
  }
}

class _UserHeader extends StatelessWidget {
  const _UserHeader({
    required this.person,
    required this.counts,
    required this.isAdmin,
    required this.host,
    this.onMessage,
    this.onEditProfile,
  });

  final Person person;
  final PersonCounts? counts;
  final bool isAdmin;
  final String host;
  final VoidCallback? onMessage;
  final VoidCallback? onEditProfile;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final bio = person.bio?.trim() ?? '';
    final instance = person.instanceLabel.isEmpty ? host : person.instanceLabel;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: person.avatar != null,
                label: person.avatar == null ? null : l.viewProfilePhoto,
                child: GestureDetector(
                  onTap: person.avatar == null
                      ? null
                      : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => ImagePreviewScreen(
                                imageUrl: person.avatar!,
                                altText: person.displayNameOrName,
                              ),
                            ),
                          ),
                  child: UserAvatar(
                    name: person.name,
                    imageUrl: person.avatar,
                    size: 64,
                    showBorder: true,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            person.displayNameOrName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (person.isBot) ...[
                          const SizedBox(width: 6),
                          _PersonBadge(label: l.botBadge),
                        ],
                        if (isAdmin) ...[
                          const SizedBox(width: 6),
                          _PersonBadge(label: l.adminBadge, accent: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'u/${person.name}@$instance',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    if (person.published != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        l.joinedAgo(
                            RelativeTime.longLocalized(l, person.published)),
                        style: TextStyle(
                          color: context.colors.textFaint,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            SizedBox(height: 14),
            ExpandablePlainText(
              text: bio,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
          SizedBox(height: 14),
          Row(
            children: [
              _UserStat(
                value: RelativeTime.compactCount(counts?.postCount ?? 0),
                label: l.postsCountLabel,
              ),
              SizedBox(width: 24),
              _UserStat(
                value: RelativeTime.compactCount(counts?.commentCount ?? 0),
                label: l.commentCountLabel,
              ),
              Spacer(),
              if (onMessage != null)
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: onMessage,
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                    ),
                    icon: Icon(Icons.mail_outline_rounded, size: 16),
                    label: Text(l.userMessageAction),
                  ),
                ),
              if (onEditProfile != null) ...[
                if (onMessage != null) SizedBox(width: 10),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: onEditProfile,
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                    ),
                    icon: Icon(Icons.edit_outlined, size: 16),
                    label: Text(l.editProfile),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _PersonBadge extends StatelessWidget {
  const _PersonBadge({required this.label, this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ? context.colors.accent : context.colors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _UserStat extends StatelessWidget {
  const _UserStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          value,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: context.colors.textMuted, fontSize: 10.5),
        ),
      ],
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.selected,
    required this.postCount,
    required this.commentCount,
    required this.onChanged,
  });

  final int selected;
  final int postCount;
  final int commentCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        children: [
          _TabButton(
            label: l.postsWithCount('$postCount'),
            selected: selected == 0,
            onTap: () => onChanged(0),
          ),
          _TabButton(
            label: l.commentsWithCount('$commentCount'),
            selected: selected == 1,
            onTap: () => onChanged(1),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? context.colors.surfaceRaised : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected
                    ? context.colors.textPrimary
                    : context.colors.textMuted,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserCommentTile extends StatelessWidget {
  const _UserCommentTile({
    required this.view,
    required this.instanceBase,
    required this.onTap,
  });

  final CommentView view;
  final String instanceBase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CommunityAvatar(
                      name: view.community.name,
                      imageUrl: view.community.icon,
                      size: 20,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'c/${view.community.name} · ${RelativeTime.short(view.comment.published)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_upward_rounded,
                      size: 13,
                      color: view.myVote == 1
                          ? context.colors.accent
                          : context.colors.textFaint,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      RelativeTime.compactCount(view.counts.score),
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Builder(
                  builder: (context) {
                    final l = AppLocalizations.of(context);
                    final notice = deletionNotice(
                      l,
                      removed: view.comment.isRemoved,
                      deleted: view.comment.isDeleted,
                    );
                    if (notice != null || view.comment.content.trim().isEmpty) {
                      return Text(
                        notice ?? l.deletedLabel,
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
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  l.onPost(view.post.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
