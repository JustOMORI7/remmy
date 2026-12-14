import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/core/storage/preferences_store.dart';
import 'package:remmy/data/models/account.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';
import 'package:remmy/features/shell/session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e/fake_lemmy_server.dart';

Map<String, dynamic> _person(int id, String name) => {
      'id': id,
      'name': name,
      'display_name': name,
      'avatar': null,
      'actor_id': 'https://x.test/u/$name',
      'bot_account': false,
      'local': true,
      'published': '2026-01-01T00:00:00Z',
    };

http.Response _json(int status, Map<String, dynamic> body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

/// Two fake instances: a.test (user `me`, token tok-a) and b.test
/// (user `bob`, token tok-b). c.test always rejects logins.
http.Client _client() {
  return MockClient((request) async {
    final host = request.url.host;
    final path = request.url.path;
    final authed = request.headers['Authorization'] != null;
    if (path == '/api/v3/user/login') {
      if (host == 'c.test') return _json(401, {'error': 'incorrect_login'});
      return _json(200, {
        'jwt': host == 'b.test' ? 'tok-b' : 'tok-a',
        'registration_created': false,
        'verify_email_sent': false,
      });
    }
    if (path == '/api/v3/site') {
      final name = host == 'b.test' ? 'bob' : 'me';
      return _json(200, {
        'version': '0.19.5',
        'site_view': {
          'site': {
            'id': 1,
            'name': 'Site $host',
            'published': '2025-01-01T00:00:00Z',
          },
          'local_site': {'enable_nsfw': true},
          'counts': {'users': 1, 'posts': 0, 'comments': 0},
        },
        'my_user': authed
            ? {
                'local_user_view': {
                  'local_user': {'id': 1, 'person_id': 1},
                  'person': _person(1, name),
                  'counts': {'post_count': 0, 'comment_count': 0},
                }
              }
            : null,
      });
    }
    if (path == '/api/v3/user/unread_count') {
      return _json(200, {'replies': 0, 'mentions': 0, 'private_messages': 0});
    }
    return _json(404, {'error': 'unhandled $path'});
  });
}

Future<SessionController> _session(InMemoryTokenStore tokens) async {
  final api = ApiClient(httpClient: _client());
  final controller = SessionController(
    repository: LemmyRepository(api),
    apiClient: api,
    preferences: PreferencesStore(),
    tokenStore: tokens,
  );
  await controller.bootstrap();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('legacy single-account storage migrates to a default account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'instance_url': 'https://a.test',
      'onboarding_complete': true,
    });
    final tokens = InMemoryTokenStore('tok-a');
    final session = await _session(tokens);

    expect(session.accounts, hasLength(1));
    expect(session.accounts.single.id, Account.defaultAccountId);
    expect(session.accounts.single.username, 'me');
    expect(session.activeAccountId, Account.defaultAccountId);
    expect(session.myUser?.person.name, 'me');
    expect(session.activeToken, 'tok-a');
    // Token stayed under the legacy key (no copy needed).
    expect(await tokens.readToken(), 'tok-a');
    session.dispose();
  });

  test('add account on another instance, switch back, remove active', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'instance_url': 'https://a.test',
      'onboarding_complete': true,
    });
    final tokens = InMemoryTokenStore('tok-a');
    final session = await _session(tokens);
    final defaultId = session.activeAccountId!;

    await session.signIn(
      usernameOrEmail: 'bob',
      password: 'pw',
      instanceUrl: 'b.test',
    );
    expect(session.accounts, hasLength(2));
    expect(session.myUser?.person.name, 'bob');
    expect(session.instanceHost, 'b.test');
    final bobId = session.activeAccountId!;
    expect(bobId, isNot(defaultId));
    expect(await tokens.readTokenForAccount(bobId), 'tok-b');

    await session.switchAccount(defaultId);
    expect(session.activeAccountId, defaultId);
    expect(session.myUser?.person.name, 'me');
    expect(session.instanceHost, 'a.test');
    // The other account's token is untouched.
    expect(await tokens.readTokenForAccount(bobId), 'tok-b');

    // Removing the active account falls back to the remaining one.
    await session.removeAccount(defaultId);
    expect(session.accounts, hasLength(1));
    expect(session.activeAccountId, bobId);
    expect(session.myUser?.person.name, 'bob');
    expect(session.instanceHost, 'b.test');
    expect(await tokens.readTokenForAccount(defaultId), isNull);
    session.dispose();
  });

  test('logout removes the active account entirely', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'instance_url': 'https://a.test',
      'onboarding_complete': true,
    });
    final tokens = InMemoryTokenStore('tok-a');
    final session = await _session(tokens);

    await session.logout();

    expect(session.accounts, isEmpty);
    expect(session.isAuthenticated, isFalse);
    expect(session.myUser, isNull);
    // Anonymous browsing on the same instance still works.
    expect(session.instanceUrl, 'https://a.test');
    expect(await tokens.readToken(), isNull);
    session.dispose();
  });

  test('failed add-account login rolls back to the previous account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'instance_url': 'https://a.test',
      'onboarding_complete': true,
    });
    final tokens = InMemoryTokenStore('tok-a');
    final session = await _session(tokens);
    final beforeId = session.activeAccountId;

    await expectLater(
      session.signIn(
        usernameOrEmail: 'mallory',
        password: 'wrong',
        instanceUrl: 'c.test',
      ),
      throwsA(anything),
    );

    expect(session.accounts, hasLength(1));
    expect(session.activeAccountId, beforeId);
    expect(session.instanceHost, 'a.test');
    expect(session.myUser?.person.name, 'me');
    expect(session.activeToken, 'tok-a');
    session.dispose();
  });

  test('account JSON round-trips and labels', () {
    const account = Account(
      id: 'x1',
      instanceUrl: 'https://lemmy.world',
      username: 'someone',
      avatarUrl: 'https://lemmy.world/pic.png',
    );
    final restored = Account.fromJson(account.toJson());
    expect(restored.id, 'x1');
    expect(restored.username, 'someone');
    expect(restored.avatarUrl, 'https://lemmy.world/pic.png');
    expect(restored.label, 'someone@lemmy.world');
    expect(Account.tokenKeyForAccount('x1'), 'account.x1.jwt');
    expect(Account.tokenKeyForAccount(Account.defaultAccountId),
        'lemmy_session_jwt');
  });
}
