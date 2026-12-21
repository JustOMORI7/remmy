import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/avatars.dart';
import '../../widgets/state_views.dart';
import '../communities/communities_controller.dart';
import '../community/community_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

/// Manages locally blacklisted communities (server blocks for signed-in
/// users, mirrored locally). Blacklisted communities are hidden from
/// Home/All/Local feeds by PostFeedController.
class BlacklistedCommunitiesScreen extends StatefulWidget {
  const BlacklistedCommunitiesScreen({super.key});

  @override
  State<BlacklistedCommunitiesScreen> createState() =>
      _BlacklistedCommunitiesScreenState();
}

class _BlacklistedCommunitiesScreenState
    extends State<BlacklistedCommunitiesScreen> {
  final Set<int> _busy = <int>{};

  Future<void> _remove(CommunitySummary community) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy.add(community.id));
    try {
      final ok = await context
          .read<CommunitiesController>()
          .removeFromBlacklist(community.id);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyLocalized(l, error))),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(community.id));
    }
  }

  void _open(CommunitySummary community) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommunityScreen(
          communityId: community.id,
          communityName: community.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final communities = context.watch<CommunitiesController>();
    final items = communities.blacklistedCommunities;

    return Scaffold(
      appBar: DetailAppBar(
        title: l.blacklistedCommunities,
        session: session,
      ),
      body: SafeArea(
        top: false,
        child: items.isEmpty
            ? EmptyView(
                message: l.blacklistEmpty,
                icon: Icons.block_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  Text(
                    l.blacklistNote,
                    style: TextStyle(
                      color: context.colors.textMuted,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final community in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CommunityAvatar(
                        name: community.name,
                        imageUrl: community.icon,
                        size: 38,
                      ),
                      title: Text(
                        'c/${community.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: community.title == community.name
                          ? null
                          : Text(
                              community.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                      trailing: IconButton(
                        tooltip: l.removeFromBlacklist,
                        onPressed: _busy.contains(community.id)
                            ? null
                            : () => _remove(community),
                        icon: _busy.contains(community.id)
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.delete_outline_rounded),
                      ),
                      onTap: () => _open(community),
                    ),
                ],
              ),
      ),
    );
  }
}
