import 'package:flutter_test/flutter_test.dart';
import 'package:remmy/data/models/comment.dart';
import 'package:remmy/data/models/filter_rule.dart';
import 'package:remmy/data/models/post.dart';
import 'package:remmy/features/communities/communities_controller.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';
import 'package:remmy/core/storage/preferences_store.dart';
import 'package:remmy/features/shell/session_controller.dart';
import 'package:http/testing.dart';
import 'e2e/fake_lemmy_server.dart';
import 'package:shared_preferences/shared_preferences.dart';

PostView _post({
  String name = 'Hello world',
  String body = 'A friendly body',
  int creatorId = 2,
  int communityId = 3,
}) {
  return PostView.fromJson({
    'post': {
      'id': 1,
      'name': name,
      'body': body,
      'creator_id': creatorId,
      'community_id': communityId,
      'published': '2026-01-01T00:00:00Z',
    },
    'creator': {
      'id': creatorId,
      'name': 'alice',
      'actor_id': 'https://lemmy.test/u/alice',
      'published': '2026-01-01T00:00:00Z',
    },
    'community': {
      'id': communityId,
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

CommentView _comment({String content = 'Nice post', int creatorId = 2}) {
  return CommentView.fromJson({
    'comment': {
      'id': 10,
      'creator_id': creatorId,
      'post_id': 1,
      'content': content,
      'path': '0.10',
      'published': '2026-01-01T00:00:00Z',
    },
    'creator': {
      'id': creatorId,
      'name': 'alice',
      'actor_id': 'https://lemmy.test/u/alice',
      'published': '2026-01-01T00:00:00Z',
    },
    'post': {
      'id': 1,
      'name': 'Hello world',
      'body': 'A friendly body',
      'creator_id': 2,
      'community_id': 3,
      'published': '2026-01-01T00:00:00Z',
    },
    'community': {
      'id': 3,
      'name': 'tech',
      'title': 'Tech',
      'actor_id': 'https://lemmy.test/c/tech',
      'published': '2026-01-01T00:00:00Z',
    },
    'counts': {'score': 0, 'upvotes': 0, 'downvotes': 0},
    'my_vote': 0,
    'saved': false,
    'creator_blocked': false,
  });
}

void main() {
  group('FilterRule JSON', () {
    test('keyword rule round-trips with target', () {
      const rule = FilterRule(
        id: 'r1',
        type: FilterRuleType.keyword,
        pattern: 'crypto',
        target: FilterRuleTarget.posts,
      );
      final restored = FilterRule.fromJson(rule.toJson());
      expect(restored.type, FilterRuleType.keyword);
      expect(restored.pattern, 'crypto');
      expect(restored.target, FilterRuleTarget.posts);
      expect(restored.appliesToPosts, isTrue);
      expect(restored.appliesToComments, isFalse);
    });

    test('community rule round-trips', () {
      const rule = FilterRule(
        id: 'community-9',
        type: FilterRuleType.community,
        communityId: 9,
        communityName: 'spammy',
        communityTitle: 'Spammy',
      );
      final restored = FilterRule.fromJson(rule.toJson());
      expect(restored.communityId, 9);
      expect(restored.displayTitle, 'c/spammy');
    });

    test('invalid regex validation kinds', () {
      expect(validateRegexPattern(''), 'empty');
      expect(validateRegexPattern('  '), 'empty');
      expect(validateRegexPattern('[unclosed'), 'invalid');
      expect(validateRegexPattern('a' * 501), 'tooLong');
      expect(validateRegexPattern(r'^\[removed\]'), isNull);
    });

    test('compileTextRule returns null for invalid regex', () {
      const rule = FilterRule(
        id: 'rx-bad',
        type: FilterRuleType.regex,
        pattern: '[bad',
      );
      expect(compileTextRule(rule), isNull);
    });
  });

  group('compiled matching', () {
    test('keyword is case-insensitive on posts (title+body)', () {
      final compiled = compileTextRule(
        const FilterRule(
          id: 'k',
          type: FilterRuleType.keyword,
          pattern: 'CRYPTO',
        ),
      )!;
      expect(compiled.matchesPosts('my Crypto post', 'hello'), isTrue);
      expect(compiled.matchesPosts('hello', 'crypto here'), isTrue);
      expect(compiled.matchesPosts('hello', 'world'), isFalse);
      expect(compiled.matchesComment('crypto in comment'), isTrue);
    });

    test('target scoping: posts-only rule ignores comments', () {
      final compiled = compileTextRule(
        const FilterRule(
          id: 'k2',
          type: FilterRuleType.keyword,
          pattern: 'hello',
          target: FilterRuleTarget.posts,
        ),
      )!;
      expect(compiled.matchesPosts('hello', ''), isTrue);
      expect(compiled.matchesComment('hello'), isFalse);
    });

    test('controller matches post/comment via rules (subtree root)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'instance_url': 'https://lemmy.test',
        'onboarding_complete': true,
      });
      final api =
          ApiClient(httpClient: MockClient((_) async => throw 'unused'));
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
      await communities.addFilterRule(
        const FilterRule(
          id: 'k1',
          type: FilterRuleType.keyword,
          pattern: 'crypto',
        ),
      );
      expect(communities.postMatchesFilters(_post(name: 'Crypto giveaway')),
          isTrue);
      expect(communities.postMatchesFilters(_post()), isFalse);
      expect(
        communities.commentMatchesFilters(_comment(content: 'crypto tip')),
        isTrue,
      );
      expect(communities.commentMatchesFilters(_comment()), isFalse);
      session.dispose();
    });

    test('regex matches anchored pattern', () {
      final compiled = compileTextRule(
        const FilterRule(
          id: 'rx',
          type: FilterRuleType.regex,
          pattern: r'^\[removed\]',
          target: FilterRuleTarget.comments,
        ),
      )!;
      expect(compiled.matchesComment('[removed] spam'), isTrue);
      expect(compiled.matchesComment('not removed'), isFalse);
      expect(compiled.matchesPosts('[removed] x', ''), isFalse,
          reason: 'comments-only target');
    });
  });
}
