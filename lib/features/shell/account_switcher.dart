import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/account.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/avatars.dart';
import '../auth/login_screen.dart';
import 'session_controller.dart';

/// Opens the account switcher sheet: switch between stored accounts,
/// add a new one (on any instance), or remove an account entirely.
Future<void> showAccountSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    builder: (context) => const AccountSwitcherSheet(),
  );
}

class AccountSwitcherSheet extends StatefulWidget {
  const AccountSwitcherSheet({super.key});

  @override
  State<AccountSwitcherSheet> createState() => _AccountSwitcherSheetState();
}

class _AccountSwitcherSheetState extends State<AccountSwitcherSheet> {
  String? _switchingTo;

  Future<void> _switchTo(Account account) async {
    final session = context.read<SessionController>();
    if (session.isActiveAccount(account.id)) {
      Navigator.pop(context);
      return;
    }
    setState(() => _switchingTo = account.id);
    await session.switchAccount(account.id);
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _remove(Account account) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.removeAccountQuestion),
        content: Text(l.removeAccountBody(account.label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.removeAccount),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<SessionController>().removeAccount(account.id);
  }

  Future<void> _addAccount() async {
    final session = context.read<SessionController>();
    final navigator = Navigator.of(context);
    navigator.pop();
    await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          isAddAccount: true,
          initialInstanceUrl: session.instanceUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.accounts,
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
            if (session.accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 14),
                child: Text(
                  l.signInToInstance(session.instanceHost),
                  style: TextStyle(
                    color: context.colors.textMuted,
                    fontSize: 12.5,
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final account in session.accounts)
                    ListTile(
                      leading: UserAvatar(
                        name: account.username,
                        imageUrl: account.avatarUrl,
                        size: 38,
                      ),
                      title: Text(
                        account.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: session.isActiveAccount(account.id)
                          ? Text(l.activeAccount)
                          : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_switchingTo == account.id)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else if (session.isActiveAccount(account.id))
                            Icon(
                              Icons.check_rounded,
                              size: 20,
                              color: context.colors.accent,
                            ),
                          IconButton(
                            tooltip: l.removeAccount,
                            onPressed: _switchingTo == null
                                ? () => _remove(account)
                                : null,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: context.colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      onTap: _switchingTo == null
                          ? () => _switchTo(account)
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _switchingTo == null ? _addAccount : null,
              icon: const Icon(Icons.person_add_alt_rounded, size: 19),
              label: Text(l.addAccount),
            ),
          ],
        ),
      ),
    );
  }
}
