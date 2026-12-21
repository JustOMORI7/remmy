import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/markdown_view.dart';
import 'update_checker.dart';

/// Shows the "new version available" dialog. [onLater] is called when the
/// user dismisses it, so the same version isn't nagged about again.
///
/// Release notes are rendered as Markdown (our safe renderer: images stay
/// tap-to-load placeholders, links open in the in-app browser), selectable
/// so users can copy them. Relative links resolve against github.com.
Future<void> showUpdateDialog(
  BuildContext context,
  UpdateInfo info, {
  VoidCallback? onLater,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => UpdateAvailableDialog(info: info, onLater: onLater),
  );
}

class UpdateAvailableDialog extends StatelessWidget {
  const UpdateAvailableDialog({super.key, required this.info, this.onLater});

  final UpdateInfo info;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final notes = info.notes.trim();
    return AlertDialog(
      title: Text(l.updateAvailableTitle(info.version)),
      content: SingleChildScrollView(
        child: notes.isEmpty
            ? Text(
                l.updateAvailableBody,
                style: const TextStyle(fontSize: 13, height: 1.45),
              )
            : MarkdownView(
                data: notes,
                instanceBase: 'https://github.com',
                selectable: true,
                compact: true,
              ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            onLater?.call();
            Navigator.pop(context);
          },
          child: Text(l.laterAction),
        ),
        FilledButton(
          onPressed: () async {
            final uri = Uri.tryParse(info.downloadUrl);
            if (uri != null) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(l.downloadAction),
        ),
      ],
    );
  }
}
