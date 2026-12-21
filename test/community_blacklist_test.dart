import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/core/storage/preferences_store.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';
import 'package:remmy/features/communities/communities_controller.dart';
import 'package:remmy/features/home/post_feed_controller.dart';
import 'package:remmy/features/shell/session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e/fake_lemmy_server.dart';

Map<String, dynamic> _postJson(int id, int communityId, String cname) => {
      'post': {
        'id': id,
        'name': 'Post $id',
        'body': 'Body $id',
        'creator_id': 2,
        'community_id': communityId,
        'published': '2026-01-01T00:00:00Z',
      },
      'creator': {
        'id': 2,
        'name': 'alice',
        'actor_id': 'https://lemmy.test/u/alice',
        'published': '2026-01-01T00:00:00Z',
      },
      'community': {
        'id': communityId,
        'name': cname,
        'title': cname,
        'actor_id': 'https://lemmy.test/c/$cname',
        'published': '2026-01-01T00:00:00Z',
      },
      'counts': {'comments': 0, 'score': id, 'upvotes': id, 'downvotes': 0},
      'my_vote': 0,
      'saved': false,
      'subscribed': 'NotSubscribed',
      'read': false,
    };

http.Response _json(int status, Map<String, dynamic> body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'instance_url': 'https://lemmy.test',
      'onboarding_complete': true,
    });
  });

  test('blacklist persists locally for anonymous user', () async {
    final api = ApiClient(httpClient: MockClient((_) async => _json(200, {})));
    final session = SessionController(
      repository: LemmyRepository(api),
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: InMemoryTokenStore(),
    );
    await session.bootstrap();
    final communities = CommunitiesController(
      repository: LemmyRepository(api),
      session: session,
    );
    await communities.loadFavorites();

    const summary = CommunitySummary(
      id: 42,
      name: 'spammy',
      title: 'Spammy',
      actorId: 'https://lemmy.test/c/spammy',
    );
    expect(await communities.blacklistCommunity(summary), isTrue);
    expect(communities.isBlacklisted(42), isTrue);

    // Fresh controller reloads from prefs.
    final reloaded = CommunitiesController(
      repository: LemmyRepository(api),
      session: session,
    );
    await reloaded.loadFavorites();
    expect(reloaded.isBlacklisted(42), isTrue);
    expect(reloaded.blacklistedCommunities.single.name, 'spammy');

    expect(await reloaded.removeFromBlacklist(42), isTrue);
    expect(reloaded.isBlacklisted(42), isFalse);
    session.dispose();
  });

  test('signed-in blacklist calls server block API', () async {
    Map<String, dynamic>? blockBody;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v3/community/block') {
        blockBody =
            jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
        return _json(200, {'blocked': blockBody!['block']});
      }
      if (path == '/api/v3/site') {
        return _json(200, {
          'version': '0.19.5',
          'site_view': {
            'site': {'id': 1, 'name': 'Lemmy Test'},
            'local_site': {'enable_nsfw': true},
            'counts': {'users': 1, 'posts': 0, 'comments': 0},
          },
          'my_user': {
            'local_user_view': {
              'local_user': {'id': 1, 'person_id': 1},
              'person': {
                'id': 1,
                'name': 'me',
                'actor_id': 'https://lemmy.test/u/me',
                'published': '2026-01-01T00:00:00Z',
              },
              'counts': {'post_count': 0, 'comment_count': 0},
            }
          },
        });
      }
      if (path == '/api/v3/user/unread_count') {
        return _json(200, {'replies': 0, 'mentions': 0, 'private_messages': 0});
      }
      if (path == '/api/v3/community/list') {
        return _json(200, {'communities': <dynamic>[]});
      }
      return _json(404, {'error': 'unhandled $path'});
    });
    final api = ApiClient(httpClient: client);
    final session = SessionController(
      repository: LemmyRepository(api),
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: InMemoryTokenStore('tok'),
    );
    await session.bootstrap();
    expect(session.isAuthenticated, isTrue);

    final communities = CommunitiesController(
      repository: LemmyRepository(api),
      session: session,
    );
    const summary = CommunitySummary(id: 7, name: 'bad', title: 'Bad');
    expect(await communities.blacklistCommunity(summary), isTrue);
    expect(blockBody, {'community_id': 7, 'block': true});
    expect(communities.isBlacklisted(7), isTrue);
    session.dispose();
  });

  test('feed fill-up skips a fully blacklisted first page', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      if (request.url.path == '/api/v3/site') {
        return _json(200, {
          'version': '0.19.5',
          'site_view': {
            'site': {'id': 1, 'name': 'Lemmy Test'},
            'local_site': {'enable_nsfw': true},
            'counts': {'users': 1, 'posts': 0, 'comments': 0},
          },
        });
      }
      if (request.url.path == '/api/v3/post/list') {
        final cursor = request.url.queryParameters['page_cursor'];
        final page = request.url.queryParameters['page'] ?? '1';
        if (cursor == null && page == '1') {
          return _json(200, {
            'posts': [_postJson(1, 99, 'spammy'), _postJson(2, 99, 'spammy')],
            'next_page': 'C2',
          });
        }
        return _json(200, {
          'posts': [_postJson(3, 5, 'tech'), _postJson(4, 5, 'tech')],
        });
        // (no next_page -> server exhausted)
      }
      return _json(404, {'error': 'unhandled'});
    });
    final api = ApiClient(httpClient: client);
    final repo = LemmyRepository(api);
    final session = SessionController(
      repository: repo,
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: InMemoryTokenStore(),
    );
    await session.bootstrap();

    final communities =
        CommunitiesController(repository: repo, session: session);
    await communities.loadFavorites();
    await communities.blacklistCommunity(
      const CommunitySummary(id: 99, name: 'spammy', title: 'Spammy'),
    );

    final feed = PostFeedController(
      repository: repo,
      session: session,
      communities: communities,
      pageSize: 2,
    );
    await feed.loadInitial();

    // First page was fully blacklisted; fill-up fetched page 2.
    expect(requests, greaterThanOrEqualTo(3)); // site probe(s) + 2 post pages
    expect(feed.posts.map((p) => p.post.id), [3, 4]);
    // Second page was full-size, so hasMore stays optimistic until the
    // next load proves the server exhausted (existing controller rule).
    expect(feed.hasMore, isTrue);
    feed.dispose();
    session.dispose();
  });
}
