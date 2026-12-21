import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/enum_labels.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../data/models/enums.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/entrance_animation.dart';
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
import 'post_feed_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenMenu,
    required this.onOpenSearch,
  });

  final VoidCallback onOpenMenu;
  final VoidCallback onOpenSearch;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen>
    with AutomaticKeepAliveClientMixin<HomeScreen> {
  late final PostFeedController _controller;
  late final ScrollController _scrollController;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    _controller = PostFeedController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
      communities: context.read<CommunitiesController>(),
      listingType: settings.defaultListing,
      sort: settings.defaultPostSort,
    );
    _scrollController = ScrollController()..addListener(_onScroll);
    context.read<CommunitiesController>().addListener(_onBlacklistChanged);
    _controller.loadInitial();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 700) {
      _controller.loadMore();
    }
  }

  void _onBlacklistChanged() {
    _controller.pruneBlacklisted();
  }

  Future<void> _refresh() async {
    await _controller.refresh();
    if (!mounted) return;
    if (_controller.error != null && _controller.posts.isNotEmpty) {
      _showError(_controller.error!);
    }
  }

  Future<void> _openPost(PostView post) async {
    final session = context.read<SessionController>();
    if (session.isAuthenticated && !post.read) {
      final readPost = post.copyWith(read: true);
      _controller.replacePost(readPost);
      unawaited(
        context
            .read<LemmyRepository>()
            .markPostRead(post.post.id, true)
            .catchError((_) {}),
      );
      post = readPost;
    }
    await Navigator.of(context).push<void>(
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

  Future<void> _openCommunity(PostView post) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommunityScreen(
          communityId: post.community.id,
          communityName: post.community.name,
        ),
      ),
    );
  }

  Future<void> _openUser(PostView post) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: post.creator),
      ),
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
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
    try {
      await _controller.vote(post, direction);
    } on Object catch (error) {
      if (!mounted) return;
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
    try {
      await _controller.toggleSave(post);
    } on Object catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  Future<void> _selectListing(PostListingType listing) async {
    await _controller.setListing(listing);
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content:
              Text(friendlyLocalized(AppLocalizations.of(context), error))),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final session = context.watch<SessionController>();

    return Scaffold(
      appBar: HomeAppBar(
        session: session,
        onMenu: widget.onOpenMenu,
        onSearch: widget.onOpenSearch,
        onProfile: _openProfile,
      ),
      body: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ListingHeader(
                  listing: _controller.listingType,
                  onSelected: _selectListing,
                  sort: _controller.sort,
                  onSortSelected: (value) => _controller.setSort(value),
                ),
                Expanded(child: _buildFeed(context)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFeed(BuildContext context) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final posts = policy.visiblePosts(_controller.posts);
    if (posts.length < 6 &&
        _controller.hasMore &&
        !_controller.loadingMore &&
        !_controller.initialLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.loadMore();
      });
    }
    if (_controller.initialLoading && posts.isEmpty) {
      return LoadingView(message: l.loadingFeed);
    }
    if (_controller.error != null && posts.isEmpty) {
      return ErrorView(
        message:
            friendlyLocalized(AppLocalizations.of(context), _controller.error!),
        onRetry: _controller.loadInitial,
      );
    }
    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: context.colors.accent,
        backgroundColor: context.colors.surface,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.45,
              child: EmptyView(
                icon: Icons.forum_outlined,
                title: l.nothingHereYet,
                message: _controller.listingType == PostListingType.subscribed
                    ? l.subscribePrompt
                    : _controller.posts.isEmpty
                        ? l.noPostsReturned
                        : l.onlySensitiveReturned,
              ),
            ),
          ],
        ),
      );
    }

    final itemCount = posts.length + 1;
    return RefreshIndicator(
      onRefresh: _refresh,
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView.builder(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index == posts.length) {
                return _FeedFooter(controller: _controller);
              }
              final post = posts[index];
              return EntranceAnimation(
                key: ValueKey('entrance-${post.post.id}'),
                index: index,
                child: PostCard(
                  key: ValueKey(post.post.id),
                  post: post,
                  session: context.read<SessionController>(),
                  sensitiveBlur: policy.shouldBlurPost(post),
                  onPostChanged: _controller.replacePost,
                  onPostDeleted: _controller.removePost,
                  onOpen: () => _openPost(post),
                  onComments: () => _openPost(post),
                  onCommunityTap: () => _openCommunity(post),
                  onUserTap: () => _openUser(post),
                  onVote: (direction) => _vote(post, direction),
                  onSave: () => _save(post),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ListingHeader extends StatelessWidget {
  const _ListingHeader({
    required this.listing,
    required this.onSelected,
    required this.sort,
    required this.onSortSelected,
  });

  final PostListingType listing;
  final ValueChanged<PostListingType> onSelected;
  final PostSortType sort;
  final ValueChanged<PostSortType> onSortSelected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          PopupMenuButton<PostListingType>(
            tooltip: l.feedChooseFeed,
            initialValue: listing,
            onSelected: onSelected,
            color: context.colors.surfaceRaised,
            constraints: const BoxConstraints(minWidth: 180),
            itemBuilder: (context) => [
              for (final value in PostListingType.values)
                PopupMenuItem<PostListingType>(
                  value: value,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          listingTypeLabel(l, value),
                          style: TextStyle(
                            color: value == listing
                                ? context.colors.accent
                                : context.colors.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (value == listing)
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
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listingTypeLabel(l, listing),
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: context.colors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          PopupMenuButton<PostSortType>(
            tooltip: l.sortPosts,
            initialValue: sort,
            onSelected: onSortSelected,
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
                            color: value == sort
                                ? context.colors.accent
                                : context.colors.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (value == sort)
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
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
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
                    postSortLabel(l, sort),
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
          if (listing == PostListingType.subscribed)
            Padding(
              padding: EdgeInsets.only(right: 2),
              child: Text(
                l.listingSubscribed,
                style: TextStyle(
                  color: context.colors.textFaint,
                  fontSize: 10.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FeedFooter extends StatelessWidget {
  const _FeedFooter({required this.controller});

  final PostFeedController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loadingMore) {
      return const ListFooterLoading();
    }
    if (controller.loadMoreError != null) {
      return LoadMoreError(
        message: friendlyLocalized(
            AppLocalizations.of(context), controller.loadMoreError!),
        onRetry: controller.loadMore,
      );
    }
    if (!controller.hasMore) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            "You're all caught up",
            style: TextStyle(color: context.colors.textFaint, fontSize: 11),
          ),
        ),
      );
    }
    return const SizedBox(height: 30);
  }
}
