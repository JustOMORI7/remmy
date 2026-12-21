import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/app.dart';
import 'package:remmy/core/settings/settings_controller.dart';
import 'package:remmy/widgets/markdown_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e/fake_lemmy_server.dart';

/// Regression guard: long-press text selection must not paint a
/// full-screen veil. `flutter_markdown`'s own selectable spans use stock
/// Flutter Material widgets that don't resolve this app's material_ui
/// localizations/theme; selectable markdown instead wraps plain markdown in
/// material_ui's SelectionArea and titles use SelectableText, both with the
/// default Flutter/material_ui selection UI.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'instance_url': 'https://lemmy.test',
      'onboarding_complete': true,
      'locale_code': '',
    });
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
  }

  Future<void> expectNoVeil(WidgetTester tester) async {
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    var veilFound = false;
    for (final element in find
        .byWidgetPredicate((w) => w.runtimeType.toString() == 'Material')
        .evaluate()) {
      final ro = element.renderObject;
      if (ro is! RenderBox) continue;
      final size = ro.size;
      if (size.width >= screen.width * 0.95 &&
          size.height >= screen.height * 0.95) {
        final widget = element.widget;
        bool isCanvas = false;
        try {
          isCanvas = (widget as dynamic).type.toString().contains('canvas');
        } on Object {
          isCanvas = false;
        }
        if (!isCanvas) veilFound = true;
      }
    }
    expect(veilFound, isFalse,
        reason: 'full-screen selection veil must not be painted');
  }

  testWidgets('markdown selection shows a small pill and no veil',
      (tester) async {
    await pumpApp(tester);

    final nav = Navigator.of(tester.element(find.byType(Scaffold).last));
    nav.push(
      MaterialPageRoute(
        builder: (context) => const Scaffold(
          body: MarkdownView(
            data: 'Selectable body words here for veil check ok',
            instanceBase: 'https://lemmy.test',
            selectable: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final box = tester.renderObject<RenderBox>(
      find.textContaining('Selectable').first,
    );
    final center = box.localToGlobal(box.size.center(Offset.zero));
    await tester.longPressAt(center);
    await tester.pump(const Duration(milliseconds: 800));

    await expectNoVeil(tester);

    // Remmy's floating pill offers Copy without any veil, and is small.
    expect(find.text('Copy'), findsWidgets);
    final pill = find
        .ancestor(of: find.text('Copy').last, matching: find.byType(Material))
        .first;
    final pillSize = tester.getSize(pill);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(pillSize.width, lessThan(screen.width * 0.9));
  });

  testWidgets('post title SelectableText selection shows small pill, no veil',
      (tester) async {
    await pumpApp(tester);

    final nav = Navigator.of(tester.element(find.byType(Scaffold).last));
    nav.push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          body: Center(
            child: SelectableText(
              'Selectable post title',
              style: TextStyle(fontSize: 20),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final box = tester.renderObject<RenderBox>(
      find.textContaining('Selectable post title').first,
    );
    final center = box.localToGlobal(box.size.center(Offset.zero));
    await tester.longPressAt(center);
    await tester.pump(const Duration(milliseconds: 800));

    await expectNoVeil(tester);

    // Handles/menu appear; Copy option is present.
    expect(find.text('Copy'), findsWidgets);
    final pill = find
        .ancestor(of: find.text('Copy').last, matching: find.byType(Material))
        .first;
    final pillSize = tester.getSize(pill);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(pillSize.width, lessThan(screen.width * 0.9));
  });
}
