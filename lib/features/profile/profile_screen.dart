import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/relative_time.dart';
import '../../data/models/site.dart';
import '../../widgets/avatars.dart';
import '../../widgets/expandable_markdown.dart';
import '../../widgets/post_media.dart';
import '../auth/login_screen.dart';
import '../saved/saved_posts_screen.dart';
import 'edit_profile_screen.dart';
import 'user_profile_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/account_switcher.dart';
import '../shell/session_controller.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await context.read<SessionController>().refreshProfile();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _signIn() async {
    final session = context.read<SessionController>();
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
    if (!mounted || signedIn != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Signed in as ${session.myUser?.person.name ?? 'your account'}',
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.signOutQuestion),
        content: Text(l.signOutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.signOut),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<SessionController>().logout();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.signedOut)),
    );
  }

  void _openPublicProfile() {
    final user = context.read<SessionController>().myUser;
    if (user == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(person: user.person),
      ),
    );
  }

  void _openSaved() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => SavedPostsScreen()),
    );
  }

  void _openAccounts() => showAccountSwitcher(context);

  void _openSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final user = session.myUser;

    return Scaffold(
      appBar: DetailAppBar(
        title: l.profile,
        session: session,
        actions: [
          IconButton(
            tooltip: l.profileRefresh,
            onPressed: _refreshing ? null : _refresh,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 21),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: context.colors.accent,
          backgroundColor: context.colors.surface,
          onRefresh: _refresh,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              if (session.profileError != null) ...[
                _InlineError(
                  message: session.profileError!,
                  onRetry: _refresh,
                ),
                SizedBox(height: 14),
              ],
              if (user == null)
                _AnonymousCard(
                  host: session.instanceHost,
                  onSignIn: _signIn,
                )
              else
                _ProfileCard(user: user, session: session),
              SizedBox(height: 22),
              _MenuSection(
                children: [
                  if (user != null)
                    _MenuItem(
                      icon: Icons.edit_outlined,
                      title: l.editProfile,
                      subtitle: 'u/${user.person.name}',
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      ),
                    ),
                  if (user != null)
                    _MenuItem(
                      icon: Icons.account_circle_outlined,
                      title: l.profileViewPublic,
                      subtitle: l.profileViewPublicSubtitle,
                      onTap: _openPublicProfile,
                    ),
                  _MenuItem(
                    icon: Icons.bookmark_border_rounded,
                    title: l.savedPosts,
                    subtitle: l.profileSavedSubtitle,
                    onTap: _openSaved,
                  ),
                  _MenuItem(
                    icon: Icons.settings_outlined,
                    title: l.settings,
                    subtitle: l.profileInstancePrivacy,
                    onTap: _openSettings,
                  ),
                  _MenuItem(
                    icon: Icons.switch_account_rounded,
                    title: l.accounts,
                    subtitle: session.accounts.isEmpty
                        ? l.noInstanceConnected
                        : session.accounts.map((a) => a.label).join(' · '),
                    onTap: _openAccounts,
                  ),
                  _MenuItem(
                    icon: Icons.swap_horiz_rounded,
                    title: l.switchInstance,
                    subtitle: session.instanceUrl ?? l.noInstanceConnected,
                    onTap: _openSettings,
                  ),
                ],
              ),
              SizedBox(height: 16),
              _MenuSection(
                children: [
                  if (user != null)
                    _MenuItem(
                      icon: Icons.logout_rounded,
                      title: l.signOut,
                      subtitle: l.removeTokenSubtitle,
                      destructive: true,
                      onTap: _signOut,
                    )
                  else
                    _MenuItem(
                      icon: Icons.login_rounded,
                      title: l.signIn,
                      subtitle:
                          'Vote, comment and follow on ${session.instanceHost}',
                      onTap: _signIn,
                    ),
                ],
              ),
              const SizedBox(height: 26),
              const _PrivacyNote(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user, required this.session});

  final MyUser user;
  final SessionController session;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final person = user.person;
    final joined = person.published;
    final site = session.site;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.colors.border),
      ),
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
                    size: 58,
                    showBorder: true,
                  ),
                ),
              ),
              SizedBox(width: 14),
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
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'u/${person.name}@${person.instanceLabel.isEmpty ? session.instanceHost : person.instanceLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    if (joined != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Joined ${RelativeTime.longLocalized(l, joined)}',
                        style: TextStyle(
                          color: context.colors.textFaint,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (user.isAdmin)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: context.colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: context.colors.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'ADMIN',
                    style: TextStyle(
                      color: context.colors.accent,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          if ((person.bio ?? '').trim().isNotEmpty) ...[
            SizedBox(height: 14),
            ExpandablePlainText(
              text: person.bio!.trim(),
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
          SizedBox(height: 16),
          Divider(height: 1),
          SizedBox(height: 14),
          Row(
            children: [
              _ProfileStat(
                value: RelativeTime.compactCount(
                  user.personView.counts.postCount,
                ),
                label: l.postsCountLabel,
              ),
              SizedBox(width: 26),
              _ProfileStat(
                value: RelativeTime.compactCount(
                  user.personView.counts.commentCount,
                ),
                label: l.commentCountLabel,
              ),
              const Spacer(),
              if (site != null)
                Text(
                  site.name,
                  style: TextStyle(
                    color: context.colors.textFaint,
                    fontSize: 10.5,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});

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
            fontSize: 16,
            fontWeight: FontWeight.w800,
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

class _AnonymousCard extends StatelessWidget {
  const _AnonymousCard({required this.host, required this.onSignIn});

  final String host;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.colors.surfaceRaised,
                  border: Border.all(color: context.colors.borderStrong),
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: context.colors.textMuted,
                  size: 26,
                ),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.browsingAnonymously,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      host,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            l.signInPromptProfile,
            style: TextStyle(
              color: context.colors.textSecondary,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          SizedBox(height: 16),
          FilledButton(
            onPressed: onSignIn,
            child: Text(l.signIn),
          ),
        ],
      ),
    );
  }
}

class _MenuSection extends StatelessWidget {
  const _MenuSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1)
              const Padding(
                padding: EdgeInsets.only(left: 52),
                child: Divider(height: 1),
              ),
          ],
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color =
        destructive ? const Color(0xFFFF8A8A) : context.colors.textSecondary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: destructive
                          ? const Color(0xFFFF8A8A)
                          : context.colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color(0x22FF7A7A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0x55FF7A7A)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: Color(0xFFFF9B9B),
          ),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Color(0xFFFFC1C1),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(l.retryAction),
          ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.shield_outlined, size: 15, color: context.colors.textFaint),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'remmy stores only your session token, in Android secure storage. '
            'Passwords are never saved, and sensitive content is hidden by '
            'default (change it in Settings → Content).',
            style: TextStyle(
              color: context.colors.textFaint,
              fontSize: 10.5,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
