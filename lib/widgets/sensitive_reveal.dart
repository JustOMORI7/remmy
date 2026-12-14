import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

import '../core/theme/app_colors.dart';

/// Wraps sensitive content in a blurred, tap-to-reveal surface.
///
/// Used for NSFW posts in "blur" mode and for media blurring. The content is
/// still laid out (so the feed does not jump) but is not readable until the
/// user explicitly reveals it.
const String _defaultLabel = '\u0000default';

class SensitiveReveal extends StatefulWidget {
  const SensitiveReveal({
    super.key,
    required this.child,
    this.label = _defaultLabel,
    this.borderRadius = 16,
    this.blurSigma = 16,
  });

  final Widget child;

  /// Warning text shown over the blur. Null shows only a small eye icon —
  /// used for the voluntary "blur all media" setting, where a "sensitive"
  /// warning on every normal post is just noise.
  final String? label;
  final double borderRadius;
  final double blurSigma;

  @override
  State<SensitiveReveal> createState() => _SensitiveRevealState();
}

class _SensitiveRevealState extends State<SensitiveReveal> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final effectiveLabel =
        widget.label == _defaultLabel ? l.sensitiveContentLabel : widget.label;
    if (_revealed) return widget.child;
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: widget.blurSigma,
              sigmaY: widget.blurSigma,
            ),
            child: widget.child,
          ),
          Positioned.fill(
            child: Material(
              color: colors.background.withValues(alpha: 0.55),
              child: InkWell(
                onTap: () => setState(() => _revealed = true),
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.visibility_off_outlined,
                          size: effectiveLabel == null ? 22 : 28,
                          color: colors.textPrimary,
                        ),
                        if (effectiveLabel != null) ...[
                          SizedBox(height: 8),
                          Text(
                            effectiveLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            l.tapToReveal,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
