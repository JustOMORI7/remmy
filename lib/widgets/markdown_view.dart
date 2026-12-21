import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/settings/settings_controller.dart';
import '../core/theme/app_colors.dart';
import 'post_media.dart';

void _openImagePreview(BuildContext context, Uri uri, String? alt) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ImagePreviewScreen(
        imageUrl: uri.toString(),
        altText: alt,
      ),
    ),
  );
}

class LinkHandler {
  const LinkHandler._();

  static Future<void> open(
    BuildContext context,
    String? href, {
    required String instanceBase,
  }) async {
    final l = AppLocalizations.of(context);
    if (href == null || href.trim().isEmpty) return;
    final resolved = _resolve(href.trim(), instanceBase);
    final uri = Uri.tryParse(resolved);
    if (uri == null ||
        !(uri.scheme == 'https' ||
            uri.scheme == 'http' ||
            uri.scheme == 'mailto')) {
      _notify(context, l.linkTypeUnsupported);
      return;
    }
    var launched = false;
    if (uri.scheme == 'https' || uri.scheme == 'http') {
      try {
        launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } on Object {
        launched = false;
      }
    }
    if (!launched) {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!launched && context.mounted) {
      _notify(context, l.couldNotOpenLink);
    }
  }

  static String _resolve(String href, String instanceBase) {
    if (href.startsWith('#')) return instanceBase;
    if (href.startsWith('//')) return 'https:$href';
    if (href.startsWith('/')) return '$instanceBase$href';
    if (!href.contains('://') && !href.startsWith('mailto:')) {
      return '$instanceBase/$href';
    }
    return href;
  }

  static void _notify(BuildContext context, String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

/// Safe markdown renderer for untrusted federated content.
///
/// Images inside markdown are never loaded automatically; they render as a
/// link placeholder that requires an explicit tap. This prevents tracking
/// pixels and unexpected media (including unlabeled sensitive content) from
/// loading in feeds.
class MarkdownView extends StatelessWidget {
  const MarkdownView({
    super.key,
    required this.data,
    required this.instanceBase,
    this.selectable = false,
    this.compact = false,
  });

  final String data;
  final String instanceBase;
  final bool selectable;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final base = Theme.of(context).textTheme;
    final bodyStyle = (compact ? base.bodySmall : base.bodyMedium)?.copyWith(
      color:
          compact ? context.colors.textSecondary : context.colors.textSecondary,
      height: 1.5,
    );

    // NOTE: do not enable flutter_markdown's own `selectable` spans:
    // they build stock SelectableText whose Android toolbar (via the
    // material_ui fork) can paint a full-screen veil. SelectionArea
    // below provides the same long-press semantics safely.
    final body = MarkdownBody(
      data: data,
      selectable: false,
      shrinkWrap: true,
      fitContent: true,
      onTapLink: (text, href, title) {
        LinkHandler.open(context, href, instanceBase: instanceBase);
      },
      sizedImageBuilder: (config) {
        final uri = config.uri;
        final alt = config.alt;
        final host = uri.host.isEmpty ? 'link' : uri.host;
        final inline = maybeSettings(context)?.inlineMarkdownImages ?? false;
        if (inline && (uri.scheme == 'https' || uri.scheme == 'http')) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: GestureDetector(
              onTap: () => _openImagePreview(context, uri, alt),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: CachedNetworkImage(
                    imageUrl: uri.toString(),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    placeholder: (context, url) => Container(
                      height: 120,
                      color:
                          AppColors.avatarPalette.first.withValues(alpha: 0.2),
                      alignment: Alignment.center,
                      child: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.colors.surfaceRaised,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.colors.border),
                      ),
                      child: Text(
                        alt == null || alt.isEmpty
                            ? l.imageOn(host)
                            : 'Image: $alt',
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _openImagePreview(context, uri, alt),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: context.colors.surfaceRaised,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 17,
                    color: context.colors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      alt == null || alt.isEmpty
                          ? l.imageOnHost(host)
                          : l.imageAlt(alt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      styleSheet: MarkdownStyleSheet(
        p: bodyStyle,
        pPadding: EdgeInsets.zero,
        a: bodyStyle?.copyWith(
          color: context.colors.accent,
          decoration: TextDecoration.underline,
          decorationColor: context.colors.accent.withValues(alpha: 0.5),
        ),
        strong: bodyStyle?.copyWith(
          color: context.colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        em: bodyStyle?.copyWith(fontStyle: FontStyle.italic),
        del: bodyStyle?.copyWith(decoration: TextDecoration.lineThrough),
        blockquote: bodyStyle?.copyWith(
          color: context.colors.textMuted,
          fontStyle: FontStyle.italic,
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: context.colors.borderStrong, width: 3),
          ),
        ),
        blockquotePadding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
        code: TextStyle(
          color: context.colors.textPrimary,
          fontSize: 12,
          fontFamily: 'monospace',
          backgroundColor: context.colors.surfaceRaised,
        ),
        codeblockDecoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.colors.border),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        h1: base.titleLarge,
        h1Padding: EdgeInsets.zero,
        h2: base.titleMedium,
        h2Padding: EdgeInsets.zero,
        h3: base.titleSmall,
        h3Padding: EdgeInsets.zero,
        h4: base.bodyLarge,
        h4Padding: EdgeInsets.zero,
        h5: base.bodyMedium,
        h5Padding: EdgeInsets.zero,
        h6: base.bodySmall,
        h6Padding: EdgeInsets.zero,
        img: bodyStyle,
        checkbox: (bodyStyle ?? const TextStyle()).copyWith(
          color: context.colors.accent,
          fontSize: 13,
        ),
        listIndent: 20,
        listBullet: bodyStyle,
        listBulletPadding: const EdgeInsets.only(right: 6),
        tableHead: TextStyle(
          color: context.colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        tableBody: bodyStyle,
        tableHeadAlign: TextAlign.center,
        tablePadding: const EdgeInsets.only(bottom: 4),
        tableBorder: TableBorder.all(color: context.colors.border),
        tableColumnWidth: const FlexColumnWidth(),
        tableCellsPadding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        tableCellsDecoration: const BoxDecoration(),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.colors.border)),
        ),
        blockSpacing: compact ? 6 : 8,
      ),
    );
    if (!selectable) return body;
    // Default material_ui/Flutter selection handles and context menu.
    return SelectionArea(child: body);
  }
}

/// Lightweight plain-text preview for feed cards.
String plainTextPreview(String markdown, {int maxLength = 320}) {
  var text = markdown
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]*\)'),
        (match) => match.group(1) ?? '',
      )
      .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*>\s?', multiLine: true), '')
      .replaceAll(RegExp(r'[*_~`]{1,3}'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  if (text.length > maxLength) {
    text = '${text.substring(0, maxLength).trimRight()}…';
  }
  return text;
}
