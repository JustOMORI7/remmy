import 'package:cached_network_image/cached_network_image.dart';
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
import '../../data/models/enums.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/expandable_markdown.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/nsfw_badge.dart';
import '../../widgets/entrance_animation.dart';
import '../../widgets/post_card.dart';
import '../../widgets/sensitive_reveal.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import 'community_search_screen.dart';
import '../communities/communities_controller.dart';
import '../home/post_feed_controller.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({
    super.key,
    this.communityId,
    this.communityName,
    this.initialCommunity,
  }) : assert(
          communityId != null ||
              communityName != null ||
              initialCommunity != null,
        );

  final int? communityId;
  final String? communityName;
  final CommunityView? initialCommunity;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  CommunityView? _community;
  PostFeedController? _feed;
  final ScrollController _scroll = ScrollController();
  bool _loading = true;
  bool _changingSubscription = false;
  Object? _error;
  bool _favoriteBusy = false;

  @override
  void initState() {
    super.initState();
    _community = widget.initialCommunity;
    _loading = _community == null;
    _scroll.addListener(_onScroll);
    // Start loading posts immediately in parallel with the community header.
    final initialId = _community?.community.id ?? widget.communityId;
    if (initialId != null) {
      _startFeed(initialId);
    }
    _load();
  }

  void _startFeed(int communityId) {
    if (_feed != null) return;
    final feed = PostFeedController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
      communityId: communityId,
      sort: context.read<SettingsController>().defaultPostSort,
    );
    feed.loadInitial();
    _feed = feed;
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _feed?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 700) {
      _feed?.loadMore();
    }
  }

  Future<void> _load({bool bypassCache = false}) async {
    setState(() {
      _loading = _community == null;
      _error = null;
    });
    try {
      final repository = context.read<LemmyRepository>();
      final community = await repository.getCommunity(
        id: widget.communityId ?? _community?.community.id,
        name: widget.communityName,
        bypassCache: bypassCache,
      );
      if (!mounted) return;
      _startFeed(community.community.id);
      setState(() {
        _community = community;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_community == null) _error = error;
      });
    }
  }

  Future<void> _toggleFavorite(CommunityView community) async {
    if (_favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    try {
      await context
          .read<CommunitiesController>()
          .toggleFavorite(CommunitySummary.fromView(community));
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<void> _toggleSubscription() async {
    final community = _community;
    if (community == null || _changingSubscription) return;
    final session = context.read<SessionController>();
    hapticTap(context);
    if (!session.isAuthenticated) {
      final updated = await context
          .read<CommunitiesController>()
          .toggleLocalSubscription(community);
      if (!mounted) return;
      setState(() => _community = updated);
      return;
    }
    final target = !community.isSubscribed;
    setState(() {
      _changingSubscription = true;
      _community = community.copyWith(
        subscription: target
            ? SubscriptionState.subscribed
            : SubscriptionState.notSubscribed,
        counts: community.counts,
      );
    });
    try {
      final updated = await context
          .read<LemmyRepository>()
          .followCommunity(community.community.id, target);
      if (!mounted) return;
      setState(() {
        _community = updated;
        _changingSubscription = false;
      });
      if (mounted) {
        context.read<CommunitiesController>().noteSubscriptionChanged(updated);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _community = community;
        _changingSubscription = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  void _openPost(PostView post) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: post.post.id,
          initialPost: post,
          onPostChanged: _feed?.replacePost,
          onPostDeleted: _feed?.removePost,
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
      MaterialPageRoute(builder: (_) => ProfileScreen()),
    );
  }

  Future<void> _toggleBlockCommunity(CommunityView view) async {
    final l = AppLocalizations.of(context);
    final communities = context.read<CommunitiesController>();
    final isBlacklisted =
        view.blocked || communities.isBlacklisted(view.community.id);
    try {
      final bool ok;
      if (isBlacklisted) {
        ok = await communities.removeFromBlacklist(view.community.id);
      } else {
        ok = await communities.blacklistCommunity(
          CommunitySummary.fromView(view),
        );
      }
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
        return;
      }
      setState(() {
        _community = view.copyWith(blocked: !isBlacklisted);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBlacklisted
                ? l.removedFromBlacklistMsg(view.community.name)
                : l.blacklistedMsg(view.community.name),
          ),
        ),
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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final communities = context.watch<CommunitiesController>();
    final title =
        _community?.community.name ?? widget.communityName ?? 'Community';
    final rawCommunity = _community;
    final community = rawCommunity == null || session.isAuthenticated
        ? rawCommunity
        : rawCommunity.copyWith(
            subscription: communities.isJoined(rawCommunity.community.id)
                ? SubscriptionState.subscribed
                : SubscriptionState.notSubscribed,
          );
    final isFavorite =
        community != null && communities.isFavorite(community.community.id);

    return Scaffold(
      appBar: DetailAppBar(
        title: title,
        session: session,
        onProfile: _openProfile,
        actions: [
          if (community != null)
            IconButton(
              tooltip: l.searchInCommunityTooltip,
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => CommunitySearchScreen(community: community),
                  ),
                );
              },
              icon: Icon(Icons.search_rounded, size: 21),
            ),
          if (community != null)
            IconButton(
              tooltip:
                  isFavorite ? l.removeFavoriteTooltip : l.addFavoriteTooltip,
              onPressed:
                  _favoriteBusy ? null : () => _toggleFavorite(community),
              icon: Icon(
                isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                size: 22,
                color: isFavorite
                    ? context.colors.accent
                    : context.colors.textSecondary,
              ),
            ),
          if (community != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded, size: 21),
              onSelected: (value) {
                if (value == 'block') _toggleBlockCommunity(community);
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    community.blocked ||
                            communities.isBlacklisted(community.community.id)
                        ? l.removeFromBlacklist
                        : l.blacklistCommunity,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _buildBody(session),
    );
  }

  Widget _buildBody(SessionController session) {
    final l = AppLocalizations.of(context);
    if (_loading) {
      return LoadingView(message: l.loadingCommunity);
    }
    if (_error != null || _community == null) {
      return ErrorView(
        message: friendlyLocalized(
            AppLocalizations.of(context), _error ?? l.communityUnavailable),
        onRetry: _load,
      );
    }
    final policy = ContentPolicy.of(context);
    final community = _community!;
    final feed = _feed;
    final banner = community.community.banner;
    final sensitive = community.community.isNsfw;
    if (sensitive && policy.hidesSensitive) {
      return EmptyView(
        icon: Icons.visibility_off_outlined,
        title: l.communityHiddenTitle,
        message: l.communityHiddenSensitive,
      );
    }

    final content = RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: () async {
        await Future.wait([
          _load(bypassCache: true),
          feed?.refresh() ?? Future.value(),
        ]);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            controller: _scroll,
            physics: AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _CommunityHeader(
                  community: community,
                  banner: banner,
                  changing: _changingSubscription,
                  onToggle: _toggleSubscription,
                ),
              ),
              if (feed != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
                    child: Row(
                      children: [
                        const Spacer(),
                        PopupMenuButton<PostSortType>(
                          tooltip: l.sortPosts,
                          initialValue: feed.sort,
                          onSelected: feed.setSort,
                          color: context.colors.surfaceRaised,
                          constraints: const BoxConstraints(minWidth: 180),
                          itemBuilder: (context) => [
                            for (final value in PostSortType.values)
                              PopupMenuItem<PostSortType>(
                                value: value,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        postSortLabel(l, value),
                                        style: TextStyle(
                                          color: value == feed.sort
                                              ? context.colors.accent
                                              : context.colors.textPrimary,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    if (value == feed.sort)
                                      Icon(
                                        Icons.check_rounded,
                                        size: 17,
                                        color: context.colors.accent,
                                      ),
                                  ],
                                ),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sort_rounded,
                                  size: 18,
                                  color: context.colors.textMuted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  postSortLabel(l, feed.sort),
                                  style: TextStyle(
                                    color: context.colors.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.expand_more_rounded,
                                  size: 16,
                                  color: context.colors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (feed == null)
                SliverToBoxAdapter(
                  child: LoadingView(message: l.loadingPosts),
                )
              else
                ListenableBuilder(
                  listenable: feed,
                  builder: (context, _) => SliverMainAxisGroup(
                    slivers: _buildFeedSlivers(feed, session, policy),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        ),
      ),
    );

    if (sensitive && policy.blursSensitive) {
      return SensitiveReveal(
        label: l.sensitiveContentLabel,
        borderRadius: 0,
        child: content,
      );
    }
    return content;
  }

  List<Widget> _buildFeedSlivers(
    PostFeedController feed,
    SessionController session,
    ContentPolicy policy,
  ) {
    final l = AppLocalizations.of(context);
    final posts = policy.visiblePosts(feed.posts);
    if (posts.length < 6 && feed.hasMore && !feed.loadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) feed.loadMore();
      });
    }
    if (feed.initialLoading && posts.isEmpty) {
      return [
        SliverToBoxAdapter(child: LoadingView(message: l.loadingPosts)),
      ];
    }
    if (feed.error != null && posts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: ErrorView(
            message:
                friendlyLocalized(AppLocalizations.of(context), feed.error!),
            onRetry: feed.loadInitial,
          ),
        ),
      ];
    }
    if (posts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyView(
            icon: Icons.forum_outlined,
            title: l.noPostsYet,
            message: l.noVisiblePostsCommunity,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: posts.length,
        itemBuilder: (context, index) {
          final post = posts[index];
          return EntranceAnimation(
            key: ValueKey('entrance-${post.post.id}'),
            index: index,
            child: PostCard(
              key: ValueKey(post.post.id),
              post: post,
              session: session,
              sensitiveBlur: policy.shouldBlurPost(post),
              onPostChanged: feed.replacePost,
              onPostDeleted: feed.removePost,
              onOpen: () => _openPost(post),
              onComments: () => _openPost(post),
              onCommunityTap: () {},
              onUserTap: () => _openUser(post),
              onVote: (direction) async {
                final allowed = await requireAuthentication(
                  context,
                  session,
                  action: 'vote on posts',
                );
                if (!allowed || !mounted) return;
                try {
                  await feed.vote(post, direction);
                } on Object catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(friendlyLocalized(
                            AppLocalizations.of(context), error))),
                  );
                }
              },
              onSave: () async {
                final allowed = await requireAuthentication(
                  context,
                  session,
                  action: 'save posts',
                );
                if (!allowed || !mounted) return;
                try {
                  await feed.toggleSave(post);
                } on Object catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(friendlyLocalized(
                            AppLocalizations.of(context), error))),
                  );
                }
              },
            ),
          );
        },
      ),
      SliverToBoxAdapter(
        child: feed.loadingMore
            ? const ListFooterLoading()
            : feed.loadMoreError != null
                ? LoadMoreError(
                    message: friendlyLocalized(
                        AppLocalizations.of(context), feed.loadMoreError!),
                    onRetry: feed.loadMore,
                  )
                : const SizedBox(height: 8),
      ),
    ];
  }
}

class _CommunityHeader extends StatefulWidget {
  const _CommunityHeader({
    required this.community,
    required this.banner,
    required this.changing,
    required this.onToggle,
  });

  final CommunityView community;
  final String? banner;
  final bool changing;
  final VoidCallback onToggle;

  @override
  State<_CommunityHeader> createState() => _CommunityHeaderState();
}

class _CommunityHeaderState extends State<_CommunityHeader> {
  bool _rulesExpanded = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final community = widget.community;
    final banner = widget.banner;
    final changing = widget.changing;
    final onToggle = widget.onToggle;
    final description = community.community.description?.trim() ?? '';
    final rules = community.community.rules?.trim() ?? '';
    final subscribed = community.isSubscribed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null)
          SizedBox(
            height: 118,
            child: CachedNetworkImage(
              imageUrl: banner,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  ColoredBox(color: context.colors.surfaceRaised),
              errorWidget: (context, url, error) =>
                  ColoredBox(color: context.colors.surfaceRaised),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, banner == null ? 18 : 0, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.colors.background,
                    width: 3,
                  ),
                ),
                child: CommunityAvatar(
                  name: community.community.name,
                  imageUrl: community.community.icon,
                  size: 58,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        community.community.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const SizedBox(width: 0),
                          Flexible(
                            child: Text(
                              'c/${community.community.name} · ${community.community.instanceLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (community.community.isNsfw) const NsfwBadge(),
                          if (community.subscription ==
                              SubscriptionState.pending) ...[
                            const SizedBox(width: 6),
                            const PendingBadge(),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 38,
                child: FilledButton(
                  onPressed: changing ||
                          community.subscription == SubscriptionState.pending
                      ? null
                      : onToggle,
                  style: FilledButton.styleFrom(
                    backgroundColor: subscribed
                        ? context.colors.surfaceRaised
                        : context.colors.accent,
                    foregroundColor: subscribed
                        ? context.colors.textPrimary
                        : context.colors.onAccent,
                    minimumSize: Size(48, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    side: BorderSide(
                      color: subscribed
                          ? context.colors.borderStrong
                          : context.colors.accent,
                    ),
                  ),
                  child: changing
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.colors.textSecondary,
                          ),
                        )
                      : Text(subscribed ? l.joinedAction : l.joinAction),
                ),
              ),
            ],
          ),
        ),
        if (description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ExpandableMarkdown(
              markdown: description,
              instanceBase: '',
            ),
          ),
        if (rules.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: InkWell(
              onTap: () => setState(() => _rulesExpanded = !_rulesExpanded),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: context.colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.colors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.gavel_rounded,
                      size: 16,
                      color: context.colors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.rules,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      _rulesExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 20,
                      color: context.colors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_rulesExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: MarkdownView(
                data: rules,
                instanceBase: '',
                compact: true,
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _CommunityStat(
                value: RelativeTime.compactCount(community.counts.subscribers),
                label: l.postMetaMembers,
              ),
              _CommunityStat(
                value: RelativeTime.compactCount(community.counts.posts),
                label: l.postsCountLabel,
              ),
              _CommunityStat(
                value: RelativeTime.compactCount(community.counts.comments),
                label: l.commentCountLabel,
              ),
              _CommunityStat(
                value: RelativeTime.compactCount(
                  community.counts.usersActiveMonth,
                ),
                label: l.activeUsersLabel,
              ),
            ],
          ),
        ),
        Divider(height: 1),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Text(
            l.searchPosts,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CommunityStat extends StatelessWidget {
  const _CommunityStat({required this.value, required this.label});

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
            fontSize: 13,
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
