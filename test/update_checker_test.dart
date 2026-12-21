import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/core/updates/update_checker.dart';
import 'package:remmy/core/updates/update_dialog.dart';
import 'package:remmy/l10n/app_localizations.dart';

String _releaseJson({
  required String tag,
  String? apkUrl,
  String body = 'bug fixes',
}) {
  return jsonEncode({
    'tag_name': tag,
    'name': 'remmy $tag',
    'body': body,
    'html_url': 'https://github.com/JustOMORI7/remmy/releases/tag/$tag',
    'assets': [
      if (apkUrl != null) {'name': 'remmy.apk', 'browser_download_url': apkUrl},
    ],
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('compareVersions', () {
    test('numeric segment comparison', () {
      expect(compareVersions('1.2.10', '1.2.9'), greaterThan(0));
      expect(compareVersions('1.2.5', '1.2.5'), 0);
      expect(compareVersions('v1.2.5', '1.2.4'), greaterThan(0));
      expect(compareVersions('1.3', '1.2.9'), greaterThan(0));
      expect(compareVersions('1.2.5', '1.2.5+4'), 0);
    });

    test('release outranks prerelease of the same version', () {
      expect(compareVersions('1.2.5', '1.2.5-beta'), greaterThan(0));
      expect(compareVersions('1.2.5-beta', '1.2.5'), lessThan(0));
    });
  });

  group('UpdateChecker', () {
    test('newer release returns info with the APK asset url', () async {
      Uri? seenUri;
      final client = MockClient((request) async {
        seenUri = request.url;
        return http.Response(
          _releaseJson(
            tag: 'v1.2.6',
            apkUrl: 'https://github.com/x/remmy.apk',
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final checker = UpdateChecker(client: client, currentVersion: '1.2.5');

      final info = await checker.checkLatest();

      expect(seenUri.toString(),
          'https://api.github.com/repos/JustOMORI7/remmy/releases/latest');
      expect(info, isNotNull);
      expect(info!.version, '1.2.6');
      expect(info.downloadUrl, 'https://github.com/x/remmy.apk');
      expect(info.notes, 'bug fixes');
    });

    test('same or older version returns null', () async {
      for (final tag in ['v1.2.5', 'v1.2.0', 'v0.9.0']) {
        final client =
            MockClient((_) async => http.Response(_releaseJson(tag: tag), 200));
        final checker = UpdateChecker(client: client, currentVersion: '1.2.5');
        expect(await checker.checkLatest(), isNull, reason: tag);
      }
    });

    test('no release (404) and malformed bodies return null', () async {
      final notFound = MockClient((_) async => http.Response('{}', 404));
      expect(
        await UpdateChecker(client: notFound, currentVersion: '1.2.5')
            .checkLatest(),
        isNull,
      );
      final garbage = MockClient((_) async => http.Response('not json', 200));
      expect(
        await UpdateChecker(client: garbage, currentVersion: '1.2.5')
            .checkLatest(),
        isNull,
      );
    });

    test('falls back to the release page when no APK asset exists', () async {
      final client = MockClient(
        (_) async => http.Response(_releaseJson(tag: 'v2.0.0'), 200),
      );
      final info = await UpdateChecker(client: client, currentVersion: '1.2.5')
          .checkLatest();
      expect(info!.downloadUrl, info.releaseUrl);
      expect(info.downloadUrl,
          'https://github.com/JustOMORI7/remmy/releases/tag/v2.0.0');
    });
  });

  testWidgets('update dialog shows version, notes and actions', (tester) async {
    var laterCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: UpdateAvailableDialog(
          info: const UpdateInfo(
            version: '1.2.6',
            name: 'remmy v1.2.6',
            notes:
                '**Bold** feature\n\n- first item\n- second item\n\n[Release page](https://github.com/JustOMORI7/remmy/releases)',
            releaseUrl: 'https://example.com/release',
            downloadUrl: 'https://example.com/remmy.apk',
          ),
          onLater: () => laterCalled = true,
        ),
        // Dialog is normally shown via showDialog; hosting it directly in
        // `home` renders the same AlertDialog content.
      ),
    );
    await tester.pump();

    expect(find.textContaining('1.2.6'), findsWidgets);
    expect(find.textContaining('Bold'), findsWidgets);
    expect(find.textContaining('**'), findsNothing,
        reason: 'markdown markers must be rendered, not shown raw');
    expect(find.textContaining('first item'), findsWidgets);
    expect(find.textContaining('Release page'), findsWidgets);
    expect(find.text('Later'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);

    await tester.tap(find.text('Later'));
    expect(laterCalled, isTrue);
  });
}
