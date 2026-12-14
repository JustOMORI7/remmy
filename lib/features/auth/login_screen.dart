import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.isAddAccount = false,
    this.initialInstanceUrl,
  });

  /// When true, signing in adds a new account (its instance is editable
  /// and may differ from the active account's instance).
  final bool isAddAccount;
  final String? initialInstanceUrl;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _totpController = TextEditingController();
  final _passwordFocus = FocusNode();
  late final TextEditingController _instanceController;
  final _instanceFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _totpFocus = FocusNode();

  bool _obscurePassword = true;
  bool _showTotp = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _instanceController = TextEditingController(
      text: widget.initialInstanceUrl ?? '',
    );
  }

  @override
  void dispose() {
    _instanceController.dispose();
    _instanceFocus.dispose();
    _usernameFocus.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _totpController.dispose();
    _passwordFocus.dispose();
    _totpFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final session = context.read<SessionController>();
    try {
      await session.signIn(
        usernameOrEmail: _usernameController.text,
        password: _passwordController.text,
        totpToken: _showTotp ? _totpController.text : null,
        instanceUrl: widget.isAddAccount ? _instanceController.text : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).signedInAs(
              session.myUser?.person.name ?? _usernameController.text.trim(),
            ),
          ),
        ),
      );
      Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = friendlyLocalized(AppLocalizations.of(context), error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final host = session.instanceHost;

    return Scaffold(
      appBar: DetailAppBar(
        title: widget.isAddAccount ? l.addAccount : l.signIn,
        session: session,
      ),
      body: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        behavior: HitTestBehavior.opaque,
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    l.loginWelcomeBack,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  SizedBox(height: 6),
                  Text(
                    widget.isAddAccount
                        ? l.instanceForAccount
                        : l.signInWithAccountOn(host),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colors.textMuted,
                        ),
                  ),
                  SizedBox(height: 28),
                  if (widget.isAddAccount) ...[
                    TextFormField(
                      controller: _instanceController,
                      enabled: !_submitting,
                      focusNode: _instanceFocus,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: l.instanceAddress,
                        hintText: 'lemmy.world',
                        prefixIcon: Icon(Icons.public_rounded, size: 20),
                      ),
                      onFieldSubmitted: (_) => _usernameFocus.requestFocus(),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return l.instanceAddress;
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _usernameController,
                    focusNode: _usernameFocus,
                    enabled: !_submitting,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: l.loginUsernameLabel,
                      hintText: 'your_username',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    ),
                    onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return l.loginEnterUsername;
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordController,
                    focusNode: _passwordFocus,
                    enabled: !_submitting,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: l.loginPasswordLabel,
                      prefixIcon: Icon(Icons.lock_outline_rounded, size: 20),
                      suffixIcon: IconButton(
                        tooltip:
                            _obscurePassword ? l.showPassword : l.hidePassword,
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                    ),
                    onFieldSubmitted: (_) {
                      if (_showTotp) {
                        _totpFocus.requestFocus();
                      } else {
                        _submit();
                      }
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return l.loginEnterPassword;
                      }
                      return null;
                    },
                  ),
                  if (_showTotp) ...[
                    SizedBox(height: 14),
                    TextFormField(
                      controller: _totpController,
                      focusNode: _totpFocus,
                      enabled: !_submitting,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration: InputDecoration(
                        labelText: l.twoFactorCode,
                        hintText: l.sixDigitCode,
                        prefixIcon: Icon(Icons.shield_outlined, size: 20),
                      ),
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ],
                  SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _showTotp = !_showTotp),
                      child: Text(
                        _showTotp ? l.hideTwoFactor : l.useTwoFactor,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0x22FF7A7A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x55FF7A7A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: Color(0xFFFF9B9B),
                          ),
                          SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Color(0xFFFFC1C1),
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 22),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(l.signIn),
                  ),
                  SizedBox(height: 16),
                  Text(
                    l.loginTokenNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colors.textFaint,
                          fontSize: 11,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
