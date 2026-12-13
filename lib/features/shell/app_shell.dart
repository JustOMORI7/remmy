import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import '../../core/notifications/notification_service.dart';
import '../../core/updates/update_checker.dart';
import '../../core/updates/update_dialog.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../auth/login_screen.dart';
import '../communities/communities_controller.dart';
import '../chat/chat_screen.dart';
import '../create/create_post_screen.dart';
import '../discover/discover_screen.dart';
import '../home/home_screen.dart';
import '../inbox/inbox_screen.dart';
import 'app_bottom_navigation.dart';
import 'app_drawer.dart';
import 'connectivity_controller.dart';
import 'session_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final SessionController _session;
  late final ConnectivityController _connectivity;
  int _index = 0;
  bool _showingExpiredDialog = false;
  StreamSubscription<String>? _notificationTaps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = context.read<SessionController>();
    _index = context.read<SettingsController>().readLastTab();
    _session.addListener(_onSessionChanged);
    _connectivity = context.read<ConnectivityController>();
    _connectivity.start();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeAutoCheckUpdates(),
    );
    _notificationTaps =
        NotificationService.instance.taps.listen(_onNotificationTap);
    final pending = NotificationService.instance.takePendingPayload();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _onNotificationTap(pending),
      );
    }
  }

  Future<void> _maybeAutoCheckUpdates() async {
    final settings = context.read<SettingsController>();
    if (!settings.autoCheckUpdates) return;
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt('updates.lastCheckAt') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - last < const Duration(hours: 24).inMilliseconds) return;
    await prefs.setInt('updates.lastCheckAt', now);
    if (!mounted) return;
    final info = await context.read<UpdateChecker>().checkLatest();
    if (!mounted || info == null) return;
    if (prefs.getString('updates.dismissedVersion') == info.version) return;
    await showUpdateDialog(
      context,
      info,
      onLater: () => prefs.setString('updates.dismissedVersion', info.version),
    );
  }

  void _onNotificationTap(String payload) {
    if (!mounted) return;
    if (payload == 'chat') {
      _selectTab(3);
    } else if (payload == 'inbox') {
      _selectTab(4);
    }
  }

  @override
  void dispose() {
    _notificationTaps?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _session.refreshUnreadCounts();
      if (_session.isAuthenticated) {
        context.read<CommunitiesController>().refreshJoinedQuietly();
      }
    }
  }

  void _onSessionChanged() {
    if (!mounted || !_session.consumeSessionExpired()) return;
    if (_showingExpiredDialog) return;
    _showingExpiredDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final l = AppLocalizations.of(context);
      if (!mounted) return;
      final shouldSignIn = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.sessionExpired),
          content: Text(
            l.sessionExpiredBody,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l.notNowDlg),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l.signIn),
            ),
          ],
        ),
      );
      _showingExpiredDialog = false;
      if (shouldSignIn == true && mounted) {
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    });
  }

  void _openSearch() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const DiscoverScreen(
          showBackButton: true,
          autofocusSearch: true,
        ),
      ),
    );
  }

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    context.read<SettingsController>().writeLastTab(index);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final connectivity = context.watch<ConnectivityController>();

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _index != 0) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: AppDrawer(
            session: session,
            onSelectTab: _selectTab,
            selectedTabIndex: _index),
        body: Stack(
          children: [
            IndexedStack(
              index: _index,
              children: [
                HomeScreen(
                  onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
                  onOpenSearch: _openSearch,
                ),
                const DiscoverScreen(),
                const CreatePostScreen(),
                const ChatScreen(),
                const InboxScreen(),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: connectivity.offline ? 0 : 1,
                    end: connectivity.offline ? 1 : 0,
                  ),
                  duration: Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  builder: (context, t, child) => Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, (1 - t) * 12),
                      child: child,
                    ),
                  ),
                  child: _OfflineBanner(),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: context.watch<SettingsController>().isMaterialTheme
            ? NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _selectTab,
                destinations: [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: l.home,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.travel_explore_outlined),
                    selectedIcon: Icon(Icons.travel_explore_rounded),
                    label: l.discover,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.add_box_outlined),
                    selectedIcon: Icon(Icons.add_box_rounded),
                    label: l.create,
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: session.unread.privateMessages > 0,
                      label: Text(
                        session.unread.privateMessages > 99
                            ? '99+'
                            : '${session.unread.privateMessages}',
                      ),
                      child: Icon(Icons.chat_bubble_outline_rounded),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: session.unread.privateMessages > 0,
                      label: Text(
                        session.unread.privateMessages > 99
                            ? '99+'
                            : '${session.unread.privateMessages}',
                      ),
                      child: Icon(Icons.chat_bubble_rounded),
                    ),
                    label: l.chat,
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: session.unread.inboxTotal > 0,
                      label: Text(
                        session.unread.inboxTotal > 99
                            ? '99+'
                            : '${session.unread.inboxTotal}',
                      ),
                      child: Icon(Icons.inbox_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: session.unread.inboxTotal > 0,
                      label: Text(
                        session.unread.inboxTotal > 99
                            ? '99+'
                            : '${session.unread.inboxTotal}',
                      ),
                      child: Icon(Icons.inbox_rounded),
                    ),
                    label: l.inbox,
                  ),
                ],
              )
            : AppBottomNavigation(
                selectedIndex: _index,
                onSelected: _selectTab,
                destinations: [
                  ShellDestination(
                    label: l.home,
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                  ),
                  ShellDestination(
                    label: l.discover,
                    icon: Icons.travel_explore_outlined,
                    selectedIcon: Icons.travel_explore_rounded,
                  ),
                  ShellDestination(
                    label: l.create,
                    icon: Icons.add_box_outlined,
                    selectedIcon: Icons.add_box_rounded,
                  ),
                  ShellDestination(
                    label: l.chat,
                    icon: Icons.chat_bubble_outline_rounded,
                    selectedIcon: Icons.chat_bubble_rounded,
                    badgeCount: session.unread.privateMessages,
                  ),
                  ShellDestination(
                    label: l.inbox,
                    icon: Icons.inbox_outlined,
                    selectedIcon: Icons.inbox_rounded,
                    badgeCount: session.unread.inboxTotal,
                  ),
                ],
              ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: context.colors.surfaceHigh,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.colors.borderStrong),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55000000),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 15,
              color: context.colors.textSecondary,
            ),
            SizedBox(width: 7),
            Text(
              l.noInternet,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
