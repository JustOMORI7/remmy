import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/config/instances.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/instance_url.dart';
import '../../core/utils/relative_time.dart';
import '../auth/login_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class InstanceSetupScreen extends StatefulWidget {
  const InstanceSetupScreen({super.key});

  @override
  State<InstanceSetupScreen> createState() => _InstanceSetupScreenState();
}

class _InstanceSetupScreenState extends State<InstanceSetupScreen> {
  late final TextEditingController _urlController;
  bool _connecting = false;
  bool _finishing = false;
  bool _editing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionController>();
    _urlController = TextEditingController(text: session.instanceUrl ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_connecting) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _connecting = true;
      _error = null;
    });
    final session = context.read<SessionController>();
    try {
      await session.connectToInstance(_urlController.text);
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _editing = false;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = error.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = friendlyLocalized(AppLocalizations.of(context), error);
      });
    }
  }

  Future<void> _continueAnonymously() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await context.read<SessionController>().completeOnboarding();
  }

  Future<void> _signIn() async {
    final session = context.read<SessionController>();
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (!mounted || signedIn != true) return;
    setState(() => _finishing = true);
    await session.completeOnboarding();
  }

  void _selectInstance(RecommendedInstance instance) {
    setState(() {
      _urlController.text = instance.url;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final connected =
        session.instanceUrl != null && session.site != null && !_editing;

    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 40, 22, 32),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: connected
                      ? _ConnectedView(
                          key: const ValueKey('connected'),
                          session: session,
                          finishing: _finishing,
                          onAnonymous: _continueAnonymously,
                          onSignIn: _signIn,
                          onChange: () => setState(() => _editing = true),
                        )
                      : _ConnectView(
                          key: const ValueKey('connect'),
                          urlController: _urlController,
                          connecting: _connecting,
                          error: _error,
                          hasExistingInstance: session.instanceUrl != null,
                          onConnect: _connect,
                          onSelect: _selectInstance,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectView extends StatelessWidget {
  const _ConnectView({
    super.key,
    required this.urlController,
    required this.connecting,
    required this.error,
    required this.hasExistingInstance,
    required this.onConnect,
    required this.onSelect,
  });

  final TextEditingController urlController;
  final bool connecting;
  final String? error;
  final bool hasExistingInstance;
  final VoidCallback onConnect;
  final ValueChanged<RecommendedInstance> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: RemmyWordmark(fontSize: 38),
        ),
        SizedBox(height: 12),
        Text(
          l.onboardingTagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.colors.textMuted,
                fontSize: 13,
              ),
        ),
        SizedBox(height: 44),
        Text(
          l.onboardingChooseInstance,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        SizedBox(height: 4),
        Text(
          l.onboardingFederated,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.colors.textMuted,
                height: 1.45,
              ),
        ),
        SizedBox(height: 16),
        TextField(
          controller: urlController,
          enabled: !connecting,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => onConnect(),
          decoration: InputDecoration(
            hintText: 'https://lemmy.world',
            labelText: l.onboardingAddress,
            prefixIcon: Icon(Icons.public_rounded, size: 20),
            suffixIcon: hasExistingInstance
                ? Tooltip(
                    message: l.onboardingCurrent,
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: context.colors.accent,
                    ),
                  )
                : null,
          ),
        ),
        if (error != null) ...[
          SizedBox(height: 10),
          Text(
            error!,
            style: TextStyle(
              color: Color(0xFFFF9B9B),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
        SizedBox(height: 12),
        FilledButton(
          onPressed: connecting ? null : onConnect,
          child: connecting
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(l.onboardingConnect),
        ),
        SizedBox(height: 30),
        Row(
          children: [
            Text(
              l.onboardingPopular,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: context.colors.textMuted,
                    letterSpacing: 0.2,
                  ),
            ),
            SizedBox(width: 12),
            Expanded(child: Divider()),
          ],
        ),
        SizedBox(height: 8),
        for (final instance in recommendedInstances)
          _InstanceTile(
            instance: instance,
            selected: urlController.text.trim() == instance.url,
            onTap: connecting ? null : () => onSelect(instance),
          ),
        SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shield_outlined,
              size: 14,
              color: context.colors.textFaint,
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                l.onboardingHttpsOnly,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.colors.textFaint,
                      fontSize: 10.5,
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ConnectedView extends StatelessWidget {
  const _ConnectedView({
    super.key,
    required this.session,
    required this.finishing,
    required this.onAnonymous,
    required this.onSignIn,
    required this.onChange,
  });

  final SessionController session;
  final bool finishing;
  final VoidCallback onAnonymous;
  final VoidCallback onSignIn;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final site = session.site;
    if (site == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: RemmyWordmark(fontSize: 34)),
        const SizedBox(height: 38),
        Container(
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
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: context.colors.accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: context.colors.accent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: context.colors.accent,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          site.name,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.instanceHost,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: context.colors.textMuted,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 18),
              Divider(),
              SizedBox(height: 14),
              Wrap(
                spacing: 22,
                runSpacing: 12,
                children: [
                  _Stat(
                    value: RelativeTime.compactCount(site.counts.users),
                    label: l.usersLabel,
                  ),
                  _Stat(
                    value: RelativeTime.compactCount(site.counts.communities),
                    label: l.communitiesLabel,
                  ),
                  _Stat(
                    value: RelativeTime.compactCount(site.counts.posts),
                    label: l.postsCountLabel,
                  ),
                ],
              ),
              if (site.version.isNotEmpty) ...[
                SizedBox(height: 14),
                Text(
                  'Lemmy ${site.version}',
                  style: TextStyle(
                    color: context.colors.textFaint,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 25),
        FilledButton(
          onPressed: finishing ? null : onAnonymous,
          child: Text(l.browseAnonymously),
        ),
        SizedBox(height: 10),
        OutlinedButton(
          onPressed: finishing ? null : onSignIn,
          child: Text(l.signIn),
        ),
        SizedBox(height: 8),
        TextButton(
          onPressed: finishing ? null : onChange,
          child: Text(l.onboardingUseDifferent),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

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
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: context.colors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _InstanceTile extends StatelessWidget {
  const _InstanceTile({
    required this.instance,
    required this.selected,
    required this.onTap,
  });

  final RecommendedInstance instance;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? context.colors.accent.withValues(alpha: 0.1)
            : context.colors.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? context.colors.accent : context.colors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.colors.surfaceRaised,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.colors.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    instance.name.substring(0, 1).toUpperCase(),
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        instance.name,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        instance.description,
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
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: context.colors.accent,
                    size: 19,
                  )
                else
                  Text(
                    InstanceUrl.hostOf(instance.url),
                    style: TextStyle(
                      color: context.colors.textFaint,
                      fontSize: 10,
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
