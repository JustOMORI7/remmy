import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/relative_time.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../discover/discover_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/user_profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';
import 'chat_controller.dart';
import 'conversation_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with AutomaticKeepAliveClientMixin<ChatScreen>, WidgetsBindingObserver {
  late final ChatController _controller;
  final ScrollController _scroll = ScrollController();
  bool _started = false;
  Timer? _pollTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = ChatController(
      repository: context.read<LemmyRepository>(),
      session: context.read<SessionController>(),
    );
    _scroll.addListener(_onScroll);
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      if (_started && context.read<SessionController>().isAuthenticated) {
        _controller.refresh(silent: true);
      }
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || !_started) return;
      if (context.read<SessionController>().isAuthenticated) {
        _controller.refresh(silent: true);
      }
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 500) {
      _controller.loadMore();
    }
  }

  Future<void> _signIn() async {
    final session = context.read<SessionController>();
    final allowed = await requireAuthentication(
      context,
      session,
      action: 'use private messages',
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

  void _findPeople() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const DiscoverScreen(
          showBackButton: true,
          autofocusSearch: true,
        ),
      ),
    );
  }

  Future<void> _openConversation(ConversationSummary conversation) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ConversationScreen(person: conversation.person),
      ),
    );
    if (mounted) _controller.refresh(silent: true);
  }

  void _openUserProfile(ConversationSummary conversation) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: conversation.person),
      ),
    );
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
      appBar: RemmyAppBar(
        title: Text(
          l.chat,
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
              tooltip: l.chatFindToMessage,
              onPressed: _findPeople,
              icon: const Icon(Icons.person_search_outlined, size: 21),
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
            ? _buildChat(session)
            : _SignedOutChat(host: session.instanceHost, onSignIn: _signIn),
      ),
    );
  }

  Widget _buildChat(SessionController session) {
    final l = AppLocalizations.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 760),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (_controller.loading && _controller.conversations.isEmpty) {
              return LoadingView(message: l.loadingMessages);
            }
            if (_controller.error != null &&
                _controller.conversations.isEmpty) {
              return ErrorView(
                message: friendlyLocalized(
                    AppLocalizations.of(context), _controller.error!),
                onRetry: _controller.load,
              );
            }
            final conversations = _controller.conversations;
            if (conversations.isEmpty) {
              return EmptyView(
                icon: Icons.chat_bubble_outline_rounded,
                title: l.noMessagesYet,
                message: l.chatEmptyBody,
                action: OutlinedButton(
                  onPressed: _findPeople,
                  child: Text(l.chatFindSomeone),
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
                itemCount: conversations.length + 1,
                itemBuilder: (context, index) {
                  if (index == conversations.length) {
                    if (_controller.loadingMore) {
                      return const ListFooterLoading();
                    }
                    if (_controller.loadMoreError != null) {
                      return LoadMoreError(
                        message: friendlyLocalized(
                          AppLocalizations.of(context),
                          _controller.loadMoreError!,
                        ),
                        onRetry: _controller.loadMore,
                      );
                    }
                    return const SizedBox(height: 24);
                  }
                  final conversation = conversations[index];
                  return _ConversationTile(
                    conversation: conversation,
                    myId: _controller.myId,
                    onTap: () => _openConversation(conversation),
                    onOpenProfile: () => _openUserProfile(conversation),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.myId,
    required this.onTap,
    required this.onOpenProfile,
  });

  final ConversationSummary conversation;
  final int myId;
  final VoidCallback onTap;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final person = conversation.person;
    final latest = conversation.latest;
    final mine = latest.message.creatorId == myId;
    final preview = plainTextPreview(latest.message.content, maxLength: 90);
    final unread = conversation.unreadCount;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: unread > 0
            ? context.colors.accent.withValues(alpha: 0.045)
            : Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  InkWell(
                    onTap: onOpenProfile,
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        UserAvatar(
                          name: person.name,
                          imageUrl: person.avatar,
                          size: 44,
                        ),
                        if (unread > 0)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: context.colors.accent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: context.colors.background,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                person.displayNameOrName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: unread > 0
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              RelativeTime.short(latest.message.published),
                              style: TextStyle(
                                color: context.colors.textFaint,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${mine ? '${l.youLabel}: ' : ''}$preview',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: unread > 0
                                ? context.colors.textSecondary
                                : context.colors.textMuted,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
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

class _SignedOutChat extends StatelessWidget {
  const _SignedOutChat({required this.host, required this.onSignIn});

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
                Icons.forum_outlined,
                size: 30,
                color: context.colors.accent,
              ),
            ),
            SizedBox(height: 18),
            Text(
              l.privateMessagesOn(host),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: 8),
            Text(
              l.chatSignInBody,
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
