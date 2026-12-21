import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/notifications.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/deletion_label.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/sensitive_reveal.dart';
import '../../widgets/swipe_actions.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';
import 'inbox_controller.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen>
    with AutomaticKeepAliveClientMixin<InboxScreen> {
  late final InboxController _controller;
  final ScrollController _scroll = ScrollController();
  bool _started = false;
  bool _selecting = false;
  final Set<String> _selected = <String>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _controller = InboxController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
    );
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      _controller.loadMore();
    }
  }

  Future<void> _signIn() async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'use your inbox',
    );
    if (allowed && mounted) {
      setState(() {});
      _controller.load();
    }
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  Future<void> _openItem(NotificationItem item) async {
    try {
      await _controller.markRead(item);
    } on Object {
      // Reading the post is more important than the read receipt.
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          postId: item.commentView.post.id,
          targetCommentId: item.commentView.comment.id,
        ),
      ),
    );
  }

  Future<void> _markAllRead() async {
    try {
      await _controller.markAllRead();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error))),
      );
    }
  }

  void _enterSelection(NotificationItem item) {
    hapticTap(context);
    setState(() {
      _selecting = true;
      _selected
        ..clear()
        ..add(item.key);
    });
  }

  void _toggleSelected(String key) {
    setState(() {
      if (!_selected.remove(key)) _selected.add(key);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _exitSelection() {
    if (!_selecting && _selected.isEmpty) return;
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _showUndo(List<(NotificationItem, int)> entries) {
    final l = AppLocalizations.of(context);
    if (!mounted || entries.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          entries.length == 1
              ? l.inboxDeletedMsg
              : '${entries.length} notifications deleted',
        ),
        action: SnackBarAction(
          label: l.undoAction,
          onPressed: () => _controller.restoreItems(entries),
        ),
      ),
    );
  }

  Future<void> _dismissOne(NotificationItem item) async {
    final entries = await _controller.dismissItems([item]);
    _showUndo(entries);
  }

  Future<void> _deleteSelected() async {
    final l = AppLocalizations.of(context);
    final items = _controller.items
        .where((item) => _selected.contains(item.key))
        .toList();
    if (items.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          items.length == 1
              ? l.inboxDeleteQuestionOne
              : l.deleteNotificationsCount('${items.length}'),
        ),
        content: Text(
          l.inboxDeleteNote,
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
    _exitSelection();
    final entries = await _controller.dismissItems(items);
    _showUndo(entries);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    super.build(context);
    final session = context.watch<SessionController>();
    if (session.isAuthenticated && !_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.load();
      });
    }
    if (!session.isAuthenticated) {
      _started = false;
    }

    return Scaffold(
      appBar: _selecting
          ? RemmyAppBar(
              leading: IconButton(
                tooltip: l.inboxCancelSelection,
                onPressed: _exitSelection,
                icon: Icon(Icons.close_rounded, size: 22),
              ),
              title: Text(
                l.inboxSelectedCount(_selected.length),
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: l.inboxDeleteSelected,
                  onPressed: _selected.isEmpty ? null : _deleteSelected,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 22,
                    color: context.colors.nsfw,
                  ),
                ),
              ],
            )
          : RemmyAppBar(
              title: Text(
                l.inbox,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              actions: [
                if (session.isAuthenticated)
                  IconButton(
                    tooltip: l.inboxMarkAllRead,
                    onPressed: _markAllRead,
                    icon: const Icon(Icons.done_all_rounded, size: 21),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: ProfileButton(session: session, onTap: _openProfile),
                ),
              ],
            ),
      body: SafeArea(
        top: false,
        child: session.isAuthenticated
            ? _buildInbox(session)
            : _SignedOutView(
                host: session.instanceHost,
                onSignIn: _signIn,
              ),
      ),
    );
  }

  Widget _buildInbox(SessionController session) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: _InboxTabs(
                tab: _controller.tab,
                replies: session.unread.replies,
                mentions: session.unread.mentions,
                onChanged: (tab) {
                  _exitSelection();
                  _controller.setTab(tab);
                },
              ),
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _buildList(session),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(SessionController session) {
    final l = AppLocalizations.of(context);
    final policy = ContentPolicy.of(context);
    final items = _controller.items
        .where((item) => policy.allows(
              item.commentView.post.isNsfw || item.commentView.community.isNsfw,
            ))
        .toList(growable: false);
    if (_controller.loading && items.isEmpty) {
      return LoadingView(message: l.loadingInbox);
    }
    if (_controller.error != null && items.isEmpty) {
      return ErrorView(
        message:
            friendlyLocalized(AppLocalizations.of(context), _controller.error!),
        onRetry: _controller.load,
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
              height: MediaQuery.sizeOf(context).height * 0.5,
              child: EmptyView(
                icon: _controller.tab == InboxTab.replies
                    ? Icons.reply_rounded
                    : Icons.alternate_email_rounded,
                title: _controller.tab == InboxTab.replies
                    ? l.inboxNoReplies
                    : l.inboxNoMentions,
                message: l.inboxEmptyBody,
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
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: items.length + 1,
        itemBuilder: (context, index) {
          if (index == items.length) {
            if (_controller.loadingMore) return const ListFooterLoading();
            if (_controller.loadMoreError != null) {
              return LoadMoreError(
                message: friendlyLocalized(
                    AppLocalizations.of(context), _controller.loadMoreError!),
                onRetry: _controller.loadMore,
              );
            }
            return SizedBox(height: 24);
          }
          final item = items[index];
          final sensitive =
              item.commentView.post.isNsfw || item.commentView.community.isNsfw;
          final selected = _selecting && _selected.contains(item.key);
          Widget tile = _NotificationTile(
            key: ValueKey(item.key),
            item: item,
            instanceBase: session.instanceUrl ?? '',
            selected: selected,
            onTap: () {
              if (_selecting) {
                _toggleSelected(item.key);
              } else {
                _openItem(item);
              }
            },
            onLongPress: _selecting ? null : () => _enterSelection(item),
            onUser: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) =>
                    UserProfileScreen(person: item.commentView.creator),
              ),
            ),
          );
          if (policy.shouldBlur(sensitive)) {
            tile = SensitiveReveal(
              label: l.sensitiveContentSubtitle,
              borderRadius: 0,
              child: tile,
            );
          }
          final swipeEnabled = (maybeSettings(context)?.swipeEnabled ?? true) &&
              !_selecting &&
              !policy.shouldBlur(sensitive);
          final swipeSettings = maybeSettings(context);
          return SwipeActions(
            enabled: swipeEnabled,
            lightFactor: swipeSettings?.swipeLightFactor ?? 0.25,
            heavyFactor: swipeSettings?.swipeHeavyFactor ?? 0.5,
            endToStart: SwipeActionSpec(
              icon: Icons.delete_outline_rounded,
              label: l.deleteAction,
              color: context.colors.nsfw,
              onTrigger: () => _dismissOne(item),
            ),
            child: tile,
          );
        },
      ),
    );
  }
}

class _InboxTabs extends StatelessWidget {
  const _InboxTabs({
    required this.tab,
    required this.replies,
    required this.mentions,
    required this.onChanged,
  });

  final InboxTab tab;
  final int replies;
  final int mentions;
  final ValueChanged<InboxTab> onChanged;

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
          _InboxTabButton(
            label: l.notifReplies,
            count: replies,
            selected: tab == InboxTab.replies,
            onTap: () => onChanged(InboxTab.replies),
          ),
          _InboxTabButton(
            label: l.notifMentions,
            count: mentions,
            selected: tab == InboxTab.mentions,
            onTap: () => onChanged(InboxTab.mentions),
          ),
        ],
      ),
    );
  }
}

class _InboxTabButton extends StatelessWidget {
  const _InboxTabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? context.colors.textPrimary
                        : context.colors.textMuted,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints:
                        const BoxConstraints(minWidth: 15, minHeight: 15),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: context.colors.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: TextStyle(
                        color: context.colors.onAccent,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.item,
    required this.instanceBase,
    required this.onTap,
    required this.onUser,
    this.onLongPress,
    this.selected = false,
  });

  final NotificationItem item;
  final String instanceBase;
  final VoidCallback onTap;
  final VoidCallback onUser;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = item.commentView;
    final creator = view.creator;
    final action = item.isMention ? 'mentioned you' : 'replied to your comment';

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        color: selected
            ? context.colors.accent.withValues(alpha: 0.14)
            : item.isRead
                ? Colors.transparent
                : context.colors.accent.withValues(alpha: 0.05),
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
                      GestureDetector(
                        onTap: onUser,
                        child: UserAvatar(
                          name: creator.name,
                          imageUrl: creator.avatar,
                          size: 34,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: creator.displayNameOrName,
                                    style: TextStyle(
                                      color: context.colors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' $action',
                                    style: TextStyle(
                                      color: context.colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'c/${view.community.name} · ${RelativeTime.short(view.comment.published)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: context.colors.accent,
                        )
                      else if (!item.isRead)
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: context.colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: deletionNotice(
                              l,
                              removed: view.comment.isRemoved,
                              deleted: view.comment.isDeleted,
                            ) !=
                            null
                        ? Text(
                            deletionNotice(
                              l,
                              removed: view.comment.isRemoved,
                              deleted: view.comment.isDeleted,
                            )!,
                            style: TextStyle(
                              color: context.colors.textFaint,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          )
                        : MarkdownView(
                            data: view.comment.content,
                            instanceBase: instanceBase,
                            compact: true,
                            selectable: true,
                          ),
                  ),
                  const SizedBox(height: 9),
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: Row(
                      children: [
                        Icon(
                          Icons.article_outlined,
                          size: 13,
                          color: context.colors.accent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            view.post.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 17,
                          color: context.colors.textFaint,
                        ),
                      ],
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

class _SignedOutView extends StatelessWidget {
  const _SignedOutView({required this.host, required this.onSignIn});

  final String host;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: context.colors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.border),
              ),
              child: Icon(
                Icons.inbox_outlined,
                size: 30,
                color: context.colors.accent,
              ),
            ),
            SizedBox(height: 18),
            Text(
              l.inboxOn(host),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: 8),
            Text(
              l.inboxSignInBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.textMuted, fontSize: 12),
            ),
            SizedBox(height: 20),
            FilledButton(
              onPressed: onSignIn,
              child: Text(l.signIn),
            ),
          ],
        ),
      ),
    );
  }
}
