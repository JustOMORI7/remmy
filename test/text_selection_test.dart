import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/app.dart';
import 'package:remmy/core/settings/settings_controller.dart';
import 'package:remmy/widgets/markdown_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e/fake_lemmy_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'instance_url': 'https://lemmy.test',
      'onboarding_complete': true,
      'locale_code': '',
    });
  });

  testWidgets('selectable MarkdownView supports long-press selection',
      (tester) async {
    final settings = SettingsController();
    await settings.load();
    final server = FakeLemmyServer();

    await tester.pumpWidget(
      RemmyApp(
        settings: settings,
        httpClient: server.createClient(),
        tokenStore: InMemoryTokenStore('test-jwt-token'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    final nav = Navigator.of(tester.element(find.byType(Scaffold).last));
    // Push a route hosting selectable markdown inside the real app shell.
    nav.push(
      MaterialPageRoute(
        builder: (context) => const Scaffold(
          body: MarkdownView(
            data: 'Selectable body words here',
            instanceBase: 'https://lemmy.test',
            selectable: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Selectable body'), findsWidgets);

    // flutter_markdown selectable mode builds SelectableText.rich spans
    // (from flutter/material, not the material_ui fork), so match by
    // runtime type name rather than byType.
    final selectable = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'SelectableText',
    );
    expect(selectable, findsWidgets);
  });

  testWidgets('non-selectable MarkdownView has no SelectableText',
      (tester) async {
    final settings = SettingsController();
    await settings.load();
    final server = FakeLemmyServer();

    await tester.pumpWidget(
      RemmyApp(
        settings: settings,
        httpClient: server.createClient(),
        tokenStore: InMemoryTokenStore('test-jwt-token'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    final nav = Navigator.of(tester.element(find.byType(Scaffold).last));
    nav.push(
      MaterialPageRoute(
        builder: (context) => const Scaffold(
          body: MarkdownView(
            data: 'Plain body words',
            instanceBase: 'https://lemmy.test',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'SelectableText',
      ),
      findsNothing,
    );
  });
}
