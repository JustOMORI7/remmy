import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/avatars.dart';
import 'session_controller.dart';

class RemmyWordmark extends StatelessWidget {
  const RemmyWordmark({super.key, this.fontSize = 23});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'remmy',
      style: TextStyle(
        color: context.colors.textPrimary,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1,
      ),
    );
  }
}

class ProfileButton extends StatelessWidget {
  const ProfileButton({
    super.key,
    required this.session,
    required this.onTap,
    this.size = 32,
  });

  final SessionController session;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final user = session.myUser;
    if (user != null) {
      return Semantics(
        button: true,
        label: l.openProfile,
        child: InkResponse(
          onTap: onTap,
          radius: size * 0.65,
          child: UserAvatar(
            name: user.person.name,
            imageUrl: user.person.avatar,
            size: size,
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: l.openProfileSettings,
      child: InkResponse(
        onTap: onTap,
        radius: size * 0.65,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4E3A76), Color(0xFF2F2547)],
            ),
            border: Border.all(color: context.colors.borderStrong),
          ),
          child: Icon(
            Icons.person_outline_rounded,
            size: size * 0.58,
            color: Color(0xFFDCCDFF),
          ),
        ),
      ),
    );
  }
}

/// Top app bar for the home shell.
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({
    super.key,
    required this.session,
    required this.onMenu,
    required this.onSearch,
    required this.onProfile,
  });

  final SessionController session;
  final VoidCallback onMenu;
  final VoidCallback onSearch;
  final VoidCallback onProfile;

  @override
  Size get preferredSize => const Size.fromHeight(57);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return RemmyAppBar(
      title: RemmyWordmark(),
      leading: IconButton(
        tooltip: l.menu,
        onPressed: onMenu,
        icon: Icon(Icons.menu_rounded, size: 23),
      ),
      actions: [
        IconButton(
          tooltip: l.search,
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded, size: 23),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 14),
          child: ProfileButton(session: session, onTap: onProfile),
        ),
      ],
    );
  }
}

/// Standard inner-screen app bar with a back button and optional profile
/// action. The profile button deliberately stays in the top-right corner.
class DetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DetailAppBar({
    super.key,
    required this.title,
    this.session,
    this.onProfile,
    this.actions = const <Widget>[],
    this.showBorder = true,
  });

  final String title;
  final SessionController? session;
  final VoidCallback? onProfile;
  final List<Widget> actions;
  final bool showBorder;

  @override
  Size get preferredSize => Size.fromHeight(57 + (showBorder ? 0 : 0));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: 56,
      leading: IconButton(
        tooltip: l.back,
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_rounded, size: 23),
      ),
      titleSpacing: 0,
      title: Text(
        title,
        style: TextStyle(
          color: context.colors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: [
        ...actions,
        if (session != null && onProfile != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 14),
            child: ProfileButton(
              session: session!,
              onTap: onProfile!,
              size: 30,
            ),
          ),
      ],
      bottom: showBorder
          ? const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1),
            )
          : null,
    );
  }
}

/// Simple app bar with a custom title widget (used by the shell tabs).
class RemmyAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RemmyAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const <Widget>[],
    this.showBorder = true,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget> actions;
  final bool showBorder;

  @override
  Size get preferredSize => const Size.fromHeight(57);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: leading == null ? 0 : 52,
      leading: leading,
      titleSpacing: leading == null ? 16 : 0,
      title: title,
      actions: actions,
      bottom: showBorder
          ? const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1),
            )
          : null,
    );
  }
}
