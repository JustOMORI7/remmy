import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/relative_time.dart';

class VotePill extends StatelessWidget {
  const VotePill({
    super.key,
    required this.score,
    required this.myVote,
    required this.onVote,
    this.enabled = true,
    this.compact = false,
  });

  final int score;
  final int myVote;
  final ValueChanged<int> onVote;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final upColor =
        myVote == 1 ? context.colors.accent : context.colors.textSecondary;
    final downColor =
        myVote == -1 ? context.colors.downvote : context.colors.textSecondary;

    final pillColor = myVote == 1
        ? context.colors.accent.withValues(alpha: 0.18)
        : myVote == -1
            ? context.colors.downvote.withValues(alpha: 0.18)
            : null;
    return _PillSurface(
      backgroundColor: pillColor,
      child: Row(
        children: [
          Expanded(
            child: _VoteButton(
              semanticLabel: l.swipeUpvote,
              onTap: enabled ? () => onVote(1) : null,
              child: AnimatedScale(
                scale: myVote == 1 ? 1.18 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: compact ? 18 : 19,
                  color: upColor,
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: Duration(milliseconds: 160),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(0, 0.25),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              RelativeTime.compactCount(score),
              key: ValueKey(score),
              style: TextStyle(
                color: myVote == 0
                    ? context.colors.textSecondary
                    : myVote == 1
                        ? context.colors.accent
                        : context.colors.downvote,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: _VoteButton(
              semanticLabel: l.swipeDownvote,
              onTap: enabled ? () => onVote(-1) : null,
              child: AnimatedScale(
                scale: myVote == -1 ? 1.18 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: Icon(
                  Icons.arrow_downward_rounded,
                  size: compact ? 18 : 19,
                  color: downColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CountPill extends StatelessWidget {
  const CountPill({
    super.key,
    required this.icon,
    required this.count,
    required this.onTap,
    this.active = false,
    this.compact = false,
    this.semanticLabel,
  });

  final IconData icon;
  final int count;
  final VoidCallback? onTap;
  final bool active;
  final bool compact;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _PillSurface(
      onTap: onTap,
      semanticLabel: semanticLabel ?? l.commentsHeader,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: compact ? 18 : 19,
            color:
                active ? context.colors.accent : context.colors.textSecondary,
          ),
          if (count > 0) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                RelativeTime.compactCount(count),
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  color: active
                      ? context.colors.accent
                      : context.colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class IconActionPill extends StatelessWidget {
  const IconActionPill({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.semanticLabel,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool active;
  final String? semanticLabel;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = _PillSurface(
      onTap: onTap,
      semanticLabel: semanticLabel ?? tooltip,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            icon,
            key: ValueKey(icon),
            size: 18,
            color:
                active ? context.colors.accent : context.colors.textSecondary,
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class _PillSurface extends StatelessWidget {
  const _PillSurface({
    this.child,
    this.onTap,
    this.semanticLabel,
    this.backgroundColor,
  });

  final Widget? child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  /// When non-null, overrides the raised surface colour (animated).
  /// Used by VotePill to tint the whole pill for the active vote.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: backgroundColor ?? context.colors.surfaceRaised,
          borderRadius: BorderRadius.circular(19),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 38,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        containedInkWell: true,
        child: SizedBox(
          height: 38,
          width: 38,
          child: Center(child: child),
        ),
      ),
    );
  }
}
