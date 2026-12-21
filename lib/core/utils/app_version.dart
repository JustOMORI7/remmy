import 'package:package_info_plus/package_info_plus.dart';

String _cachedAppVersion = '1.4.0';

/// Loads the real package version once; call early from main().
Future<void> loadAppVersion() async {
  try {
    _cachedAppVersion = (await PackageInfo.fromPlatform()).version;
  } on Object {
    // Keep the fallback above.
  }
}

/// The running app's version XX, without any `v` prefix.
String get currentAppVersion => _cachedAppVersion;
