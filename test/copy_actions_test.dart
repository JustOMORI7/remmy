import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remmy/data/models/post.dart';
import 'package:remmy/l10n/app_localizations.dart';
import 'package:remmy/widgets/post_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

PostView _post({String name = 'Hello title', String body = 'Hello body'}) {
  return PostView.fromJson({
    'post': {
      'id': 1,
      'name': name,
      'body': body,
      'creator_id': 2,
      'community_id': 3,
      'published': '2026-01-01T00:00:00Z',
    },
    'creator': {
      'id': 2,
      'name': 'alice',
      'actor_id': 'https://lemmy.test/u/alice',
      'published': '2026-01-01T00:00:00Z',
    },
    'community': {
      'id': 3,
      'name': 'tech',
      'title': 'Tech',
      'actor_id': 'https://lemmy.test/c/tech',
      'published': '2026-01-01T00:00:00Z',
    },
    'counts': {'comments': 0, 'score': 0, 'upvotes': 0, 'downvotes': 0},
    'my_vote': 0,
    'saved': false,
    'subscribed': 'NotSubscribed',
    'read': false,
  });
}

Widget _app(PostView post) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: PostCard(
        post: post,
        onOpen: () {},
        onComments: () {},
      ),
    ),
  );
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('post menu copies title and body with feedback', (tester) async {
    String? clipboard;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });

    await tester.pumpWidget(_app(_post()));
    await tester.pump();
    await _openMenu(tester);

    expect(find.text('Copy title'), findsOneWidget);
    expect(find.text('Copy body'), findsOneWidget);

    await tester.tap(find.text('Copy title'));
    await tester.pumpAndSettle();
    expect(clipboard, 'Hello title');
    expect(find.text('Title copied'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await _openMenu(tester);
    await tester.tap(find.text('Copy body'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(clipboard, 'Hello body');
    expect(find.text('Body copied'), findsOneWidget);
  });

  testWidgets('Copy body hidden for image-only post (empty body)',
      (tester) async {
    await tester.pumpWidget(_app(_post(body: '   ')));
    await tester.pump();
    await _openMenu(tester);
    expect(find.text('Copy title'), findsOneWidget);
    expect(find.text('Copy body'), findsNothing);
  });
}
