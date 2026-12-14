import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Small red "NSFW" marker shown next to sensitive post/community titles.
class NsfwBadge extends StatelessWidget {
  const NsfwBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: colors.nsfw.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.nsfw.withValues(alpha: 0.55)),
      ),
      child: Text(
        l.nsfwLabel,
        style: TextStyle(
          color: colors.nsfw,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Small "Pending" marker for communities awaiting follow approval.
class PendingBadge extends StatelessWidget {
  const PendingBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.borderStrong),
      ),
      child: Text(
        l.pendingBadge,
        style: TextStyle(
          color: colors.textMuted,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          height: 1.1,
        ),
      ),
    );
  }
}
