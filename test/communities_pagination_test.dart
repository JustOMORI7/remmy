import 'package:flutter_test/flutter_test.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/data/models/community.dart';
import 'package:remmy/data/models/enums.dart';
import 'package:remmy/data/models/responses.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';

CommunityView _community(int id) {
  return CommunityView.fromJson({
    'community': {
      'id': id,
      'name': 'c$id',
      'title': 'Community $id',
      'actor_id': 'https://example.com/c/c$id',
    },
    'counts': {'subscribers': id * 10},
    'subscribed': 'Subscribed',
  });
}

class _PagedRepo extends LemmyRepository {
  _PagedRepo(this.pages) : super(ApiClient());

  final List<List<CommunityView>> pages;
  final List<int> requestedPages = [];

  @override
  Future<CommunityPage> listCommunities({
    PostListingType listingType = PostListingType.all,
    PostSortType sort = PostSortType.hot,
    int page = 1,
    int limit = 20,
    bool bypassCache = false,
  }) async {
    requestedPages.add(page);
    if (page < 1 || page > pages.length) {
      return const CommunityPage(communities: []);
    }
    return CommunityPage(communities: pages[page - 1]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('subscribed communities paginate past the first page', () async {
    final repo = _PagedRepo([
      [_community(1), _community(2)],
      [_community(3), _community(2)], // duplicate id across pages
      [_community(4)],
    ]);

    final result = await repo.getSubscribedCommunities(limit: 2);

    expect(repo.requestedPages, [1, 2, 3]);
    expect(
      result.communities.map((c) => c.community.id),
      [1, 2, 3, 4],
    );
  });

  test('subscribed communities stop at a short first page', () async {
    final repo = _PagedRepo([
      [_community(7)],
    ]);

    final result = await repo.getSubscribedCommunities(limit: 50);

    expect(repo.requestedPages, [1]);
    expect(result.communities.map((c) => c.community.id), [7]);
  });
}
