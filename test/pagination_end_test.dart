import 'package:flutter_test/flutter_test.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/core/api/api_exception.dart';
import 'package:remmy/core/storage/preferences_store.dart';
import 'package:remmy/core/storage/secure_token_store.dart';
import 'package:remmy/data/models/enums.dart';
import 'package:remmy/data/models/post.dart';
import 'package:remmy/data/models/responses.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';
import 'package:remmy/features/home/post_feed_controller.dart';
import 'package:remmy/features/shell/session_controller.dart';

PostView _post(int id) {
  return PostView.fromJson({
    'post': {
      'id': id,
      'name': 'post $id',
      'creator_id': 1,
      'community_id': 2,
      'ap_id': 'https://example.com/post/$id',
      'published': '2026-01-01T00:00:00Z',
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
    },
    'counts': {'comments': 0, 'score': 0, 'upvotes': 0, 'downvotes': 0},
  });
}

class _FakeRepo extends LemmyRepository {
  _FakeRepo() : super(ApiClient());

  int calls = 0;

  @override
  Future<PostPage> getPosts({
    PostListingType listingType = PostListingType.all,
    PostSortType sort = PostSortType.hot,
    int page = 1,
    int limit = 20,
    int? communityId,
    bool savedOnly = false,
    String? pageCursor,
  }) async {
    calls++;
    if (calls == 1) {
      return PostPage(posts: [_post(1)], nextCursor: 'C1');
    }
    throw const ApiException('couldnt_get_posts', statusCode: 400);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isEndOfListError detects the Lemmy pagination error', () {
    expect(
      isEndOfListError(
          const ApiException('couldnt_get_posts', statusCode: 400)),
      isTrue,
    );
    expect(isEndOfListError(Exception('boom')), isFalse);
    expect(
      isEndOfListError(const ApiException('other', statusCode: 500)),
      isFalse,
    );
  });

  test('feed loadMore treats couldnt_get_posts as a clean end', () async {
    final repo = _FakeRepo();
    final api = ApiClient();
    final session = SessionController(
      repository: repo,
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: const SecureTokenStore(),
    );
    final controller = PostFeedController(
      repository: repo,
      session: session,
      listingType: PostListingType.all,
      pageSize: 1,
    );

    await controller.loadInitial();
    expect(controller.posts.map((p) => p.post.id), [1]);
    expect(controller.hasMore, isTrue);

    await controller.loadMore();
    expect(controller.hasMore, isFalse);
    expect(controller.loadMoreError, isNull);
    expect(controller.posts.map((p) => p.post.id), [1]);

    controller.dispose();
    session.dispose();
    api.close();
  });
}
