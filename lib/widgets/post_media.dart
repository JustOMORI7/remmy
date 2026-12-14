import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_en.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/settings/app_settings.dart';
import '../core/settings/settings_controller.dart';
import '../core/theme/app_colors.dart';
import '../features/shell/connectivity_controller.dart';
import 'sensitive_reveal.dart';

const _downloadChannel = MethodChannel('remmy/downloads');

/// Downloads [url] into the public gallery (Pictures/folder for images,
/// Movies/folder for videos) via MediaStore, so downloads show up in the
/// user's gallery apps instead of hiding in Android/data. Returns the media
/// URI or file path. Falls back to the app-specific external folder when the
/// platform channel is unavailable (e.g. tests).
Future<String> downloadImage(
  String url, {
  String folder = 'remmy',
  AppLocalizations? localizations,
}) async {
  final l = localizations ?? AppLocalizationsEn();
  final uri = Uri.parse(url);
  final response = await http.get(uri).timeout(Duration(seconds: 60));
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw HttpException(l.downloadFailedCode('${response.statusCode}'));
  }
  final ext = _extensionFor(uri);
  final mime = _mimeForExtension(ext);
  final displayName = '${DateTime.now().millisecondsSinceEpoch}.$ext';
  final safeFolder = SettingsController.sanitizeDownloadFolder(folder);
  final relativePath = mime.startsWith('image/')
      ? 'Pictures/$safeFolder'
      : mime.startsWith('video/')
          ? 'Movies/$safeFolder'
          : 'Download/$safeFolder';
  try {
    final saved = await _downloadChannel.invokeMethod<String>('saveToGallery', {
      'bytes': response.bodyBytes,
      'displayName': displayName,
      'mimeType': mime,
      'relativePath': relativePath,
    });
    if (saved != null && saved.isNotEmpty) return saved;
  } on PlatformException {
    // Fall through to the legacy file-based save below.
  } on MissingPluginException {
    // Fall through.
  }
  final base = await getExternalStorageDirectory() ??
      await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/$relativePath');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$displayName');
  await file.writeAsBytes(response.bodyBytes);
  return file.path;
}

String _mimeForExtension(String ext) => switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'avif' => 'image/avif',
      'bmp' => 'image/bmp',
      'mp4' => 'video/mp4',
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      'mkv' => 'video/x-matroska',
      _ => 'application/octet-stream',
    };

String _extensionFor(Uri uri) {
  final segment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
  final dot = segment.lastIndexOf('.');
  if (dot > 0 && dot < segment.length - 1) {
    final ext = segment.substring(dot + 1).toLowerCase();
    if (ext.length <= 5 && RegExp(r'^[a-z0-9]+$').hasMatch(ext)) return ext;
  }
  return 'jpg';
}

/// Full-bleed post image.
///
/// Decoding is sized to the actual layout width at device pixel ratio (with
/// an optional data-saver cap) and rendered with high filter quality so
/// images stay sharp. Long-press opens the full-screen preview.
class PostMedia extends StatefulWidget {
  const PostMedia({
    super.key,
    required this.imageUrl,
    this.aspectRatio = 16 / 9,
    this.altText,
    this.onTap,
    this.onLongPress,
    this.blurred = false,
  });

  final String imageUrl;
  final double aspectRatio;
  final String? altText;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool blurred;

  @override
  State<PostMedia> createState() => _PostMediaState();
}

class _PostMediaState extends State<PostMedia> {
  bool _forceLoad = false;

  bool _allowed(BuildContext context) {
    if (_forceLoad) return true;
    final mode = maybeSettings(context)?.feedImageMode ?? FeedImageMode.always;
    if (mode == FeedImageMode.never) return false;
    if (mode == FeedImageMode.wifiOnly) {
      try {
        return context.watch<ConnectivityController>().onWifi;
      } on Object {
        return true;
      }
    }
    // always + dataSaver load (dataSaver callers pass thumbnail URLs and a
    // capped decode width below).
    return true;
  }

  void _openPreview() {
    if (widget.onLongPress != null) {
      widget.onLongPress!();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ImagePreviewScreen(
          imageUrl: widget.imageUrl,
          altText: widget.altText,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.colors;
    final settings = maybeSettings(context);
    final dataSaver = settings?.isDataSaver ?? false;
    final allowed = _allowed(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final layoutWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final decodeWidth = dataSaver
            ? (layoutWidth * dpr).clamp(320, 640).round()
            : (layoutWidth * dpr).clamp(320, 2560).round();

        final image = allowed
            ? CachedNetworkImage(
                imageUrl: widget.imageUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                memCacheWidth: decodeWidth,
                filterQuality: FilterQuality.high,
                fadeInDuration: const Duration(milliseconds: 180),
                placeholder: (context, url) => ColoredBox(
                  color: colors.surfaceRaised,
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) =>
                    _Unavailable(colors: colors),
              )
            : _ImagePaused(
                colors: colors,
                onLoad: () => setState(() => _forceLoad = true),
              );

        Widget content =
            KeyedSubtree(key: ValueKey(widget.imageUrl), child: image);
        if (widget.blurred) {
          content = SensitiveReveal(
            // Media blurred by the voluntary "blur all" setting should not
            // carry a "sensitive" warning — only a quiet tap-to-reveal hint.
            label: null,
            borderRadius: 0,
            child: image,
          );
        }

        return Semantics(
          image: true,
          label: widget.altText == null || widget.altText!.isEmpty
              ? l.postImageSemantic
              : widget.altText,
          child: AspectRatio(
            aspectRatio: widget.aspectRatio,
            child: GestureDetector(
              onTap: widget.onTap,
              onLongPress: _openPreview,
              child: content,
            ),
          ),
        );
      },
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.colors});

  final RemmyColors colors;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_outlined,
              color: colors.textMuted,
              size: 30,
            ),
            SizedBox(height: 6),
            Text(
              l.imageUnavailable,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePaused extends StatelessWidget {
  const _ImagePaused({required this.colors, required this.onLoad});

  final RemmyColors colors;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: InkWell(
          onTap: onLoad,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.image_outlined,
                  size: 26,
                  color: colors.textMuted,
                ),
                SizedBox(height: 6),
                Text(
                  l.imageNotLoaded,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  l.tapToLoad,
                  style: TextStyle(
                    color: colors.textFaint,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen image viewer: pinch/double-tap zoom, tap to toggle chrome,
/// download and copy-link actions, alt-text caption.
class ImagePreviewScreen extends StatefulWidget {
  const ImagePreviewScreen({
    super.key,
    required this.imageUrl,
    this.altText,
  });

  final String imageUrl;
  final String? altText;

  @override
  State<ImagePreviewScreen> createState() => _ImagePreviewScreenState();
}

class _ImagePreviewScreenState extends State<ImagePreviewScreen> {
  final TransformationController _controller = TransformationController();
  bool _showChrome = true;
  bool _downloading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDoubleTap(TapDownDetails details) {
    final scale = _controller.value.getMaxScaleOnAxis();
    if (scale > 1.1) {
      _controller.value = Matrix4.identity();
      return;
    }
    const zoom = 2.5;
    final point = details.localPosition;
    _controller.value = Matrix4.identity()
      ..translateByDouble(
        -point.dx * (zoom - 1),
        -point.dy * (zoom - 1),
        0,
        1,
      )
      ..scaleByDouble(zoom, zoom, zoom, 1);
  }

  Future<void> _download() async {
    final l = AppLocalizations.of(context);
    if (_downloading) return;
    setState(() => _downloading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final folder = maybeSettings(context)?.downloadFolder ?? 'remmy';
      final saved = await downloadImage(widget.imageUrl,
          folder: folder, localizations: l);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            saved.startsWith('content://')
                ? l.savedToGallery
                : l.savedToPath(saved),
          ),
        ),
      );
    } on Object {
      messenger.showSnackBar(
        SnackBar(content: Text(l.downloadFailed)),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _copyLink() {
    final l = AppLocalizations.of(context);
    Clipboard.setData(ClipboardData(text: widget.imageUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.imageLinkCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final alt = widget.altText;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _showChrome
          ? AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: Text(
                alt == null || alt.isEmpty ? l.imageTitle : alt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: l.copyImageLink,
                  onPressed: _copyLink,
                  icon: Icon(Icons.link_rounded),
                ),
                IconButton(
                  tooltip: l.downloadImageAction,
                  onPressed: _downloading ? null : _download,
                  icon: _downloading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(Icons.download_rounded),
                ),
              ],
            )
          : null,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _showChrome = !_showChrome),
              onDoubleTapDown: _onDoubleTap,
              child: InteractiveViewer(
                transformationController: _controller,
                minScale: 0.8,
                maxScale: 5,
                child: Center(
                  child: CachedNetworkImage(
                    imageUrl: widget.imageUrl,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    placeholder: (context, url) => CircularProgressIndicator(),
                    errorWidget: (context, url, error) => Text(
                      l.imageUnavailable,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_showChrome && alt != null && alt.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                color: Colors.black.withValues(alpha: 0.55),
                child: Text(
                  alt,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
