import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:remmy/core/settings/settings_controller.dart';
import 'package:remmy/core/theme/app_theme.dart';
import 'package:remmy/core/theme/remmy_colors.dart';
import 'package:remmy/data/models/post.dart';
import 'package:remmy/l10n/app_localizations.dart';
import 'package:remmy/widgets/markdown_view.dart';
import 'package:remmy/widgets/post_card.dart';
import 'package:remmy/widgets/post_media.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

PostView _imagePost() {
  return PostView.fromJson({
    'post': {
      'id': 7,
      'name': 'A photo post',
      'creator_id': 1,
      'community_id': 2,
      'body': 'Body',
      'url': 'https://example.com/photo.jpg',
      'thumbnail_url': 'https://example.com/photo.jpg',
      'ap_id': 'https://example.com/post/7',
      'nsfw': false,
      'published': '2026-01-01T10:00:00Z',
      'url_content_type': 'image/jpeg',
    },
    'creator': {
      'id': 1,
      'name': 'alice',
      'actor_id': 'https://example.com/u/alice',
      'published': '2025-01-01T00:00:00Z',
    },
    'community': {
      'id': 2,
      'name': 'pics',
      'title': 'Pics',
      'actor_id': 'https://example.com/c/pics',
      'nsfw': false,
    },
    'counts': {'comments': 3, 'score': 10, 'upvotes': 12, 'downvotes': 2},
    'my_vote': 0,
    'saved': false,
    'image_details': {
      'link': 'https://example.com/photo.jpg',
      'width': 1600,
      'height': 900,
      'content_type': 'image/jpeg',
    },
  });
}

Widget _app(Widget child, SettingsController settings) {
  return ChangeNotifierProvider<SettingsController>.value(
    value: settings,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.build(RemmyColors.base(RemmyThemeId.ember)),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tapping feed media opens the in-app image viewer',
      (tester) async {
    final settings = SettingsController();
    await settings.load();
    var postOpened = false;
    await tester.pumpWidget(
      _app(
        PostCard(
          post: _imagePost(),
          onOpen: () => postOpened = true,
          onComments: () {},
          onVote: (_) {},
          onSave: () {},
        ),
        settings,
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(PostMedia).first);
    // Not pumpAndSettle: the preview shows a loading spinner for the
    // (blocked) test network image, which never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ImagePreviewScreen), findsOneWidget);
    expect(postOpened, isFalse);
  });

  testWidgets('tapping a markdown image opens the in-app viewer',
      (tester) async {
    final settings = SettingsController();
    await settings.load();
    await tester.pumpWidget(
      _app(
        const MarkdownView(
          data: 'Look ![cat](https://example.com/cat.jpg)',
          instanceBase: 'https://example.com',
        ),
        settings,
      ),
    );
    await tester.pump();

    expect(find.textContaining('Image: cat'), findsOneWidget);
    await tester.tap(find.textContaining('Image: cat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ImagePreviewScreen), findsOneWidget);
  });
}
