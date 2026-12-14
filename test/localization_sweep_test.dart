import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/app.dart';
import 'package:remmy/core/settings/settings_controller.dart';
import 'package:remmy/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e/fake_lemmy_server.dart';

/// Regression guard for the full-localization sweep: previously-hardcoded
/// English strings must now come from the ARB files in every locale.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Settings appearance strings are localized (fr)', (tester) async {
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

    final nav = Navigator.of(tester.element(find.byType(Scaffold).last));
    nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    await tester.pumpAndSettle();

    await settings.setLocaleCode('fr');
    await tester.pumpAndSettle();

    // Open Appearance (palette row).
    await tester.tap(find.byIcon(Icons.palette_outlined).first);
    await tester.pumpAndSettle();

    // French translations of the formerly-hardcoded slider/switch labels.
    expect(find.text('Coins des cartes'), findsWidgets);
    expect(find.text('Espacement des cartes'), findsWidgets);
    expect(find.text('Card roundness'), findsNothing);
    expect(find.text('Card spacing'), findsNothing);
    expect(find.text('Community avatars in feed'), findsNothing);
  });
}
