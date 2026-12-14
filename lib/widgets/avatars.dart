import 'package:cached_network_image/cached_network_image.dart';
import '../l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

Color avatarColorFor(String name) {
  if (name.isEmpty) return AppColors.avatarPalette.first;
  final hash = name.codeUnits.fold<int>(0, (value, unit) => value * 31 + unit);
  return AppColors.avatarPalette[hash.abs() % AppColors.avatarPalette.length];
}

/// Circular user avatar with a deterministic gradient fallback.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 32,
    this.showBorder = false,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final color = avatarColorFor(name);
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.28)!],
        ),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    return Semantics(
      image: true,
      label: l.avatarOf(name),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: showBorder
                ? Border.all(color: context.colors.borderStrong)
                : null,
          ),
          child: ClipOval(
            child: imageUrl == null || imageUrl!.isEmpty
                ? fallback
                : CachedNetworkImage(
                    imageUrl: imageUrl!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    fadeInDuration: const Duration(milliseconds: 140),
                    placeholder: (context, url) => fallback,
                    errorWidget: (context, url, error) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Circular community avatar. Uses the community icon when available.
class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 28,
  });

  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final color = avatarColorFor('community:$name');
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.25)!],
        ),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    return Semantics(
      image: true,
      label: l.communityOf(name),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: ClipOval(
            child: imageUrl == null || imageUrl!.isEmpty
                ? fallback
                : CachedNetworkImage(
                    imageUrl: imageUrl!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    fadeInDuration: const Duration(milliseconds: 140),
                    placeholder: (context, url) => fallback,
                    errorWidget: (context, url, error) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}
