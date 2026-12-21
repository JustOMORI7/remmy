import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/utils/haptics.dart';
import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/entrance_animation.dart';
import '../../widgets/post_card.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../community/community_screen.dart';
import '../home/post_feed_controller.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';
import '../communities/communities_controller.dart';

class SavedPostsScreen extends StatefulWidget {
  const SavedPostsScreen({super.key});

  @override
  State<SavedPostsScreen> createState() => _SavedPostsScreenState();
}

class _SavedPostsScreenState extends State<SavedPostsScreen> {
  PostFeedController? _feed;
  final ScrollController _scroll = ScrollController();
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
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
    if (_scroll.position.extentAfter < 600) {
      _feed?.loadMore();
    }
  }

  void _ensureLoaded() {
    if (_feed != null) return;
    final feed = PostFeedController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
      communities: context.read<CommunitiesController>(),
      savedOnly: true,
    );
    feed.loadInitial();
    _feed = feed;
  }

  Future<void> _signIn() async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'see saved posts',
    );
    if (allowed && mounted) setState(_ensureLoaded);
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _openPost(PostView post) {
    final feed = _feed;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: post.post.id,
          initialPost: post,
          onPostChanged: feed?.replacePost,
          onPostDeleted: feed?.removePost,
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

  Future<void> _vote(PostView post, int direction) async {
    final feed = _feed;
    if (feed == null) return;
    hapticTap(context);
    try {
      await feed.vote(post, direction);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  Future<void> _save(PostView post) async {
    final feed = _feed;
    if (feed == null) return;
    final wasSaved = post.saved;
    hapticTap(context);
    try {
      await feed.toggleSave(post);
      if (wasSaved && mounted) {
        await feed.refresh();
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    if (session.isAuthenticated && !_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(_ensureLoaded);
      });
    }

    return Scaffold(
      appBar: DetailAppBar(
        title: l.savedPosts,
        session: session,
        onProfile: _openProfile,
      ),
      body: SafeArea(
        top: false,
        child:
            session.isAuthenticated ? _buildFeed() : _buildSignedOut(session),
      ),
    );
  }

  Widget _buildSignedOut(SessionController session) {
    final l = AppLocalizations.of(context);
    return EmptyView(
      icon: Icons.bookmark_border_rounded,
      title: l.savedSignInTitle,
      message: l.savedDiscussionsNote(session.instanceHost),
      action: FilledButton(
        onPressed: _signIn,
        child: Text(l.signIn),
      ),
    );
  }

  Widget _buildFeed() {
    final l = AppLocalizations.of(context);
    final feed = _feed;
    if (feed == null) {
      return LoadingView(message: l.loadingSaved);
    }
    return AnimatedBuilder(
      animation: feed,
      builder: (context, _) {
        final policy = ContentPolicy.of(context);
        final posts = policy.visiblePosts(feed.posts);
        if (feed.initialLoading && posts.isEmpty) {
          return LoadingView(message: l.loadingSaved);
        }
        if (feed.error != null && posts.isEmpty) {
          return ErrorView(
            message:
                friendlyLocalized(AppLocalizations.of(context), feed.error!),
            onRetry: feed.loadInitial,
          );
        }
        if (posts.isEmpty) {
          return RefreshIndicator(
            color: context.colors.accent,
            backgroundColor: context.colors.surface,
            onRefresh: feed.refresh,
            child: ListView(
              physics: AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: 380,
                  child: EmptyView(
                    icon: Icons.bookmark_border_rounded,
                    title: l.savedEmptyTitle,
                    message: l.savedEmptyBody,
                  ),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          color: context.colors.accent,
          backgroundColor: context.colors.surface,
          onRefresh: feed.refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView.builder(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: posts.length + 1,
                itemBuilder: (context, index) {
                  if (index == posts.length) {
                    if (feed.loadingMore) return const ListFooterLoading();
                    if (feed.loadMoreError != null) {
                      return LoadMoreError(
                        message: friendlyLocalized(
                            AppLocalizations.of(context), feed.loadMoreError!),
                        onRetry: feed.loadMore,
                      );
                    }
                    return const SizedBox(height: 24);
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
                      onPostChanged: feed.replacePost,
                      onPostDeleted: feed.removePost,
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
      },
    );
  }
}
