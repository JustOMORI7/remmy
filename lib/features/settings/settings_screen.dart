import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/enum_labels.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_exception.dart';
import '../../core/config/instances.dart';
import '../../core/settings/app_settings.dart';
import '../../core/notifications/notification_controller.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/updates/update_checker.dart';
import '../../core/updates/update_dialog.dart';
import '../../core/utils/app_version.dart';
import '../../core/utils/instance_url.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../core/utils/relative_time.dart';
import '../../widgets/avatars.dart';
import 'blacklisted_communities_screen.dart';
import '../communities/communities_controller.dart';
import '../auth/login_screen.dart';
import '../profile/profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _signIn() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
  }

  Future<void> _signOut() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.signOutQuestion),
        content: Text(
          l.signOutBody,
        ),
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

  Future<void> _switchInstance() async {
    final l = AppLocalizations.of(context);
    final session = context.read<SessionController>();
    final site = await showDialog<bool>(
      context: context,
      builder: (_) => _SwitchInstanceDialog(session: session),
    );
    if (site == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l.connectedToSignIn(session.instanceHost),
          ),
        ),
      );
    }
  }

  void _openPage(Widget page) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => page),
    );
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    final user = session.myUser;
    final site = session.site;

    return Scaffold(
      appBar: DetailAppBar(
        title: l.settings,
        session: session,
        onProfile: _openProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _SectionTitle(l.account),
                _Card(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: user == null ? _signIn : null,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              if (user == null)
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: context.colors.surfaceRaised,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: context.colors.borderStrong,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.person_outline_rounded,
                                    color: context.colors.textMuted,
                                    size: 22,
                                  ),
                                )
                              else
                                UserAvatar(
                                  name: user.person.name,
                                  imageUrl: user.person.avatar,
                                  size: 44,
                                ),
                              SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user?.person.displayNameOrName ??
                                          l.browsingAnonymously,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.colors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      user == null
                                          ? l.tapToSignIn
                                          : 'u/${user.person.name}@${session.instanceHost}',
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
                              if (user == null)
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 19,
                                  color: context.colors.textFaint,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (user != null) ...[
                      Divider(height: 1),
                      _SettingRow(
                        icon: Icons.logout_rounded,
                        title: l.signOut,
                        subtitle: l.removeTokenSubtitle,
                        destructive: true,
                        onTap: _signOut,
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 18),
                _SectionTitle(l.instance),
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.dns_outlined,
                      title: session.instanceHost.isEmpty
                          ? l.noInstance
                          : session.instanceHost,
                      subtitle: site == null
                          ? l.notConnected
                          : '${site.name} · Lemmy ${site.version.isEmpty ? 'v3' : site.version}',
                      trailing: site == null
                          ? null
                          : Text(
                              l.usersCount(
                                  RelativeTime.compactCount(site.counts.users)),
                              style: TextStyle(
                                color: context.colors.textFaint,
                                fontSize: 10,
                              ),
                            ),
                      onTap: () => _openInstanceSite(context, session),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.swap_horiz_rounded,
                      title: l.switchInstance,
                      subtitle: l.switchInstanceClearsBody,
                      onTap: _switchInstance,
                    ),
                  ],
                ),
                SizedBox(height: 18),
                _SectionTitle(l.preferences),
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.palette_outlined,
                      title: l.appearance,
                      subtitle:
                          '${themeLabel(l, settings.themeId)} \u00b7 ${accentLabel(l, settings.accent)} \u00b7 ${l.percentText('${(settings.fontScale * 100).round()}')}',
                      onTap: () => _openPage(
                        _AppearanceSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.dynamic_feed_outlined,
                      title: l.feedAndContent,
                      subtitle:
                          '${listingTypeLabel(l, settings.defaultListing)} \u00b7 ${postSortLabel(l, settings.defaultPostSort)} \u00b7 ${l.sensitiveContentLabel}: ${nsfwModeLabel(l, settings.nsfwMode)}',
                      onTap: () => _openPage(
                        _FeedSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.swipe_rounded,
                      title: l.gestures,
                      subtitle: settings.swipeEnabled
                          ? 'Right ${swipeActionLabel(l, settings.postSwipeRight)} \u00b7 Left ${swipeActionLabel(l, settings.postSwipeLeft)}'
                          : l.off,
                      onTap: () => _openPage(
                        _GesturesSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.notifications_active_outlined,
                      title: l.notifications,
                      subtitle: settings.notificationsEnabled
                          ? l.everyInterval(
                              l.minutesShort('${settings.pollMinutes}'))
                          : l.off,
                      onTap: () => _openPage(
                        _NotificationsSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.folder_outlined,
                      title: l.dataAndPrivacy,
                      subtitle:
                          'Gallery/Pictures/${settings.downloadFolder} \u00b7 cache \u00b7 reset',
                      onTap: () => _openPage(
                        _DataSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.info_outline_rounded,
                      title: l.about,
                      subtitle: _appVersionLabel(context),
                      onTap: () => _openPage(
                        _AboutSettingsPage(
                          session: session,
                          onOpenProfile: _openProfile,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24),
                Text(
                  l.footerNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.colors.textFaint,
                    fontSize: 10,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _editDownloadFolder(
    BuildContext context, SettingsController settings) async {
  final l = AppLocalizations.of(context);
  final controller = TextEditingController(text: settings.downloadFolder);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.downloadFolder),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.downloadFolderBody,
            style: TextStyle(fontSize: 12, height: 1.45),
          ),
          SizedBox(height: 12),
          TextField(
            controller: controller,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l.folderName,
              hintText: 'remmy',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(l.save),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result != null) await settings.setDownloadFolder(result);
}

String _appVersionOf(BuildContext context) => currentAppVersion;

String _appVersionLabel(BuildContext context) =>
    'remmy ${_appVersionOf(context)}';

String _languageNameFor(AppLocalizations l, String code) => switch (code) {
      'en' => 'English',
      'fr' => 'Français',
      'de' => 'Deutsch',
      'ja' => '\u65e5\u672c\u8a9e',
      'tr' => 'Türkçe',
      _ => l.systemDefault,
    };

Future<void> _pickTheme(
    BuildContext context, SettingsController settings) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    builder: (context) => _ThemeSheet(settings: settings),
  );
}

Future<void> _pickAccent(
    BuildContext context, SettingsController settings) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.colors.surface,
    builder: (context) => _AccentSheet(settings: settings),
  );
}

Future<void> _pickNsfw(BuildContext context, SettingsController settings) {
  final l = AppLocalizations.of(context);
  return _pickOption<NsfwMode>(
    context,
    title: l.sensitiveContent,
    values: NsfwMode.values,
    selected: settings.nsfwMode,
    label: (value) => nsfwModeLabel(l, value),
    subtitle: (value) => nsfwModeDescription(l, value),
    onSelected: settings.setNsfwMode,
  );
}

Future<void> _pickFeedImages(
    BuildContext context, SettingsController settings) {
  final l = AppLocalizations.of(context);
  return _pickOption<FeedImageMode>(
    context,
    title: l.loadFeedImages,
    values: FeedImageMode.values,
    selected: settings.feedImageMode,
    label: (value) => feedImageModeLabel(l, value),
    subtitle: (value) => feedImageModeDescription(l, value),
    onSelected: settings.setFeedImageMode,
  );
}

Future<void> _pickListing(BuildContext context, SettingsController settings) {
  final l = AppLocalizations.of(context);
  return _pickOption<PostListingType>(
    context,
    title: l.feedDefaultsListing,
    values: PostListingType.values,
    selected: settings.defaultListing,
    label: (value) => value.label,
    onSelected: settings.setDefaultListing,
  );
}

Future<void> _pickPostSort(BuildContext context, SettingsController settings) {
  return _pickOption<PostSortType>(
    context,
    title: AppLocalizations.of(context).defaultPostSorting,
    values: PostSortType.values,
    selected: settings.defaultPostSort,
    label: (value) => postSortLabel(AppLocalizations.of(context), value),
    onSelected: settings.setDefaultPostSort,
  );
}

Future<void> _pickCommentSort(
    BuildContext context, SettingsController settings) {
  return _pickOption<CommentSortType>(
    context,
    title: AppLocalizations.of(context).defaultCommentSorting,
    values: CommentSortType.values,
    selected: settings.defaultCommentSort,
    label: (value) => commentSortLabel(AppLocalizations.of(context), value),
    onSelected: settings.setDefaultCommentSort,
  );
}

Future<void> _pickOption<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required T selected,
  required String Function(T) label,
  required Future<void> Function(T) onSelected,
  String Function(T)? subtitle,
}) async {
  final choice = await showModalBottomSheet<T>(
    context: context,
    backgroundColor: context.colors.surface,
    builder: (context) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final value in values)
                  ListTile(
                    title: Text(
                      label(value),
                      style: const TextStyle(fontSize: 14),
                    ),
                    subtitle: subtitle == null
                        ? null
                        : Text(
                            subtitle(value),
                            style: TextStyle(
                              color: context.colors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                    trailing: value == selected
                        ? Icon(
                            Icons.check_rounded,
                            color: context.colors.accent,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, value),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (choice != null) await onSelected(choice);
}

Future<void> _clearCaches(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  context.read<LemmyRepository>().clearCache();
  try {
    await DefaultCacheManager().emptyCache();
  } on Object {
    // Disk cache clearing is best effort.
  }
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  messenger.showSnackBar(
    SnackBar(content: Text(l.cachedDataCleared)),
  );
}

Future<void> _resetSettings(
    BuildContext context, SettingsController settings) async {
  final l = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.resetQuestion),
      content: Text(
        l.resetBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.resetText),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  await settings.reset();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l.settingsReset)),
  );
}

void _showPrivacy(BuildContext context) {
  final l = AppLocalizations.of(context);
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.privacy),
      content: Text('${l.privacyTokenBody}\n\n${l.privacyNetworkBody}'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    ),
  );
}

void _showAbout(BuildContext context) {
  final l = AppLocalizations.of(context);
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.about),
      content: Text(
        '${l.aboutBodyIntro}\n\n${l.builtWithBody}\n\n${l.sensitiveDefaultBody}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    ),
  );
}

Future<void> _openInstanceSite(
    BuildContext context, SessionController session) async {
  final l = AppLocalizations.of(context);
  final url = session.instanceUrl;
  if (url == null) return;
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  final messenger = ScaffoldMessenger.of(context);
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.couldNotOpenSite)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: context.colors.textFaint,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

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
      child: Column(children: children),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final titleColor =
        destructive ? const Color(0xFFFF8A8A) : context.colors.textPrimary;
    if (context.colors.isMaterialScheme) {
      return ListTile(
        onTap: onTap,
        leading: Icon(
          icon,
          color: destructive ? titleColor : context.colors.textSecondary,
        ),
        title: Text(
          title,
          style: TextStyle(color: titleColor, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: trailing ??
            (onTap != null
                ? Icon(
                    Icons.chevron_right_rounded,
                    color: context.colors.textFaint,
                  )
                : null),
      );
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: destructive
                    ? const Color(0xFFFF8A8A)
                    : context.colors.textSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                trailing!,
              ] else if (onTap != null) ...[
                const SizedBox(width: 10),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.colors.textFaint,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StaticBadge extends StatelessWidget {
  const _StaticBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: context.colors.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.colors.textMuted,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SwitchInstanceDialog extends StatefulWidget {
  const _SwitchInstanceDialog({required this.session});

  final SessionController session;

  @override
  State<_SwitchInstanceDialog> createState() => _SwitchInstanceDialogState();
}

class _SwitchInstanceDialogState extends State<_SwitchInstanceDialog> {
  late final TextEditingController _controller;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.session.instanceUrl ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _switch() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final normalized = InstanceUrl.normalize(_controller.text);
      if (normalized == widget.session.instanceUrl) {
        Navigator.pop(context, true);
        return;
      }
      await widget.session.switchInstance(normalized);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyLocalized(AppLocalizations.of(context), error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.switchInstance),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.switchInstanceBody,
            style: TextStyle(
              color: context.colors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          SizedBox(height: 14),
          TextField(
            controller: _controller,
            enabled: !_loading,
            keyboardType: TextInputType.url,
            autocorrect: false,
            onSubmitted: (_) => _switch(),
            decoration: InputDecoration(
              labelText: l.instanceAddress,
              hintText: 'https://lemmy.world',
              prefixIcon: Icon(Icons.public_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final instance in recommendedInstances.take(3))
                ActionChip(
                  label: Text(
                    instance.name,
                    style: TextStyle(fontSize: 10),
                  ),
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _controller.text = instance.url;
                          }),
                ),
            ],
          ),
          if (_error != null) ...[
            SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(
                color: Color(0xFFFF9B9B),
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _loading ? null : _switch,
          child: _loading
              ? SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(l.switchText),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    if (context.colors.isMaterialScheme) {
      return ListTile(
        leading: Icon(icon, color: context.colors.textSecondary),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: Switch(value: value, onChanged: onChanged),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.colors.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.colors.textMuted,
                    fontSize: 10.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.slider,
  });

  final IconData icon;
  final String title;
  final String value;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    if (context.colors.isMaterialScheme) {
      return ListTile(
        leading: Icon(icon, color: context.colors.textSecondary),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: context.colors.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        subtitle: slider,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: context.colors.textSecondary),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: context.colors.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          slider,
        ],
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.colors});

  final RemmyColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 24,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: colors.borderStrong),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: colors.accent,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet({required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final current = context.watch<SettingsController>().themeId;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.chooseTheme,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: l.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                _SheetGroupLabel(l.remmyThemes),
                for (final theme in RemmyThemeId.values.where(
                  (t) =>
                      t != RemmyThemeId.materialLight &&
                      t != RemmyThemeId.materialDark &&
                      t != RemmyThemeId.dynamicSystem,
                ))
                  _ThemeOption(
                    theme: theme,
                    colors: settings.previewColors(theme),
                    selected: theme == current,
                    onTap: () => settings.setTheme(theme),
                  ),
                _SheetGroupLabel(l.material3),
                for (final theme in [
                  RemmyThemeId.materialLight,
                  RemmyThemeId.materialDark,
                  RemmyThemeId.dynamicSystem,
                ])
                  _ThemeOption(
                    theme: theme,
                    colors: settings.previewColors(theme),
                    selected: theme == current,
                    onTap: () => settings.setTheme(theme),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetGroupLabel extends StatelessWidget {
  const _SheetGroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: context.colors.textFaint,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.theme,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final RemmyThemeId theme;
  final RemmyColors colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? palette.accent : palette.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 62,
                  height: 44,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 5,
                        width: 32,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: 5,
                        width: 44,
                        decoration: BoxDecoration(
                          color: palette.textSecondary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: 5,
                        width: 26,
                        decoration: BoxDecoration(
                          color: palette.surfaceRaised,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        themeLabel(l, theme),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        themeDescription(l, theme),
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: palette.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentSheet extends StatelessWidget {
  const _AccentSheet({required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final current = context.watch<SettingsController>().accent;
    final palette = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.accentColor,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: l.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 14,
              children: [
                for (final accent in RemmyAccent.values)
                  InkWell(
                    onTap: () => settings.setAccent(accent),
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 64,
                      child: Column(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: accent.color ?? palette.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: accent == current
                                    ? palette.textPrimary
                                    : palette.borderStrong,
                                width: accent == current ? 2 : 1,
                              ),
                            ),
                            child: accent == current
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 20,
                                    color: (accent.color ?? palette.accent)
                                                .computeLuminance() >
                                            0.55
                                        ? Colors.black
                                        : Colors.white,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            accentLabel(l, accent),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSettingsPage extends StatelessWidget {
  const _AppearanceSettingsPage(
      {required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: DetailAppBar(
        title: l.appearance,
        session: session,
        onProfile: onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.palette_outlined,
                      title: l.theme,
                      subtitle:
                          '${themeLabel(l, settings.themeId)} · ${themeDescription(l, settings.themeId)}',
                      trailing: _ThemeSwatch(colors: settings.colors),
                      onTap: () => _pickTheme(context, settings),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.color_lens_outlined,
                      title: l.accentColor,
                      subtitle: settings.accent == RemmyAccent.themeDefault
                          ? l.usesThemeAccent
                          : accentLabel(l, settings.accent),
                      trailing: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: settings.colors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: settings.colors.borderStrong,
                          ),
                        ),
                      ),
                      onTap: () => _pickAccent(context, settings),
                    ),
                    Divider(height: 1),
                    _SliderRow(
                      icon: Icons.format_size_rounded,
                      title: l.textSize,
                      value: '${(settings.fontScale * 100).round()}%',
                      slider: Slider(
                        value: settings.fontScale,
                        min: 0.85,
                        max: 1.35,
                        divisions: 10,
                        onChanged: settings.setFontScale,
                      ),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.view_agenda_outlined,
                      title: l.compactCards,
                      subtitle: l.compactCardsSubtitle,
                      value: settings.compactCards,
                      onChanged: settings.setCompactCards,
                    ),
                    Divider(height: 1),
                    _SliderRow(
                      icon: Icons.rounded_corner_rounded,
                      title: l.cardRoundness,
                      value: '${settings.cardRadius.round()} dp',
                      slider: Slider(
                        value: settings.cardRadius,
                        min: 0,
                        max: 24,
                        divisions: 12,
                        onChanged: settings.setCardRadius,
                      ),
                    ),
                    Divider(height: 1),
                    _SliderRow(
                      icon: Icons.vertical_distribute_rounded,
                      title: l.cardSpacing,
                      value: '${settings.cardSpacing.round()} dp',
                      slider: Slider(
                        value: settings.cardSpacing,
                        min: 0,
                        max: 14,
                        divisions: 7,
                        onChanged: settings.setCardSpacing,
                      ),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.account_circle_outlined,
                      title: l.communityAvatarsInFeed,
                      subtitle: l.showCommunityIconsOnCards,
                      value: settings.showAvatars,
                      onChanged: settings.setShowAvatars,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.notes_rounded,
                      title: l.textPreviewsInFeed,
                      subtitle: l.showBodyExcerpts,
                      value: settings.showBodyPreview,
                      onChanged: settings.setShowBodyPreview,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.ios_share_rounded,
                      title: l.shareButtonOnCards,
                      subtitle: l.showQuickCopyButton,
                      value: settings.showShareButton,
                      onChanged: settings.setShowShareButton,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.label_outline_rounded,
                      title: l.navBarLabels,
                      subtitle: l.showNavBarLabels,
                      value: settings.showNavLabels,
                      onChanged: settings.setShowNavLabels,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.history_rounded,
                      title: l.rememberTab,
                      subtitle: l.rememberTabSubtitle,
                      value: settings.rememberTab,
                      onChanged: settings.setRememberTab,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.vibration_rounded,
                      title: l.haptics,
                      subtitle: l.hapticsSubtitle,
                      value: settings.haptics,
                      onChanged: settings.setHaptics,
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.language_rounded,
                      title: l.language,
                      subtitle: settings.localeCode.isEmpty
                          ? l.systemLanguage
                          : _languageNameFor(l, settings.localeCode),
                      trailing: _StaticBadge(
                        label: settings.localeCode.isEmpty
                            ? 'AUTO'
                            : settings.localeCode.toUpperCase(),
                      ),
                      onTap: () => _pickOption<String>(
                        context,
                        title: l.language,
                        values: const ['', 'en', 'fr', 'de', 'ja', 'tr'],
                        selected: settings.localeCode,
                        label: (code) => _languageNameFor(l, code),
                        onSelected: settings.setLocaleCode,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedSettingsPage extends StatelessWidget {
  const _FeedSettingsPage({required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: DetailAppBar(
        title: l.feedAndContent,
        session: session,
        onProfile: onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.dynamic_feed_outlined,
                      title: l.feedDefaultsListing,
                      subtitle: l.defaultListingSubtitle,
                      trailing: _StaticBadge(
                          label: listingTypeLabel(l, settings.defaultListing)),
                      onTap: () => _pickListing(context, settings),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.block_rounded,
                      title: l.blacklistedCommunities,
                      subtitle: l.blacklistedCommunitiesSubtitle,
                      trailing: _StaticBadge(
                        label:
                            '${context.watch<CommunitiesController>().blacklistedCommunities.length}',
                      ),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const BlacklistedCommunitiesScreen(),
                        ),
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.sort_rounded,
                      title: l.postSorting,
                      subtitle: l.defaultSortFeeds,
                      trailing: _StaticBadge(
                          label: postSortLabel(l, settings.defaultPostSort)),
                      onTap: () => _pickPostSort(context, settings),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.forum_outlined,
                      title: l.commentSorting,
                      subtitle: l.defaultSortDiscussions,
                      trailing: _StaticBadge(
                          label:
                              commentSortLabel(l, settings.defaultCommentSort)),
                      onTap: () => _pickCommentSort(context, settings),
                    ),
                  ],
                ),
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.visibility_outlined,
                      title: l.sensitiveContent,
                      subtitle: nsfwModeDescription(l, settings.nsfwMode),
                      trailing: _StaticBadge(label: settings.nsfwMode.label),
                      onTap: () => _pickNsfw(context, settings),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.blur_on_rounded,
                      title: l.blurImages,
                      subtitle: l.blurImagesSubtitle,
                      value: settings.blurMedia,
                      onChanged: settings.setBlurMedia,
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.image_outlined,
                      title: l.loadFeedImages,
                      subtitle:
                          feedImageModeDescription(l, settings.feedImageMode),
                      trailing: _StaticBadge(
                          label: feedImageModeLabel(l, settings.feedImageMode)),
                      onTap: () => _pickFeedImages(context, settings),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.play_circle_outline_rounded,
                      title: l.autoplayVideos,
                      subtitle: l.autoplayVideosSubtitle,
                      value: settings.videoAutoplay,
                      onChanged: settings.setVideoAutoplay,
                    ),
                    Divider(height: 1),
                    const Divider(height: 1),
                    _SettingRow(
                      icon: Icons.view_agenda_outlined,
                      title: l.postLayout,
                      subtitle: postLayoutDescription(l, settings.postLayout),
                      trailing: _StaticBadge(
                          label: postLayoutLabel(l, settings.postLayout)),
                      onTap: () => _pickOption<PostLayoutMode>(
                        context,
                        title: l.postLayout,
                        values: PostLayoutMode.values,
                        selected: settings.postLayout,
                        label: (v) =>
                            postLayoutLabel(AppLocalizations.of(context), v),
                        subtitle: (v) => postLayoutDescription(
                            AppLocalizations.of(context), v),
                        onSelected: settings.setPostLayout,
                      ),
                    ),
                    _SettingRow(
                      icon: Icons.aspect_ratio_rounded,
                      title: l.postImageHeight,
                      subtitle:
                          imageHeightDescription(l, settings.imageHeightMode),
                      trailing: _StaticBadge(
                          label: imageHeightLabel(l, settings.imageHeightMode)),
                      onTap: () => _pickOption<PostImageHeight>(
                        context,
                        title: l.postImageHeight,
                        values: PostImageHeight.values,
                        selected: settings.imageHeightMode,
                        label: (v) =>
                            imageHeightLabel(AppLocalizations.of(context), v),
                        subtitle: (v) => imageHeightDescription(
                            AppLocalizations.of(context), v),
                        onSelected: settings.setImageHeightMode,
                      ),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.code_rounded,
                      title: l.inlineMarkdownImages,
                      subtitle: l.inlineMarkdownImagesSubtitle,
                      value: settings.inlineMarkdownImages,
                      onChanged: settings.setInlineMarkdownImages,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GesturesSettingsPage extends StatelessWidget {
  const _GesturesSettingsPage(
      {required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: DetailAppBar(
        title: l.gestures,
        session: session,
        onProfile: onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SwitchRow(
                      icon: Icons.swipe_rounded,
                      title: l.swipeActions,
                      subtitle: l.swipeActionsSubtitle,
                      value: settings.swipeEnabled,
                      onChanged: settings.setSwipeEnabled,
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.arrow_forward_rounded,
                      title: l.swipeRightPosts,
                      subtitle: l.swipeRightSubtitle,
                      trailing: _StaticBadge(
                          label: swipeActionLabel(l, settings.postSwipeRight)),
                      onTap: () => _pickOption<SwipeAction>(
                        context,
                        title: l.swipeRightPosts,
                        values: SwipeAction.values,
                        selected: settings.postSwipeRight,
                        label: (v) =>
                            swipeActionLabel(AppLocalizations.of(context), v),
                        onSelected: settings.setPostSwipeRight,
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.arrow_back_rounded,
                      title: l.swipeLeftPosts,
                      subtitle: l.swipeLeftSubtitle,
                      trailing: _StaticBadge(
                          label: swipeActionLabel(l, settings.postSwipeLeft)),
                      onTap: () => _pickOption<SwipeAction>(
                        context,
                        title: l.swipeLeftPosts,
                        values: SwipeAction.values,
                        selected: settings.postSwipeLeft,
                        label: (v) =>
                            swipeActionLabel(AppLocalizations.of(context), v),
                        onSelected: settings.setPostSwipeLeft,
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.arrow_forward_rounded,
                      title: l.longSwipeRight,
                      subtitle: l.longSwipeRightSubtitle,
                      trailing: _StaticBadge(
                        label:
                            swipeActionLabel(l, settings.postSwipeRightHeavy),
                      ),
                      onTap: () => _pickOption<SwipeAction>(
                        context,
                        title: l.longSwipeRightPosts,
                        values: SwipeAction.values,
                        selected: settings.postSwipeRightHeavy,
                        label: (v) =>
                            swipeActionLabel(AppLocalizations.of(context), v),
                        onSelected: settings.setPostSwipeRightHeavy,
                      ),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.arrow_back_rounded,
                      title: l.longSwipeLeft,
                      subtitle: l.longSwipeLeftSubtitle,
                      trailing: _StaticBadge(
                        label: swipeActionLabel(l, settings.postSwipeLeftHeavy),
                      ),
                      onTap: () => _pickOption<SwipeAction>(
                        context,
                        title: l.longSwipeLeftPosts,
                        values: SwipeAction.values,
                        selected: settings.postSwipeLeftHeavy,
                        label: (v) =>
                            swipeActionLabel(AppLocalizations.of(context), v),
                        onSelected: settings.setPostSwipeLeftHeavy,
                      ),
                    ),
                    Divider(height: 1),
                    _SliderRow(
                      icon: Icons.touch_app_rounded,
                      title: l.lightSwipeDistance,
                      value: '${settings.swipeLightPercent}%',
                      slider: Slider(
                        value: settings.swipeLightPercent.toDouble(),
                        min: 10,
                        max: 40,
                        divisions: 6,
                        onChanged: (v) =>
                            settings.setSwipeLightPercent(v.round()),
                      ),
                    ),
                    _SliderRow(
                      icon: Icons.gesture_rounded,
                      title: l.heavySwipeDistance,
                      value: '${settings.swipeHeavyPercent}%',
                      slider: Slider(
                        value: settings.swipeHeavyPercent.toDouble(),
                        min: 35,
                        max: 80,
                        divisions: 9,
                        onChanged: (v) =>
                            settings.setSwipeHeavyPercent(v.round()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsSettingsPage extends StatelessWidget {
  const _NotificationsSettingsPage(
      {required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    final notifications = context.watch<NotificationController>();
    return Scaffold(
      appBar: DetailAppBar(
        title: l.notifications,
        session: session,
        onProfile: onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SwitchRow(
                      icon: Icons.notifications_active_outlined,
                      title: l.notifications,
                      subtitle: l.notificationsMasterSubtitle,
                      value: settings.notificationsEnabled,
                      onChanged: (value) =>
                          notifications.setNotificationsEnabled(value),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.schedule_rounded,
                      title: l.backgroundCheckInterval,
                      subtitle: l.backgroundCheckSubtitle,
                      trailing: _StaticBadge(
                        label: settings.pollMinutes == 0
                            ? l.off
                            : l.everyInterval(
                                l.minutesShort('${settings.pollMinutes}')),
                      ),
                      onTap: () => _pickOption<int>(
                        context,
                        title: l.backgroundCheckInterval,
                        values: const [0, 15, 30, 60],
                        selected: settings.pollMinutes,
                        label: (v) => v == 0
                            ? l.off
                            : l.everyInterval(l.minutesLong('$v')),
                        subtitle: (v) =>
                            v == 0 ? l.onlyWhileOpen : l.androidMin15,
                        onSelected: settings.setPollMinutes,
                      ),
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.bolt_rounded,
                      title: l.instantBackgroundNotifications,
                      subtitle: l.instantBackgroundNotificationsSubtitle,
                      value: settings.liveNotificationsEnabled,
                      onChanged: (value) async {
                        if (value && !settings.notificationsEnabled) {
                          await notifications.setNotificationsEnabled(true);
                        }
                        await settings.setLiveNotificationsEnabled(value);
                      },
                    ),
                    if (settings.liveNotificationsEnabled) ...[
                      Divider(height: 1),
                      _SettingRow(
                        icon: Icons.timer_outlined,
                        title: l.instantCheckInterval,
                        subtitle: l.instantCheckIntervalSubtitle,
                        trailing: _StaticBadge(
                          label: _formatInterval(
                            settings.liveNotificationIntervalSeconds,
                          ),
                        ),
                        onTap: () => _pickOption<int>(
                          context,
                          title: l.instantCheckInterval,
                          values: const [15, 30, 60, 120, 300],
                          selected: settings.liveNotificationIntervalSeconds,
                          label: (v) => l.everyInterval(_formatInterval(v)),
                          subtitle: (v) =>
                              v <= 30 ? l.fastestUpdates : l.balancedBattery,
                          onSelected:
                              settings.setLiveNotificationIntervalSeconds,
                        ),
                      ),
                    ],
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.reply_rounded,
                      title: l.notifReplies,
                      subtitle: l.notifRepliesSubtitle,
                      value: settings.notifyReplies,
                      onChanged: settings.setNotifyReplies,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.alternate_email_rounded,
                      title: l.notifMentions,
                      subtitle: l.notifMentionsSubtitle,
                      value: settings.notifyMentions,
                      onChanged: settings.setNotifyMentions,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.forum_outlined,
                      title: l.notifMessages,
                      subtitle: l.notifMessagesSubtitle,
                      value: settings.notifyMessages,
                      onChanged: settings.setNotifyMessages,
                    ),
                    _SettingRow(
                      icon: Icons.notifications_outlined,
                      title: l.testNotification,
                      subtitle: l.testNotificationSubtitle,
                      onTap: () async {
                        final ok = await notifications.testNotification();
                        if (!context.mounted) return;
                        if (!ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l.notificationPermissionDenied,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataSettingsPage extends StatelessWidget {
  const _DataSettingsPage({required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: DetailAppBar(
        title: l.dataAndPrivacy,
        session: session,
        onProfile: onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.folder_outlined,
                      title: l.downloadFolder,
                      subtitle:
                          'Gallery/Pictures/${settings.downloadFolder} (images), '
                          'Movies/${settings.downloadFolder} (videos)',
                      trailing: _StaticBadge(label: settings.downloadFolder),
                      onTap: () => _editDownloadFolder(context, settings),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.cleaning_services_outlined,
                      title: l.clearCachedData,
                      subtitle: l.clearCachedDataSubtitle,
                      onTap: () => _clearCaches(context),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.restart_alt_rounded,
                      title: l.resetSettings,
                      subtitle: l.resetSettingsSubtitle,
                      onTap: () => _resetSettings(context, settings),
                    ),
                  ],
                ),
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.shield_outlined,
                      title: l.sessionStorage,
                      subtitle: l.sessionStorageSubtitle,
                      onTap: () => _showPrivacy(context),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.block_outlined,
                      title: l.tracking,
                      subtitle: l.trackingSubtitle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutSettingsPage extends StatefulWidget {
  const _AboutSettingsPage(
      {required this.session, required this.onOpenProfile});

  final SessionController session;
  final VoidCallback onOpenProfile;

  @override
  State<_AboutSettingsPage> createState() => _AboutSettingsPageState();
}

class _AboutSettingsPageState extends State<_AboutSettingsPage> {
  bool _checking = false;

  Future<void> _checkNow() async {
    if (_checking) return;
    final l = AppLocalizations.of(context);
    setState(() => _checking = true);
    final info = await context.read<UpdateChecker>().checkLatest();
    if (!mounted) return;
    setState(() => _checking = false);
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.youAreUpToDate)),
      );
      return;
    }
    await showUpdateDialog(context, info);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = widget.session;
    return Scaffold(
      appBar: DetailAppBar(
        title: l.about,
        session: session,
        onProfile: widget.onOpenProfile,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.system_update_alt_rounded,
                      title: l.checkForUpdates,
                      subtitle: _checking
                          ? l.checkingForUpdates
                          : 'remmy ${_appVersionOf(context)}',
                      trailing: _checking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : null,
                      onTap: _checking ? null : _checkNow,
                    ),
                    Divider(height: 1),
                    _SwitchRow(
                      icon: Icons.autorenew_rounded,
                      title: l.checkUpdatesAuto,
                      subtitle: l.checkUpdatesAutoSubtitle,
                      value:
                          context.watch<SettingsController>().autoCheckUpdates,
                      onChanged: (value) => context
                          .read<SettingsController>()
                          .setAutoCheckUpdates(value),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _Card(
                  children: [
                    _SettingRow(
                      icon: Icons.info_outline_rounded,
                      title: 'remmy',
                      subtitle: l.nativeClientAndroid,
                      trailing: _StaticBadge(label: _appVersionOf(context)),
                      onTap: () => _showAbout(context),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.code_rounded,
                      title: l.apiText,
                      subtitle: l.lemmyApiSubtitle,
                      onTap: () => _showAbout(context),
                    ),
                    Divider(height: 1),
                    _SettingRow(
                      icon: Icons.open_in_new_rounded,
                      title: l.openInstanceWebsite,
                      subtitle: session.instanceUrl ?? l.noInstanceConnected,
                      onTap: session.instanceUrl == null
                          ? null
                          : () => _openInstanceSite(context, session),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatInterval(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final minutes = seconds ~/ 60;
  return '${minutes}m';
}
