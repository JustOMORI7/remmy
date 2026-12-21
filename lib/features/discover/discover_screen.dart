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
import '../../data/models/community.dart';
import '../../data/models/comment.dart';
import '../../data/models/enums.dart';
import '../../data/models/person.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/nsfw_badge.dart';
import '../../widgets/swipe_actions.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/post_card.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../communities/communities_controller.dart';
import '../community/community_screen.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';
import 'discover_controller.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    super.key,
    this.showBackButton = false,
    this.autofocusSearch = false,
    this.initialQuery,
  });

  final bool showBackButton;
  final bool autofocusSearch;
  final String? initialQuery;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with AutomaticKeepAliveClientMixin<DiscoverScreen> {
  late final DiscoverController _controller;
  late final TextEditingController _search;
  late final FocusNode _searchFocus;
  final ScrollController _scroll = ScrollController();
  final Set<int> _busyCommunities = <int>{};

  @override
  bool get wantKeepAlive => !widget.showBackButton;

  @override
  void initState() {
    super.initState();
    _controller = DiscoverController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
    );
    _search = TextEditingController(text: widget.initialQuery ?? '');
    _searchFocus = FocusNode();
    _scroll.addListener(_onScroll);
    _controller.loadBrowse();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _controller.onQueryChanged(widget.initialQuery!);
    }
    if (widget.autofocusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _search.dispose();
    _searchFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      _controller.loadMore();
    }
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _openCommunity(CommunityView community) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommunityScreen(
          communityId: community.community.id,
          communityName: community.community.name,
        ),
      ),
    );
  }

  void _openPost(PostView post) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: post.post.id,
          initialPost: post,
          onPostChanged: _controller.replacePost,
          onPostDeleted: _controller.removePost,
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

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content:
              Text(friendlyLocalized(AppLocalizations.of(context), error))),
    );
  }

  Future<void> _toggleCommunity(CommunityView community) async {
    if (_busyCommunities.contains(community.community.id)) return;
    final session = context.read<SessionController>();
    hapticTap(context);
    if (!session.isAuthenticated) {
      final updated = await context
          .read<CommunitiesController>()
          .toggleLocalSubscription(community);
      _controller.replaceCommunity(updated);
      return;
    }
    setState(() => _busyCommunities.add(community.community.id));
    try {
      final updated = await _controller.toggleFollow(community);
      if (mounted) {
        context.read<CommunitiesController>().noteSubscriptionChanged(updated);
      }
    } on Object catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _busyCommunities.remove(community.community.id));
      }
    }
  }

  Future<void> _toggleFavoriteCommunity(CommunityView community) async {
    await context
        .read<CommunitiesController>()
        .toggleFavorite(CommunitySummary.fromView(community));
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
    final optimistic = post.copyWith(
      myVote: newVote,
      counts: post.counts.copyWith(score: post.counts.score + delta),
    );
    _controller.replacePost(optimistic);
    try {
      final updated =
          await context.read<LemmyRepository>().votePost(post.post.id, newVote);
      _controller.replacePost(updated);
    } on Object catch (error) {
      _controller.replacePost(post);
      _showError(error);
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
    _controller.replacePost(post.copyWith(saved: target));
    try {
      final updated =
          await context.read<LemmyRepository>().savePost(post.post.id, target);
      _controller.replacePost(updated);
    } on Object catch (error) {
      _controller.replacePost(post);
      _showError(error);
    }
  }

  void _clearSearch() {
    _search.clear();
    _controller.onQueryChanged('');
    _searchFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    super.build(context);
    final session = context.watch<SessionController>();

    return Scaffold(
      appBar: widget.showBackButton
          ? DetailAppBar(
              title: l.search,
              session: session,
              onProfile: _openProfile,
            )
          : RemmyAppBar(
              title: Text(
                l.discover,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: ProfileButton(
                    session: session,
                    onTap: _openProfile,
                  ),
                ),
              ],
            ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: TextField(
                    controller: _search,
                    focusNode: _searchFocus,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    onChanged: _controller.onQueryChanged,
                    onSubmitted: _controller.submitQuery,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      hintText: l.communitySearchPostsHint,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: context.colors.textMuted,
                      ),
                      suffixIcon: _controller.query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: l.clearSearch,
                              onPressed: _clearSearch,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: context.colors.textMuted,
                              ),
                            ),
                    ),
                  ),
                ),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return _controller.searching
                          ? _buildSearch(session)
                          : _buildBrowse(session);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrowse(SessionController session) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final items = policy.visibleCommunities(_controller.browseCommunities);
    if (_controller.loadingBrowse && items.isEmpty) {
      return LoadingView(message: l.loadingCommunities);
    }
    if (_controller.browseError != null && items.isEmpty) {
      return ErrorView(
        message: friendlyLocalized(
            AppLocalizations.of(context), _controller.browseError!),
        onRetry: _controller.loadBrowse,
      );
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        color: context.colors.accent,
        backgroundColor: context.colors.surface,
        onRefresh: _controller.refresh,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 280,
              child: EmptyView(
                icon: Icons.travel_explore_rounded,
                title: l.noCommunitiesFound,
                message: l.noVisibleCommunities,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _controller.refresh,
      child: ListView.builder(
        controller: _scroll,
        physics: AlwaysScrollableScrollPhysics(),
        itemCount: items.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SectionLabel(
              title: l.popularCommunities,
              subtitle: l.popularCommunitiesSubtitle,
            );
          }
          if (index == items.length + 1) {
            return _searchFooter();
          }
          final community = items[index - 1];
          return _CommunityTile(
            community: community,
            busy: _busyCommunities.contains(community.community.id),
            onTap: () => _openCommunity(community),
            onToggle: () => _toggleCommunity(community),
            onFavorite: () => _toggleFavoriteCommunity(community),
            favorite: context
                .watch<CommunitiesController>()
                .isFavorite(community.community.id),
          );
        },
      ),
    );
  }

  Widget _buildSearch(SessionController session) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final posts = policy.visiblePosts(_controller.posts);
    final comments = _controller.comments
        .where((view) => policy.allows(
              view.post.isNsfw || view.community.isNsfw,
            ))
        .toList(growable: false);
    final communities = policy.visibleCommunities(_controller.communities);
    final hasResults = posts.isNotEmpty ||
        comments.isNotEmpty ||
        communities.isNotEmpty ||
        _controller.users.isNotEmpty;
    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _controller.refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final type in SearchType.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: _TypeChip(
                          label: _searchTypeLabel(type),
                          selected: _controller.searchType == type,
                          onTap: () => _controller.setSearchType(type),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_controller.loadingSearch)
            SliverToBoxAdapter(
              child: LoadingView(message: l.searchingLabel),
            )
          else if (_controller.searchError != null && !hasResults)
            SliverToBoxAdapter(
              child: ErrorView(
                message: friendlyLocalized(
                    AppLocalizations.of(context), _controller.searchError!),
                onRetry: _controller.retry,
              ),
            )
          else if (!hasResults)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 30),
                child: EmptyView(
                  icon: Icons.search_off_rounded,
                  title: l.noMatches,
                  message: l.tryDifferentSearch,
                ),
              ),
            )
          else ...[
            if (posts.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionLabel(title: l.searchPosts),
              ),
              SliverList.builder(
                itemCount: posts.length,
                itemBuilder: (context, index) {
                  final post = posts[index];
                  return PostCard(
                    key: ValueKey('search-post-${post.post.id}'),
                    post: post,
                    session: session,
                    sensitiveBlur: policy.shouldBlurPost(post),
                    onPostChanged: _controller.replacePost,
                    onPostDeleted: _controller.removePost,
                    onOpen: () => _openPost(post),
                    onComments: () => _openPost(post),
                    onCommunityTap: () => _openCommunity(
                      CommunityView(
                        community: post.community,
                        counts: CommunityCounts(),
                        subscription: post.subscription,
                      ),
                    ),
                    onUserTap: () => _openUser(post.creator),
                    onVote: (direction) => _vote(post, direction),
                    onSave: () => _save(post),
                  );
                },
              ),
            ],
            if (comments.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionLabel(title: l.commentsHeader),
              ),
              SliverList.builder(
                itemCount: comments.length,
                itemBuilder: (context, index) {
                  final comment = comments[index];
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
                        myVote: 0,
                        subscription: comment.subscription,
                      ),
                    ),
                  );
                },
              ),
            ],
            if (communities.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionLabel(title: l.searchCommunities),
              ),
              SliverList.builder(
                itemCount: communities.length,
                itemBuilder: (context, index) {
                  final community = communities[index];
                  return _CommunityTile(
                    community: community,
                    busy: _busyCommunities.contains(community.community.id),
                    onTap: () => _openCommunity(community),
                    onToggle: () => _toggleCommunity(community),
                    onFavorite: () => _toggleFavoriteCommunity(community),
                    favorite: context
                        .watch<CommunitiesController>()
                        .isFavorite(community.community.id),
                  );
                },
              ),
            ],
            if (_controller.users.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionLabel(title: l.peopleSection),
              ),
              SliverList.builder(
                itemCount: _controller.users.length,
                itemBuilder: (context, index) {
                  final user = _controller.users[index];
                  return _UserTile(
                    person: user.person,
                    counts: user.counts,
                    onTap: () => _openUser(user.person),
                  );
                },
              ),
            ],
            SliverToBoxAdapter(child: _searchFooter()),
          ],
        ],
      ),
    );
  }

  Widget _searchFooter() {
    final l = AppLocalizations.of(context);
    if (_controller.loadingMore) return ListFooterLoading();
    if (_controller.loadMoreError != null) {
      return LoadMoreError(
        message: friendlyLocalized(
            AppLocalizations.of(context), _controller.loadMoreError!),
        onRetry: _controller.loadMore,
      );
    }
    if (!_controller.hasMore) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            l.endOfResults,
            style: TextStyle(color: context.colors.textFaint, fontSize: 10.5),
          ),
        ),
      );
    }
    return const SizedBox(height: 20);
  }

  String _searchTypeLabel(SearchType type) {
    final l = AppLocalizations.of(context);
    return searchTypeLabel(l, type);
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: TextStyle(
                color: context.colors.textFaint,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? context.colors.accent : context.colors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? context.colors.accent : context.colors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? context.colors.onAccent
                  : context.colors.textSecondary,
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  const _CommunityTile({
    required this.community,
    required this.busy,
    required this.onTap,
    required this.onToggle,
    this.onFavorite,
    this.favorite = false,
  });

  final CommunityView community;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback? onFavorite;
  final bool favorite;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final subscribed = community.isSubscribed;
    final pending = community.subscription == SubscriptionState.pending;
    final swipeEnabled = maybeSettings(context)?.swipeEnabled ?? true;
    final swipeSettings = maybeSettings(context);
    return SwipeActions(
      enabled: swipeEnabled && !busy && !pending,
      lightFactor: swipeSettings?.swipeLightFactor ?? 0.25,
      heavyFactor: swipeSettings?.swipeHeavyFactor ?? 0.5,
      startToEndHeavy: onFavorite == null
          ? null
          : SwipeActionSpec(
              icon: favorite ? Icons.star_rounded : Icons.star_border_rounded,
              label: favorite ? l.unfavoriteAction : l.favoriteAction,
              onTrigger: onFavorite!,
            ),
      startToEnd: pending
          ? null
          : SwipeActionSpec(
              icon: subscribed
                  ? Icons.person_remove_rounded
                  : Icons.person_add_rounded,
              label: subscribed ? l.leaveAction : l.joinAction,
              onTrigger: onToggle,
            ),
      endToStart: onFavorite == null
          ? null
          : SwipeActionSpec(
              icon: favorite ? Icons.star_rounded : Icons.star_border_rounded,
              label: favorite ? l.unfavoriteAction : l.favoriteAction,
              onTrigger: onFavorite!,
            ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
              child: Row(
                children: [
                  CommunityAvatar(
                    name: community.community.name,
                    imageUrl: community.community.icon,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                community.community.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (community.community.isNsfw) ...[
                              const SizedBox(width: 6),
                              const NsfwBadge(),
                            ],
                            if (pending) ...[
                              const SizedBox(width: 6),
                              const PendingBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'c/${community.community.name} · ${RelativeTime.compactCount(community.counts.subscribers)} members',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                        if ((community.community.description ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          SizedBox(height: 4),
                          Text(
                            community.community.description!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  SizedBox(
                    height: 32,
                    child: pending
                        ? OutlinedButton(
                            onPressed: null,
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size(48, 32),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              side: BorderSide(
                                color: context.colors.borderStrong,
                              ),
                            ),
                            child: Text(l.pendingAction),
                          )
                        : subscribed
                            ? OutlinedButton(
                                onPressed: busy ? null : onToggle,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size(48, 32),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  side: BorderSide(
                                    color: context.colors.borderStrong,
                                  ),
                                ),
                                child: busy
                                    ? SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : Text(l.joinedAction),
                              )
                            : FilledButton(
                                onPressed: busy ? null : onToggle,
                                style: FilledButton.styleFrom(
                                  minimumSize: Size(48, 32),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                  textStyle: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: busy
                                    ? SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(l.joinAction),
                              ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.person,
    required this.counts,
    required this.onTap,
  });

  final Person person;
  final PersonCounts counts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                UserAvatar(
                  name: person.name,
                  imageUrl: person.avatar,
                  size: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.displayNameOrName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'u/${person.name} · ${RelativeTime.compactCount(counts.postCount)} posts',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: context.colors.textFaint,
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

class _CommentResultTile extends StatelessWidget {
  const _CommentResultTile({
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
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatar(
                      name: view.creator.name,
                      imageUrl: view.creator.avatar,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'u/${view.creator.name} ${l.inCommunity(view.community.name)}',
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
                const SizedBox(height: 7),
                MarkdownView(
                  data: view.comment.content,
                  instanceBase: instanceBase,
                  compact: true,
                  selectable: true,
                ),
                const SizedBox(height: 7),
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
