import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/messaging.dart';
import '../../data/models/person.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/state_views.dart';
import '../profile/user_profile_screen.dart';
import '../shell/session_controller.dart';
import 'chat_controller.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.person});

  final Person person;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen>
    with WidgetsBindingObserver {
  late final ConversationController _controller;
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  Timer? _pollTimer;
  PrivateMessageView? _replyTo;
  PrivateMessageView? _editing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = ConversationController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
      person: widget.person,
    );
    _loadInitial();
    _startPolling();
  }

  Future<void> _loadInitial() async {
    await _controller.load();
    _scrollToBottomSoon(force: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _controller.dispose();
    _composer.dispose();
    _composerFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _pollNow();
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _pollNow());
  }

  Future<void> _pollNow() async {
    if (!mounted) return;
    final hasNew = await _controller.silentRefresh();
    if (hasNew && mounted) {
      _scrollToBottomSoon();
    }
  }

  void _scrollToBottomSoon({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final nearBottom =
          _scroll.position.maxScrollExtent - _scroll.position.pixels < 140;
      if (!force && !nearBottom) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  void _openFriendProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: widget.person),
      ),
    );
  }

  void _startReply(PrivateMessageView item) {
    hapticTap(context);
    setState(() {
      _editing = null;
      _replyTo = item;
    });
    _composerFocus.requestFocus();
  }

  void _startEdit(PrivateMessageView item) {
    setState(() {
      _replyTo = null;
      _editing = item;
      _composer.text = item.message.content;
      _composer.selection = TextSelection.collapsed(
        offset: _composer.text.length,
      );
    });
    _composerFocus.requestFocus();
  }

  void _cancelComposerMode() {
    setState(() {
      _replyTo = null;
      if (_editing != null) {
        _editing = null;
        _composer.clear();
      }
    });
  }

  Future<void> _deleteMessage(PrivateMessageView item) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteAction),
        content: Text(l.deletePrivateMessageQuestion),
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
      await _controller.deleteMessage(item.message.id);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    }
  }

  Future<void> _showMessageActions(PrivateMessageView item, bool mine) async {
    final l = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: Text(l.replyAction),
              onTap: () {
                Navigator.pop(sheetContext);
                _startReply(item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(l.copyAction),
              onTap: () {
                Clipboard.setData(ClipboardData(text: item.message.content));
                Navigator.pop(sheetContext);
              },
            ),
            if (mine) ...[
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l.editAction),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _startEdit(item);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline, color: context.colors.nsfw),
                title: Text(
                  l.deleteAction,
                  style: TextStyle(color: context.colors.nsfw),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _deleteMessage(item);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatReplyPayload(PrivateMessageView reply, String text) {
    final snippet = plainTextPreview(reply.message.content, maxLength: 140)
        .replaceAll('\n', ' ')
        .trim();
    final quote = snippet.isEmpty ? '...' : snippet;
    return '> **@${reply.creator.name}**: $quote\n\n$text';
  }

  Future<void> _send() async {
    final rawText = _composer.text.trim();
    if (rawText.isEmpty || _controller.sending) return;
    if (!context.read<SessionController>().isAuthenticated) return;
    final editing = _editing;
    final replyTo = _replyTo;
    _composer.clear();
    setState(() {
      _editing = null;
      _replyTo = null;
    });
    try {
      if (editing != null) {
        await _controller.editMessage(editing.message.id, rawText);
      } else {
        final payload =
            replyTo != null ? _formatReplyPayload(replyTo, rawText) : rawText;
        await _controller.send(payload);
        _scrollToBottomSoon(force: true);
      }
    } on Object catch (error) {
      _composer.text = rawText;
      if (mounted) {
        setState(() {
          _editing = editing;
          _replyTo = replyTo;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(friendlyLocalized(AppLocalizations.of(context), error)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: _openFriendProfile,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UserAvatar(
                  name: widget.person.name,
                  imageUrl: widget.person.avatar,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.person.displayNameOrName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '@${widget.person.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: l.profileViewPublic,
            onPressed: _openFriendProfile,
            icon: const Icon(Icons.person_outline_rounded, size: 21),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _buildMessages(session),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => _buildComposer(session),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(SessionController session) {
    final l = AppLocalizations.of(context);
    if (_controller.loading && _controller.messages.isEmpty) {
      return LoadingView(message: l.loadingConversation);
    }
    if (_controller.error != null && _controller.messages.isEmpty) {
      return ErrorView(
        message:
            friendlyLocalized(AppLocalizations.of(context), _controller.error!),
        onRetry: _controller.load,
      );
    }
    if (_controller.messages.isEmpty) {
      return EmptyView(
        icon: Icons.chat_bubble_outline_rounded,
        title: l.noMessagesYet,
        message: l.sendFirstMessage(widget.person.name),
      );
    }

    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _controller.refresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView.builder(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
            itemCount: _controller.messages.length,
            itemBuilder: (context, index) {
              final item = _controller.messages[index];
              final mine = item.creator.id == _controller.myId;
              final previous =
                  index == 0 ? null : _controller.messages[index - 1];
              final sameSender =
                  previous != null && previous.creator.id == item.creator.id;
              return _MessageBubble(
                item: item,
                mine: mine,
                showAvatar: !mine && !sameSender,
                instanceBase: session.instanceUrl ?? '',
                person: widget.person,
                onReply: () => _startReply(item),
                onLongPress: () => _showMessageActions(item, mine),
              );
            },
          ),
        ),
      ),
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
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyTo != null || _editing != null)
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 8, 8, 6),
                      decoration: BoxDecoration(
                        color: context.colors.surfaceRaised,
                        border: Border(
                          bottom: BorderSide(color: context.colors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _editing != null
                                ? Icons.edit_outlined
                                : Icons.reply_rounded,
                            size: 16,
                            color: context.colors.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _editing != null
                                      ? l.editAction
                                      : '${l.replyAction}: ${_replyTo!.creator.displayNameOrName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.colors.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  plainTextPreview(
                                    (_editing ?? _replyTo)!.message.content,
                                    maxLength: 80,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.colors.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _cancelComposerMode,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _composer,
                            focusNode: _composerFocus,
                            minLines: 1,
                            maxLines: 5,
                            textCapitalization: TextCapitalization.sentences,
                            keyboardType: TextInputType.multiline,
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontSize: 13.5,
                            ),
                            decoration: InputDecoration(
                              hintText: l.writePrivateMessage,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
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
                            onPressed: _controller.sending ? null : _send,
                            style: FilledButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(42, 42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: _controller.sending
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  l.signInSendMessages,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: context.colors.textMuted, fontSize: 12),
                ),
              ),
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    required this.item,
    required this.mine,
    required this.showAvatar,
    required this.instanceBase,
    required this.person,
    required this.onReply,
    required this.onLongPress,
  });

  final PrivateMessageView item;
  final bool mine;
  final bool showAvatar;
  final String instanceBase;
  final Person person;
  final VoidCallback onReply;
  final VoidCallback onLongPress;

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  static const double _replyTriggerDx = 54;
  static const double _maxDragDx = 76;

  double _dragDx = 0;
  bool _triggered = false;

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    final next = (_dragDx + details.delta.dx).clamp(0.0, _maxDragDx);
    if (next >= _replyTriggerDx && !_triggered) {
      _triggered = true;
      hapticTap(context);
    }
    setState(() => _dragDx = next);
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_triggered || _dragDx >= _replyTriggerDx) {
      widget.onReply();
    }
    _triggered = false;
    setState(() => _dragDx = 0);
  }

  void _onHorizontalDragCancel() {
    _triggered = false;
    setState(() => _dragDx = 0);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final mine = widget.mine;
    final showAvatar = widget.showAvatar;
    final time = RelativeTime.short(item.message.published);
    final bubble = GestureDetector(
      onLongPress: widget.onLongPress,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.74,
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: mine
              ? context.colors.accent.withValues(alpha: 0.16)
              : context.colors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(mine ? 15 : 4),
            bottomRight: Radius.circular(mine ? 4 : 15),
          ),
          border: Border.all(
            color: mine
                ? context.colors.accent.withValues(alpha: 0.38)
                : context.colors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            MarkdownView(
              data: item.message.content,
              instanceBase: widget.instanceBase,
              compact: true,
            ),
            const SizedBox(height: 3),
            Text(
              time,
              style: TextStyle(
                color: context.colors.textFaint,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );

    final progress = (_dragDx / _replyTriggerDx).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onHorizontalDragCancel: _onHorizontalDragCancel,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_dragDx > 4)
            Positioned(
              left: 8,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.75 + 0.25 * progress,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: context.colors.accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.reply_rounded,
                      size: 16,
                      color: context.colors.accent,
                    ),
                  ),
                ),
              ),
            ),
          AnimatedContainer(
            duration: _dragDx == 0
                ? const Duration(milliseconds: 160)
                : Duration.zero,
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_dragDx, 0, 0),
            padding: EdgeInsets.only(bottom: 8, top: showAvatar ? 6 : 0),
            child: Row(
              mainAxisAlignment:
                  mine ? MainAxisAlignment.end : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!mine)
                  SizedBox(
                    width: 28,
                    child: showAvatar
                        ? Center(
                            child: UserAvatar(
                              name: widget.person.name,
                              imageUrl: widget.person.avatar,
                              size: 26,
                            ),
                          )
                        : null,
                  ),
                if (!mine) const SizedBox(width: 6),
                Flexible(child: bubble),
                if (mine) const SizedBox(width: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
