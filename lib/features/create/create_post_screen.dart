import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/content/content_policy.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/community.dart';
import '../../data/models/enums.dart';
import '../../data/models/post.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../widgets/avatars.dart';
import '../../widgets/markdown_toolbar.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_gate.dart';
import '../post/post_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _url = TextEditingController();
  final _body = TextEditingController();

  CommunityView? _community;
  bool _submitting = false;
  bool _nsfw = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pickCommunity() async {
    final selected = await showModalBottomSheet<CommunityView>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CommunityPickerSheet(),
    );
    if (selected != null && mounted) {
      setState(() => _community = selected);
    }
  }

  bool _attachingImage = false;

  static bool _isImageUrl(String value) {
    final path = (Uri.tryParse(value.trim())?.path ?? '').toLowerCase();
    return path.endsWith('.jpg') ||
        path.endsWith('.jpeg') ||
        path.endsWith('.png') ||
        path.endsWith('.gif') ||
        path.endsWith('.webp') ||
        path.endsWith('.avif') ||
        path.contains('/pictrs/image/');
  }

  Future<void> _attachImage() async {
    if (_attachingImage) return;
    setState(() => _attachingImage = true);
    try {
      final url = await pickAndUploadImage(context);
      if (!mounted) return;
      _url.text = url;
    } on Object catch (error) {
      if (!mounted || isUploadCancelled(error)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyLocalized(AppLocalizations.of(context), error)),
        ),
      );
    } finally {
      if (mounted) setState(() => _attachingImage = false);
    }
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    if (_submitting) return;
    final session = context.read<SessionController>();
    if (!session.isAuthenticated) {
      final allowed = await requireAuthentication(
        context,
        session,
        action: 'create posts',
      );
      if (!allowed || !mounted) return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final community = _community;
    if (community == null) {
      setState(() => _error = l.chooseCommunityFirst);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final url = _url.text.trim();
    final body = _body.text.trim();
    try {
      final post = await context.read<LemmyRepository>().createPost(
            name: _title.text,
            communityId: community.community.id,
            url: url.isEmpty ? null : url,
            body: body.isEmpty ? null : body,
            nsfw: _nsfw,
          );
      if (!mounted) return;
      _title.clear();
      _url.clear();
      _body.clear();
      setState(() {
        _submitting = false;
        _nsfw = false;
        _community = null;
      });
      await _showPublished(post);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = friendlyLocalized(AppLocalizations.of(context), error);
      });
    }
  }

  Future<void> _showPublished(PostView post) async {
    final l = AppLocalizations.of(context);
    final view = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.postPublishedTitle),
        content: Text(
          l.postLiveIn(post.community.name),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.doneAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.viewPostAction),
          ),
        ],
      ),
    );
    if (view == true && mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PostDetailScreen(
            postId: post.post.id,
            initialPost: post,
          ),
        ),
      );
    }
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();

    return Scaffold(
      appBar: RemmyAppBar(
        title: Text(
          l.createPostTitle,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: ProfileButton(session: session, onTap: _openProfile),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: session.isAuthenticated
            ? _buildForm()
            : _SignedOutPrompt(
                host: session.instanceHost,
                onSignIn: () async {
                  final allowed = await requireAuthentication(
                    context,
                    session,
                    action: 'create posts',
                  );
                  if (allowed && mounted) setState(() {});
                },
              ),
      ),
    );
  }

  Widget _buildForm() {
    final l = AppLocalizations.of(context);
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 680),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                _CommunitySelector(
                  community: _community,
                  onTap: _pickCommunity,
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _title,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  maxLength: 300,
                  decoration: InputDecoration(
                    labelText: l.titleLabel,
                    hintText: l.whatSharing,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l.giveTitle;
                    }
                    if (value.trim().length < 3) {
                      return l.titleTooShort;
                    }
                    return null;
                  },
                ),
                SizedBox(height: 8),
                TextFormField(
                  controller: _url,
                  enabled: !_submitting,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l.linkOptional,
                    hintText: 'https://example.com/article',
                    prefixIcon: Icon(Icons.link_rounded, size: 20),
                    suffixIcon: IconButton(
                      tooltip: l.addImage,
                      onPressed: _attachingImage ? null : _attachImage,
                      icon: _attachingImage
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.image_outlined, size: 20),
                    ),
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final uri = Uri.tryParse(text);
                    if (uri == null ||
                        !uri.hasScheme ||
                        uri.host.isEmpty ||
                        !(uri.scheme == 'https' || uri.scheme == 'http')) {
                      return l.validHttpLink;
                    }
                    if (uri.scheme != 'https') {
                      return l.httpsLinkSecure;
                    }
                    return null;
                  },
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _url,
                  builder: (context, value, _) {
                    final text = value.text.trim();
                    if (text.isEmpty || !_isImageUrl(text)) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: text,
                              height: 150,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                              placeholder: (context, url) => Container(
                                height: 150,
                                color: context.colors.surfaceRaised,
                              ),
                              errorWidget: (context, url, error) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: IconButton(
                              tooltip: l.removeImage,
                              onPressed: () => _url.clear(),
                              style: IconButton.styleFrom(
                                backgroundColor: context.colors.background
                                    .withValues(alpha: 0.7),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                SizedBox(height: 14),
                TextFormField(
                  controller: _body,
                  enabled: !_submitting,
                  minLines: 6,
                  maxLines: 16,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                  decoration: InputDecoration(
                    labelText: l.bodyOptional,
                    hintText: l.markdownSupported,
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 6),
                MarkdownToolbar(controller: _body, enabled: !_submitting),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.nsfwLabel),
                  subtitle: Text(l.markSensitive),
                  value: _nsfw,
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _nsfw = value),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.colors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.visibility_off_outlined,
                        size: 17,
                        color: context.colors.textMuted,
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          l.postMarkedSafeNote,
                          style: TextStyle(
                            color: context.colors.textMuted,
                            fontSize: 10.5,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  SizedBox(height: 14),
                  _ErrorBox(message: _error!),
                ],
                SizedBox(height: 20),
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
                      : Text(l.publishPost),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommunitySelector extends StatelessWidget {
  const _CommunitySelector({required this.community, required this.onTap});

  final CommunityView? community;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: community == null
                  ? context.colors.borderStrong
                  : context.colors.accent.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              if (community == null)
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: context.colors.surfaceRaised,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.colors.border),
                  ),
                  child: Icon(
                    Icons.groups_2_outlined,
                    size: 19,
                    color: context.colors.textMuted,
                  ),
                )
              else
                CommunityAvatar(
                  name: community!.community.name,
                  imageUrl: community!.community.icon,
                  size: 36,
                ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      community == null
                          ? l.chooseCommunity
                          : 'c/${community!.community.name}',
                      style: TextStyle(
                        color: community == null
                            ? context.colors.textSecondary
                            : context.colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      community == null
                          ? l.wherePostGo
                          : community!.community.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: context.colors.textFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignedOutPrompt extends StatelessWidget {
  const _SignedOutPrompt({required this.host, required this.onSignIn});

  final String host;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: context.colors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.border),
              ),
              child: Icon(
                Icons.edit_outlined,
                size: 30,
                color: context.colors.accent,
              ),
            ),
            SizedBox(height: 18),
            Text(
              l.shareSomethingWith(host),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: 8),
            Text(
              l.signInCreatePosts,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.textMuted,
                fontSize: 12,
              ),
            ),
            SizedBox(height: 20),
            FilledButton(
              onPressed: onSignIn,
              child: Text(l.signIn),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFFFFC1C1),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityPickerSheet extends StatefulWidget {
  const _CommunityPickerSheet();

  @override
  State<_CommunityPickerSheet> createState() => _CommunityPickerSheetState();
}

class _CommunityPickerSheetState extends State<_CommunityPickerSheet> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  List<CommunityView> _communities = <CommunityView>[];
  bool _loading = true;
  Object? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = context.read<LemmyRepository>();
      final session = context.read<SessionController>();
      var page = await repository.listCommunities(
        listingType: session.isAuthenticated
            ? PostListingType.subscribed
            : PostListingType.all,
        limit: 50,
      );
      if (page.communities.isEmpty && session.isAuthenticated) {
        page = await repository.listCommunities(
          listingType: PostListingType.all,
          limit: 50,
        );
      }
      if (!mounted) return;
      final policy = ContentPolicy.of(context);
      setState(() {
        _communities = policy.visibleCommunities(page.communities);
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  void _onQueryChanged(String value) {
    _query = value;
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _loadAll();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), _searchCommunities);
  }

  Future<void> _searchCommunities() async {
    final text = _query.trim();
    if (text.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await context.read<LemmyRepository>().search(
            query: text,
            type: SearchType.communities,
            limit: 30,
          );
      if (!mounted || _query.trim() != text) return;
      final policy = ContentPolicy.of(context);
      setState(() {
        _communities = policy.visibleCommunities(results.communities);
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted || _query.trim() != text) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height * 0.76;
    return SizedBox(
      height: height,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: context.colors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l.chooseCommunity,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                controller: _search,
                autofocus: false,
                autocorrect: false,
                onChanged: _onQueryChanged,
                decoration: InputDecoration(
                  hintText: l.searchCommunitiesHint,
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                ),
              ),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    final l = AppLocalizations.of(context);
    if (_loading) {
      return LoadingView(message: l.loadingCommunities);
    }
    if (_error != null) {
      return ErrorView(
        message: friendlyLocalized(AppLocalizations.of(context), _error!),
        onRetry: _query.trim().isEmpty ? _loadAll : _searchCommunities,
      );
    }
    if (_communities.isEmpty) {
      return EmptyView(
        icon: Icons.groups_2_outlined,
        title: l.noCommunitiesFound,
        message: l.tryAnotherSearch,
      );
    }
    return ListView.builder(
      itemCount: _communities.length,
      itemBuilder: (context, index) {
        final community = _communities[index];
        return ListTile(
          leading: CommunityAvatar(
            name: community.community.name,
            imageUrl: community.community.icon,
            size: 36,
          ),
          title: Text(
            'c/${community.community.name}',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            community.community.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.textMuted,
              fontSize: 10.5,
            ),
          ),
          trailing: community.isSubscribed
              ? Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: context.colors.accent,
                )
              : null,
          onTap: () => Navigator.pop(context, community),
        );
      },
    );
  }
}
