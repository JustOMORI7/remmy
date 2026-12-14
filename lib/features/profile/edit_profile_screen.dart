import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/person.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/avatars.dart';
import '../../widgets/markdown_toolbar.dart' show pickAndUploadImage;
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

/// Edits the signed-in user's public profile: avatar, banner, display
/// name, bio and Matrix ID via `PUT /user/save_user_settings`.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _displayNameController = TextEditingController();
  final _bioController = TextEditingController();
  final _matrixController = TextEditingController();

  String? _initialDisplayName;
  String? _initialBio;
  String? _initialMatrix;
  String? _avatarUrl;
  String? _bannerUrl;
  bool _avatarChanged = false;
  bool _bannerChanged = false;
  bool _uploadingAvatar = false;
  bool _uploadingBanner = false;
  bool _saving = false;
  String? _error;

  Person? _person;

  @override
  void initState() {
    super.initState();
    final person = context.read<SessionController>().myUser?.person;
    _person = person;
    if (person != null) {
      _initialDisplayName = person.displayName ?? '';
      _initialBio = person.bio ?? '';
      _initialMatrix = person.matrixUserId ?? '';
      _displayNameController.text = _initialDisplayName!;
      _bioController.text = _initialBio!;
      _matrixController.text = _initialMatrix!;
      _avatarUrl = person.avatar;
      _bannerUrl = person.banner;
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _bioController.dispose();
    _matrixController.dispose();
    super.dispose();
  }

  Future<void> _changeAvatar() async {
    setState(() => _uploadingAvatar = true);
    try {
      final url = await pickAndUploadImage(context);
      if (!mounted) return;
      setState(() {
        _avatarUrl = url;
        _avatarChanged = true;
        _uploadingAvatar = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      _showError(friendlyLocalized(AppLocalizations.of(context), error));
    } on Object {
      // Picker cancelled.
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _changeBanner() async {
    setState(() => _uploadingBanner = true);
    try {
      final url = await pickAndUploadImage(context);
      if (!mounted) return;
      setState(() {
        _bannerUrl = url;
        _bannerChanged = true;
        _uploadingBanner = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingBanner = false);
      _showError(friendlyLocalized(AppLocalizations.of(context), error));
    } on Object {
      if (mounted) setState(() => _uploadingBanner = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _save() async {
    if (_saving || _uploadingAvatar || _uploadingBanner) return;
    final l = AppLocalizations.of(context);
    final person = _person;
    if (person == null) return;

    final displayName = _displayNameController.text.trim();
    final bio = _bioController.text.trim();
    final matrix = _matrixController.text.trim();

    final changedDisplayName =
        displayName != (_initialDisplayName ?? person.displayName ?? '');
    final changedBio = bio != (_initialBio ?? person.bio ?? '');
    final changedMatrix =
        matrix != (_initialMatrix ?? person.matrixUserId ?? '');

    if (!changedDisplayName &&
        !changedBio &&
        !changedMatrix &&
        !_avatarChanged &&
        !_bannerChanged) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = context.read<LemmyRepository>();
    final session = context.read<SessionController>();
    try {
      await repository.saveUserSettings(
        displayName: changedDisplayName ? displayName : null,
        bio: changedBio ? bio : null,
        avatar: _avatarChanged ? (_avatarUrl ?? '') : null,
        banner: _bannerChanged ? (_bannerUrl ?? '') : null,
        matrixUserId: changedMatrix ? matrix : null,
      );
      await session.refreshProfile();
      final updated = session.myUser;
      if (updated != null) {
        await session.updateActiveAccountProfile(
          username: updated.person.name,
          avatarUrl: updated.person.avatar,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.profileSaved)),
      );
      Navigator.pop(context);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyLocalized(l, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final busy = _saving || _uploadingAvatar || _uploadingBanner;

    return Scaffold(
      appBar: DetailAppBar(
        title: l.editProfile,
        session: session,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            // Banner
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 110,
                width: double.infinity,
                color: context.colors.surfaceRaised,
                child: _bannerUrl == null
                    ? Center(
                        child: Icon(
                          Icons.image_outlined,
                          size: 30,
                          color: context.colors.textFaint,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: _bannerUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (_, __, ___) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: context.colors.textFaint,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: busy ? null : _changeBanner,
                  icon: _uploadingBanner
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.image_rounded, size: 18),
                  label: Text(l.changeBanner),
                ),
                if (_bannerUrl != null)
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              _bannerUrl = null;
                              _bannerChanged = true;
                            }),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(l.removeImage),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            // Avatar
            Row(
              children: [
                UserAvatar(
                  name: _person?.name ?? '?',
                  imageUrl: _avatarUrl,
                  size: 76,
                  showBorder: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: busy ? null : _changeAvatar,
                        icon: _uploadingAvatar
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.person_rounded, size: 18),
                        label: Text(l.changeAvatar),
                      ),
                      if (_avatarUrl != null)
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                    _avatarUrl = null;
                                    _avatarChanged = true;
                                  }),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 18),
                          label: Text(l.removeImage),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            TextFormField(
              controller: _displayNameController,
              enabled: !busy,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l.displayName,
                prefixIcon: const Icon(Icons.badge_outlined, size: 20),
              ),
              maxLength: 20,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _bioController,
              enabled: !busy,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l.bioLabel,
                alignLabelWithHint: true,
                prefixIcon: const Icon(Icons.notes_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _matrixController,
              enabled: !busy,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l.matrixId,
                hintText: '@you:matrix.org',
                prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
              ),
              onFieldSubmitted: (_) => _save(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                style: TextStyle(
                  color: const Color(0xFFFF9B9B),
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(l.saveChanges),
            ),
          ],
        ),
      ),
    );
  }
}
