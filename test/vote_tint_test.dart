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

Color? _pillColor(WidgetTester tester) {
  final containers = tester
      .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
      .toList();
  for (final container in containers) {
    final deco = container.decoration as BoxDecoration?;
    final color = deco?.color;
    if (color != null && deco!.borderRadius == BorderRadius.circular(19)) {
      return color;
    }
  }
  return null;
}

void main() {
  testWidgets('VotePill tint follows active vote state', (tester) async {
    var vote = 0;
    await tester.pumpWidget(_app(
      VotePill(score: 5, myVote: 0, onVote: (v) => vote = v),
    ));
    await tester.pump();
    final inactive = _pillColor(tester);
    expect(inactive!.a, 1.0); // opaque surfaceRaised, no tint

    await tester.pumpWidget(_app(
      VotePill(score: 6, myVote: 1, onVote: (v) => vote = v),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    final up = _pillColor(tester);
    expect(up, isNotNull);
    expect(up!.a, closeTo(0.18, 0.01));

    await tester.pumpWidget(_app(
      VotePill(score: 4, myVote: -1, onVote: (v) => vote = v),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    final down = _pillColor(tester);
    expect(down, isNotNull);
    expect(down!.a, closeTo(0.18, 0.01));
    expect(down.r, isNot(closeTo(up.r, 0.01)),
        reason: 'downvote tint must differ from upvote tint');
    expect(vote, 0);
  });
}
