import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/settings/app_settings.dart';
import '../core/settings/settings_controller.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/relative_time.dart';
import '../core/api/api_exception.dart';
import '../data/models/post.dart';
import '../data/repositories/lemmy_repository.dart';
import '../features/communities/communities_controller.dart';
import '../features/create/edit_post_screen.dart';
import '../features/shell/session_controller.dart';
import 'action_pills.dart';
import 'avatars.dart';
import 'markdown_view.dart';
import 'nsfw_badge.dart';
import 'swipe_actions.dart';
import 'post_media.dart';
import 'sensitive_reveal.dart';

/// Reusable post card matching the supplied home-feed reference.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onOpen,
    required this.onComments,
    this.onCommunityTap,
    this.onUserTap,
    this.onVote,
    this.onSave,
    this.session,
    this.sensitiveBlur = false,
    this.onPostChanged,
    this.onPostDeleted,
  });

  final PostView post;
  final VoidCallback onOpen;
  final VoidCallback onComments;
  final VoidCallback? onCommunityTap;
  final VoidCallback? onUserTap;
  final ValueChanged<int>? onVote;
  final VoidCallback? onSave;
  final SessionController? session;
  final bool sensitiveBlur;
  final ValueChanged<PostView>? onPostChanged;
  final ValueChanged<int>? onPostDeleted;

  bool _isOwnPost(BuildContext context) {
    final myId = session?.myUser?.person.id ?? _sessionIdFromContext(context);
    return myId != null && myId == post.creator.id;
  }

  int? _sessionIdFromContext(BuildContext context) {
    try {
      return context.read<SessionController>().myUser?.person.id;
    } on Object {
      return null;
    }
  }

  SwipeActionSpec? _specFor(BuildContext context, SwipeAction action) {
    final l = AppLocalizations.of(context);
    switch (action) {
      case SwipeAction.none:
        return null;
      case SwipeAction.upvote:
        if (onVote == null) return null;
        return SwipeActionSpec(
          icon: Icons.arrow_upward_rounded,
          label: l.swipeUpvote,
          onTrigger: () => onVote!(1),
        );
      case SwipeAction.downvote:
        if (onVote == null) return null;
        return SwipeActionSpec(
          icon: Icons.arrow_downward_rounded,
          label: l.swipeDownvote,
          onTrigger: () => onVote!(-1),
        );
      case SwipeAction.save:
        if (onSave == null) return null;
        return SwipeActionSpec(
          icon: post.saved
              ? Icons.bookmark_remove_rounded
              : Icons.bookmark_add_rounded,
          label: post.saved ? 'Unsave' : l.saveAction,
          onTrigger: onSave!,
        );
      case SwipeAction.reply:
        return SwipeActionSpec(
          icon: Icons.mode_comment_outlined,
          label: l.commentsHeader,
          onTrigger: onComments,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    var content = _content(context);
    final settings = maybeSettings(context);
    if (!sensitiveBlur && (settings?.swipeEnabled ?? true)) {
      content = SwipeActions(
        lightFactor: settings?.swipeLightFactor ?? 0.25,
        heavyFactor: settings?.swipeHeavyFactor ?? 0.5,
        startToEnd:
            _specFor(context, settings?.postSwipeRight ?? SwipeAction.upvote),
        startToEndHeavy: _specFor(
          context,
          settings?.postSwipeRightHeavy ?? SwipeAction.downvote,
        ),
        endToStart:
            _specFor(context, settings?.postSwipeLeft ?? SwipeAction.save),
        endToStartHeavy: _specFor(
          context,
          settings?.postSwipeLeftHeavy ?? SwipeAction.reply,
        ),
        child: content,
      );
    }
    if (!sensitiveBlur) return content;
    return SensitiveReveal(
      label: l.sensitivePost,
      borderRadius: 0,
      child: content,
    );
  }

  void _openMediaPreview(BuildContext context, String url) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ImagePreviewScreen(
          imageUrl: url,
          altText: post.post.altText,
        ),
      ),
    );
  }

  Widget _withPlayBadge(Widget child) {
    if (!post.isVideoPost) return child;
    return Stack(
      children: [
        child,
        Positioned(
          right: 8,
          bottom: 8,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
        ),
      ],
    );
  }

  Widget _videoPlaceholder(BuildContext context,
      {required double aspectRatio, bool compact = false}) {
    final blur = maybeSettings(context)?.blurMedia ?? false;
    final box = AspectRatio(
      aspectRatio: aspectRatio,
      child: GestureDetector(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            color: context.colors.surfaceRaised,
            gradient: compact
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      context.colors.surfaceRaised,
                      context.colors.background,
                    ],
                  ),
          ),
          child: Stack(
            children: [
              Center(
                child: Container(
                  width: compact ? 34 : 54,
                  height: compact ? 34 : 54,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: compact ? 22 : 32,
                  ),
                ),
              ),
              if (!compact)
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      AppLocalizations.of(context).videoBadge,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!blur) return box;
    return SensitiveReveal(
      label: null,
      borderRadius: 0,
      child: box,
    );
  }

  Widget _content(BuildContext context) {
    final l = AppLocalizations.of(context);
    final settings = maybeSettings(context);
    final compact = settings?.compactCards ?? false;
    final showAvatars = settings?.showAvatars ?? true;
    final showBodyPreview = settings?.showBodyPreview ?? true;
    final showShareButton = settings?.showShareButton ?? true;
    final cardRadius = settings?.cardRadius ?? 16.0;
    final cardsMode = settings?.postLayout == PostLayoutMode.cards;
    final cardSpacing = settings?.cardSpacing ?? 5.0;
    final instanceBase =
        session?.instanceUrl ?? 'https://${post.community.instanceLabel}';
    final bodyPreview = plainTextPreview(post.post.body);
    final imageUrl = (settings?.isDataSaver ?? false)
        ? (post.post.thumbnailUrl ?? post.feedImageUrl)
        : post.feedImageUrl;
    final imageAspect =
        (settings?.imageHeightMode ?? PostImageHeight.cropped) ==
                PostImageHeight.natural
            ? (post.imageAspectRatio ?? (16 / 9)).clamp(0.6, 2.2).toDouble()
            : 16 / 9;

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, compact ? 8 : 12, 8, 6),
          child: Row(
            children: [
              if (showAvatars) ...[
                GestureDetector(
                  onTap: onCommunityTap,
                  child: CommunityAvatar(
                    name: post.community.name,
                    imageUrl: post.community.icon,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: onCommunityTap,
                      child: Text(
                        'c/${post.community.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    GestureDetector(
                      onTap: onUserTap,
                      child: Text(
                        'u/${post.creator.name} · ${RelativeTime.short(post.counts.published ?? post.post.published)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _PostMenu(
                post: post,
                instanceBase: instanceBase,
                onSave: onSave,
                isOwn: _isOwnPost(context),
                onPostChanged: onPostChanged,
                onPostDeleted: onPostDeleted,
              ),
            ],
          ),
        ),
        InkWell(
          onTap: onOpen,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, compact ? 2 : 4, 16, 0),
            child: compact
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    post.post.name,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: post.read
                                          ? context.colors.textSecondary
                                          : context.colors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 1.25,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                                if (post.isNsfw) ...[
                                  const SizedBox(width: 8),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: NsfwBadge(),
                                  ),
                                ],
                              ],
                            ),
                            if (bodyPreview.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                bodyPreview,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textSecondary,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                            if (imageUrl == null &&
                                post.externalHost != null) ...[
                              const SizedBox(height: 6),
                              _LinkChip(host: post.externalHost!),
                            ],
                          ],
                        ),
                      ),
                      if (imageUrl != null) ...[
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 92,
                            child: _withPlayBadge(PostMedia(
                              imageUrl: imageUrl,
                              aspectRatio: 4 / 3,
                              altText: post.post.altText,
                              blurred: settings?.blurMedia ?? false,
                              onTap: () => _openMediaPreview(context, imageUrl),
                            )),
                          ),
                        ),
                      ] else if (post.isVideoPost) ...[
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 92,
                            child: _videoPlaceholder(
                              context,
                              aspectRatio: 4 / 3,
                              compact: true,
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              post.post.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: post.read
                                    ? context.colors.textSecondary
                                    : context.colors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                height: 1.28,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                          if (post.isNsfw) ...[
                            const SizedBox(width: 8),
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
                              child: NsfwBadge(),
                            ),
                          ],
                        ],
                      ),
                      if (showBodyPreview && bodyPreview.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          bodyPreview,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 13,
                            height: 1.42,
                          ),
                        ),
                      ],
                      if (imageUrl == null && post.externalHost != null) ...[
                        const SizedBox(height: 8),
                        _LinkChip(host: post.externalHost!),
                      ],
                    ],
                  ),
          ),
        ),
        if (imageUrl != null && !compact) ...[
          const SizedBox(height: 10),
          if (cardsMode)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _withPlayBadge(PostMedia(
                  imageUrl: imageUrl,
                  aspectRatio: imageAspect,
                  altText: post.post.altText,
                  blurred: settings?.blurMedia ?? false,
                  onTap: () => _openMediaPreview(context, imageUrl),
                )),
              ),
            )
          else
            _withPlayBadge(PostMedia(
              imageUrl: imageUrl,
              aspectRatio: imageAspect,
              altText: post.post.altText,
              blurred: settings?.blurMedia ?? false,
              onTap: () => _openMediaPreview(context, imageUrl),
            )),
        ] else if (post.isVideoPost && !compact) ...[
          const SizedBox(height: 10),
          if (cardsMode)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _videoPlaceholder(context, aspectRatio: imageAspect),
              ),
            )
          else
            _videoPlaceholder(context, aspectRatio: imageAspect),
        ],
        Padding(
          padding:
              EdgeInsets.fromLTRB(14, compact ? 6 : 10, 14, compact ? 6 : 10),
          child: Row(
            children: [
              Expanded(
                flex: 112,
                child: VotePill(
                  score: post.counts.score,
                  myVote: post.myVote,
                  onVote: onVote ?? (_) {},
                  enabled: onVote != null,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 102,
                child: CountPill(
                  icon: Icons.mode_comment_outlined,
                  count: post.counts.comments,
                  onTap: onComments,
                  semanticLabel: l.commentsHeader,
                ),
              ),
              if (showShareButton) ...[
                SizedBox(width: 8),
                Expanded(
                  flex: 62,
                  child: IconActionPill(
                    icon: Icons.ios_share_rounded,
                    tooltip: l.copyLink,
                    onTap: post.link.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: post.link));
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(content: Text(l.linkCopied)),
                            );
                          },
                  ),
                ),
              ],
              SizedBox(width: 8),
              Expanded(
                flex: 62,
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
        ),
        if (compact || !cardsMode) const Divider(height: 1),
      ],
    );
    if (compact || !cardsMode) return column;
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: cardSpacing > 0 ? 10 : 0,
        vertical: cardSpacing,
      ),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: context.colors.border.withValues(alpha: 0.7),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: column,
    );
  }
}

class _PostMenu extends StatelessWidget {
  const _PostMenu({
    required this.post,
    required this.instanceBase,
    this.onSave,
    this.isOwn = false,
    this.onPostChanged,
    this.onPostDeleted,
  });

  final PostView post;
  final String instanceBase;
  final VoidCallback? onSave;
  final bool isOwn;
  final ValueChanged<PostView>? onPostChanged;
  final ValueChanged<int>? onPostDeleted;

  Future<void> _edit(BuildContext context) async {
    final updated = await Navigator.of(context).push<PostView>(
      MaterialPageRoute(builder: (_) => EditPostScreen(post: post)),
    );
    if (updated != null) onPostChanged?.call(updated);
  }

  Future<void> _blacklistCommunity(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final communities = context.read<CommunitiesController>();
      final ok = await communities.blacklistCommunity(
        CommunitySummary.fromCommunitySummary(post.community),
      );
      if (!context.mounted) return;
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(l.blacklistedMsg(post.community.name))),
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyLocalized(l, error))),
      );
    }
  }

  Future<void> _delete(BuildContext context) async {
    final l = AppLocalizations.of(context);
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
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<LemmyRepository>().deletePost(post.post.id);
      if (!context.mounted) return;
      onPostDeleted?.call(post.post.id);
    } on Object catch (error) {
      if (!context.mounted) return;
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
    return PopupMenuButton<String>(
      tooltip: l.postOptions,
      padding: EdgeInsets.zero,
      iconSize: 20,
      icon: Icon(Icons.more_horiz_rounded, color: context.colors.textFaint),
      constraints: BoxConstraints(minWidth: 190),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            _edit(context);
          case 'delete':
            _delete(context);
          case 'save':
            onSave?.call();
          case 'copy':
            if (post.link.isNotEmpty) {
              Clipboard.setData(ClipboardData(text: post.link));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(l.linkCopied)),
              );
            }
          case 'copy_title':
            if (post.post.name.trim().isNotEmpty) {
              Clipboard.setData(ClipboardData(text: post.post.name));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(l.titleCopied)),
              );
            }
          case 'copy_body':
            if (post.post.body.trim().isNotEmpty) {
              Clipboard.setData(ClipboardData(text: post.post.body));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(content: Text(l.bodyCopied)),
              );
            }
          case 'blacklist':
            _blacklistCommunity(context);
          case 'open':
            final url = post.post.url;
            if (url != null) {
              LinkHandler.open(context, url, instanceBase: instanceBase);
            }
        }
      },
      itemBuilder: (context) => [
        if (isOwn) ...[
          PopupMenuItem(
            value: 'edit',
            child: _MenuRow(
              icon: Icons.edit_outlined,
              label: l.editPostTitle,
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: _MenuRow(
              icon: Icons.delete_outline_rounded,
              label: l.deletePost,
            ),
          ),
        ],
        PopupMenuItem(
          value: 'save',
          enabled: onSave != null,
          child: _MenuRow(
            icon: post.saved
                ? Icons.bookmark_remove_outlined
                : Icons.bookmark_add_outlined,
            label: post.saved ? l.unsavePostMenu : l.savePostMenu,
          ),
        ),
        PopupMenuItem(
          value: 'copy',
          enabled: post.link.isNotEmpty,
          child: _MenuRow(
            icon: Icons.link_rounded,
            label: l.copyLink,
          ),
        ),
        if (post.post.name.trim().isNotEmpty)
          PopupMenuItem(
            value: 'copy_title',
            child: _MenuRow(
              icon: Icons.title_rounded,
              label: l.copyTitle,
            ),
          ),
        if (post.post.body.trim().isNotEmpty)
          PopupMenuItem(
            value: 'copy_body',
            child: _MenuRow(
              icon: Icons.content_copy_rounded,
              label: l.copyBody,
            ),
          ),
        PopupMenuItem(
          value: 'blacklist',
          child: _MenuRow(
            icon: Icons.block_rounded,
            label: l.blacklistCommunity,
          ),
        ),
        if (post.post.url != null)
          PopupMenuItem(
            value: 'open',
            child: _MenuRow(
              icon: Icons.open_in_new_rounded,
              label: l.openLink,
            ),
          ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.colors.textSecondary),
        const SizedBox(width: 10),
        Text(label),
      ],
    );
  }
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.host});

  final String host;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.link_rounded,
            size: 13,
            color: context.colors.textMuted,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              host,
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
    );
  }
}
