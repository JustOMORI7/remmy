import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/app_version.dart';

/// A newer GitHub release of remmy with its download link.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.name,
    required this.notes,
    required this.releaseUrl,
    required this.downloadUrl,
  });

  /// Version without the `v` prefix, e.g. `1.2.6`.
  final String version;
  final String name;
  final String notes;
  final String releaseUrl;

  /// Direct APK asset URL when the release ships one, else [releaseUrl].
  final String downloadUrl;
}

/// Compares dotted versions (`1.2.10` > `1.2.9`). A leading `v` and build
/// suffix (`+4`) are ignored; a bare release outranks a `-pre` suffix of the
/// same numeric version.
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final core = v.trim().replaceFirst(RegExp(r'^v'), '').split('+').first;
    return core
        .split('-')
        .first
        .split('.')
        .map((s) => int.tryParse(s) ?? 0)
        .toList();
  }

  bool hasPre(String v) =>
      v.trim().replaceFirst(RegExp(r'^v'), '').split('+').first.contains('-');

  final pa = parts(a);
  final pb = parts(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  if (hasPre(a) != hasPre(b)) return hasPre(a) ? -1 : 1;
  return 0;
}

/// Checks the GitHub releases page of this repository for a newer version.
/// Sends only a generic User-Agent — no account or device identifiers.
class UpdateChecker {
  UpdateChecker({http.Client? client, String? currentVersion})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _currentVersion = currentVersion;

  static const String _repo = 'JustOMORI7/remmy';

  final http.Client _client;
  final bool _ownsClient;
  final String? _currentVersion;

  void close() {
    if (_ownsClient) _client.close();
  }

  Future<UpdateInfo?> checkLatest() async {
    try {
      final uri = Uri.https('api.github.com', '/repos/$_repo/releases/latest');
      final response = await _client.get(
        uri,
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'remmy-app',
        },
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final tag = decoded['tag_name'];
      if (tag is! String || tag.trim().isEmpty) return null;
      final version = tag.trim().replaceFirst(RegExp(r'^v'), '');
      final current = _currentVersion ?? currentAppVersion;
      if (compareVersions(version, current) <= 0) return null;

      final htmlUrl = decoded['html_url'] as String? ?? '';
      String downloadUrl = htmlUrl;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = (asset['name'] as String? ?? '').toLowerCase();
            final url = asset['browser_download_url'] as String?;
            if (name.endsWith('.apk') && url != null && url.isNotEmpty) {
              downloadUrl = url;
              break;
            }
          }
        }
      }
      return UpdateInfo(
        version: version,
        name: (decoded['name'] as String?)?.trim().isNotEmpty == true
            ? decoded['name'] as String
            : version,
        notes: decoded['body'] as String? ?? '',
        releaseUrl: htmlUrl,
        downloadUrl: downloadUrl,
      );
    } on Object {
      return null;
    }
  }
}
