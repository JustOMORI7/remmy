import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/core/theme/remmy_colors.dart';
import 'package:remmy/l10n/app_localizations.dart';
import 'package:remmy/widgets/action_pills.dart';

Widget _app(Widget child) {
  final colors =
      RemmyColors.resolve(RemmyThemeId.ember, RemmyAccent.themeDefault);
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: colors.accent),
      extensions: [colors],
      scaffoldBackgroundColor: colors.background,
    ),
    home: Scaffold(body: Center(child: SizedBox(width: 160, child: child))),
  );
}

Color? _backdropColor(WidgetTester tester, int index) {
  final containers = tester
      .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
      .toList();
  final deco = containers[index].decoration as BoxDecoration?;
  return deco?.color;
}

void main() {
  testWidgets('VotePill tint follows active vote state', (tester) async {
    var vote = 0;
    await tester.pumpWidget(_app(
      VotePill(score: 5, myVote: 0, onVote: (v) => vote = v),
    ));
    await tester.pump();
    expect(_backdropColor(tester, 0), Colors.transparent);
    expect(_backdropColor(tester, 1), Colors.transparent);

    await tester.pumpWidget(_app(
      VotePill(score: 6, myVote: 1, onVote: (v) => vote = v),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    final up = _backdropColor(tester, 0);
    expect(up, isNotNull);
    expect(up!.a, closeTo(0.14, 0.01));
    expect(_backdropColor(tester, 1), Colors.transparent);

    await tester.pumpWidget(_app(
      VotePill(score: 4, myVote: -1, onVote: (v) => vote = v),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_backdropColor(tester, 0), Colors.transparent);
    final down = _backdropColor(tester, 1);
    expect(down, isNotNull);
    expect(down!.a, closeTo(0.14, 0.01));
    expect(vote, 0);
  });
}
