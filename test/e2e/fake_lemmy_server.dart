import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:remmy/core/storage/secure_token_store.dart';

class InMemoryTokenStore extends SecureTokenStore {
  InMemoryTokenStore([this._token]);

  String? _token;
  final Map<String, String> _byAccount = <String, String>{};

  @override
  Future<String?> readTokenForAccount(String accountId) async =>
      _byAccount[accountId] ?? (accountId == 'default' ? _token : null);

  @override
  Future<void> writeTokenForAccount(String accountId, String token) async {
    _byAccount[accountId] = token;
    if (accountId == 'default') _token = token;
  }

  @override
  Future<void> clearTokenForAccount(String accountId) async {
    _byAccount.remove(accountId);
    if (accountId == 'default') _token = null;
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
    _byAccount['default'] = token;
  }

  @override
  Future<void> clearToken() async {
    _token = null;
    _byAccount.remove('default');
  }
}

class FakeLemmyServer {
  FakeLemmyServer() {
    _seed();
  }

  final List<String> requestLog = <String>[];
  final List<Map<String, dynamic>> posts = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> comments = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> privateMessages = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> replies = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> blockedUsers = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> blockedCommunities =
      <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> postReports = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> commentReports = <Map<String, dynamic>>[];
  final List<int> markedReadPostIds = <int>[];

  String? lastPictrsField;
  String? lastPictrsCookie;
  String? lastPictrsAuth;
  Map<String, dynamic>? lastCreatedPostBody;
  Map<String, dynamic>? lastSentPmBody;
  int _nextPmId = 100;
  int _nextPostId = 500;

  static const int myPersonId = 1;
  static const int alicePersonId = 2;
  static const int communityId = 10;

  Map<String, dynamic> _person(int id, String name, {String? displayName}) => {
        'id': id,
        'name': name,
        'display_name': displayName,
        'avatar': null,
        'actor_id': 'https://lemmy.test/u/$name',
        'bot_account': false,
        'local': true,
        'published': '2026-01-01T00:00:00Z',
      };

  Map<String, dynamic> _community() => {
        'id': communityId,
        'name': 'tech',
        'title': 'Tech Talk',
        'description': 'Technology community',
        'actor_id': 'https://lemmy.test/c/tech',
        'nsfw': false,
        'local': true,
        'published': '2026-01-01T00:00:00Z',
      };

  void _seed() {
    // Post 1: Embedded video post without thumbnail_url (Bug 5 regression test)
    posts.add({
      'post': {
        'id': 101,
        'name': 'Embedded Video Post Without Thumbnail',
        'creator_id': alicePersonId,
        'community_id': communityId,
        'body': 'Watch this video!',
        'url': 'https://peertube.test/w/abc',
        'embed_video_url': 'https://peertube.test/videos/abc.mp4',
        'thumbnail_url': null,
        'ap_id': 'https://lemmy.test/post/101',
        'nsfw': false,
        'removed': false,
        'deleted': false,
        'locked': false,
        'published': '2026-06-01T10:00:00Z',
      },
      'creator': _person(alicePersonId, 'alice', displayName: 'Alice'),
      'community': _community(),
      'counts': {
        'comments': 30,
        'score': 42,
        'upvotes': 45,
        'downvotes': 3,
        'published': '2026-06-01T10:00:00Z',
      },
      'my_vote': 0,
      'saved': false,
      'subscribed': 'Subscribed',
      'read': false,
      'hidden': false,
    });

    // Post 2: Direct mp4 video post
    posts.add({
      'post': {
        'id': 102,
        'name': 'Direct MP4 Video Post',
        'creator_id': alicePersonId,
        'community_id': communityId,
        'body': '',
        'url': 'https://cdn.test/sample.mp4',
        'url_content_type': 'video/mp4',
        'thumbnail_url': null,
        'ap_id': 'https://lemmy.test/post/102',
        'nsfw': false,
        'removed': false,
        'deleted': false,
        'locked': false,
        'published': '2026-06-01T09:00:00Z',
      },
      'creator': _person(alicePersonId, 'alice', displayName: 'Alice'),
      'community': _community(),
      'counts': {
        'comments': 0,
        'score': 10,
        'upvotes': 10,
        'downvotes': 0,
        'published': '2026-06-01T09:00:00Z',
      },
      'my_vote': 0,
      'saved': false,
      'subscribed': 'Subscribed',
      'read': false,
      'hidden': false,
    });

    // 30 comments on Post 101 so comment #25 requires scrolling
    for (var i = 1; i <= 30; i++) {
      comments.add({
        'comment': {
          'id': 1000 + i,
          'creator_id': i == 25 ? alicePersonId : myPersonId,
          'post_id': 101,
          'content': i == 25
              ? 'TARGET_REPLY_COMMENT_25: Hey @me, check this out!'
              : 'Filler comment number $i for scroll testing.',
          'removed': false,
          'deleted': false,
          'ap_id': 'https://lemmy.test/comment/${1000 + i}',
          'path': '0.${1000 + i}',
          'published': '2026-06-01T11:${i.toString().padLeft(2, '0')}:00Z',
        },
        'creator': i == 25
            ? _person(alicePersonId, 'alice', displayName: 'Alice')
            : _person(myPersonId, 'me', displayName: 'Me'),
        'post': posts.first['post'],
        'community': _community(),
        'counts': {
          'score': 1,
          'upvotes': 1,
          'downvotes': 0,
          'child_count': 0,
          'published': '2026-06-01T11:${i.toString().padLeft(2, '0')}:00Z',
        },
        'my_vote': 0,
        'saved': false,
        'creator_blocked': false,
      });
    }

    // Inbox reply pointing to comment 1025 (comment #25)
    replies.add({
      'comment_reply': {
        'id': 77,
        'recipient_id': myPersonId,
        'comment_id': 1025,
        'read': false,
        'published': '2026-06-01T11:25:00Z',
      },
      'comment': comments[24]['comment'],
      'creator': _person(alicePersonId, 'alice', displayName: 'Alice'),
      'post': posts.first['post'],
      'community': _community(),
      'recipient': _person(myPersonId, 'me', displayName: 'Me'),
      'counts': comments[24]['counts'],
      'my_vote': 0,
      'saved': false,
    });

    // Initial private message from Alice
    privateMessages.add({
      'private_message': {
        'id': 1,
        'creator_id': alicePersonId,
        'recipient_id': myPersonId,
        'content': 'Selam! Nasılsın?',
        'deleted': false,
        'read': false,
        'published': '2026-06-01T12:00:00Z',
      },
      'creator': _person(alicePersonId, 'alice', displayName: 'Alice'),
      'recipient': _person(myPersonId, 'me', displayName: 'Me'),
    });
  }

  void injectIncomingMessageFromAlice(String content) {
    final id = ++_nextPmId;
    privateMessages.add({
      'private_message': {
        'id': id,
        'creator_id': alicePersonId,
        'recipient_id': myPersonId,
        'content': content,
        'deleted': false,
        'read': false,
        'published': DateTime.now().toUtc().toIso8601String(),
      },
      'creator': _person(alicePersonId, 'alice', displayName: 'Alice'),
      'recipient': _person(myPersonId, 'me', displayName: 'Me'),
    });
  }

  http.Client createClient() {
    return MockClient((request) async {
      final path = request.url.path;
      requestLog.add('${request.method} $path');

      if (path == '/pictrs/image' && request.method == 'POST') {
        lastPictrsAuth = request.headers['Authorization'];
        lastPictrsCookie = request.headers['Cookie'];
        final bodyText = utf8.decode(request.bodyBytes, allowMalformed: true);
        if (bodyText.contains('name="images[]"')) {
          lastPictrsField = 'images[]';
          return _json(200, {
            'msg': 'ok',
            'files': [
              {'file': 'uploaded123.png', 'delete_token': 'del1'}
            ],
          });
        }
        return _json(400, {'error': 'missing images[] field'});
      }

      if (path == '/api/v3/site') {
        return _json(200, {
          'version': '0.19.5',
          'site_view': {
            'site': {
              'id': 1,
              'name': 'Lemmy Test',
              'published': '2025-01-01T00:00:00Z',
            },
            'local_site': {
              'enable_nsfw': true,
              'enable_downvotes': true,
            },
            'counts': {'users': 100, 'posts': posts.length, 'comments': 30},
          },
          'my_user': {
            'local_user_view': {
              'local_user': {'id': myPersonId, 'person_id': myPersonId},
              'person': _person(myPersonId, 'me', displayName: 'Me'),
              'counts': {'post_count': 1, 'comment_count': 29},
            },
            'follows': [
              {
                'community': _community(),
                'follower': _person(myPersonId, 'me', displayName: 'Me'),
              }
            ],
          },
        });
      }

      if (path == '/api/v3/post/list') {
        return _json(200, {'posts': posts});
      }

      if (path == '/api/v3/post' && request.method == 'GET') {
        final id = int.tryParse(request.url.queryParameters['id'] ?? '');
        final found = posts.firstWhere(
          (p) => (p['post'] as Map)['id'] == id,
          orElse: () => posts.first,
        );
        final crossPosts = id == 101 && posts.length > 1
            ? <Map<String, dynamic>>[posts[1]]
            : <Map<String, dynamic>>[];
        return _json(200, {
          'post_view': found,
          'cross_posts': crossPosts,
        });
      }

      if (path == '/api/v3/post' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        lastCreatedPostBody = body;
        final id = ++_nextPostId;
        final created = {
          'post': {
            'id': id,
            'name': body['name'],
            'creator_id': myPersonId,
            'community_id': body['community_id'],
            'body': body['body'] ?? '',
            'url': body['url'],
            'ap_id': 'https://lemmy.test/post/$id',
            'nsfw': body['nsfw'] ?? false,
            'removed': false,
            'deleted': false,
            'locked': false,
            'published': DateTime.now().toUtc().toIso8601String(),
          },
          'creator': _person(myPersonId, 'me', displayName: 'Me'),
          'community': _community(),
          'counts': {
            'comments': 0,
            'score': 1,
            'upvotes': 1,
            'downvotes': 0,
            'published': DateTime.now().toUtc().toIso8601String(),
          },
          'my_vote': 1,
          'saved': false,
          'subscribed': 'Subscribed',
          'read': false,
          'hidden': false,
        };
        posts.insert(0, created);
        return _json(200, {'post_view': created});
      }

      if (path == '/api/v3/comment/list') {
        return _json(200, {'comments': comments});
      }

      if (path == '/api/v3/user/replies') {
        return _json(200, {'replies': replies});
      }

      if (path == '/api/v3/user/mention') {
        return _json(200, {'mentions': <Map<String, dynamic>>[]});
      }

      if (path == '/api/v3/user/reply/mark_as_read') {
        return _json(200, {'reply_view': replies.first});
      }

      if (path == '/api/v3/user/unread_count') {
        final unreadReplies =
            replies.where((r) => !(r['comment_reply']['read'] as bool)).length;
        final unreadPms = privateMessages
            .where((m) =>
                m['private_message']['creator_id'] != myPersonId &&
                !(m['private_message']['read'] as bool))
            .length;
        return _json(200, {
          'replies': unreadReplies,
          'mentions': 0,
          'private_messages': unreadPms,
        });
      }

      if (path == '/api/v3/private_message/list') {
        return _json(200, {'private_messages': privateMessages});
      }

      if (path == '/api/v3/private_message' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        lastSentPmBody = body;
        final id = ++_nextPmId;
        final pm = {
          'private_message': {
            'id': id,
            'creator_id': myPersonId,
            'recipient_id': body['recipient_id'],
            'content': body['content'],
            'deleted': false,
            'read': false,
            'published': DateTime.now().toUtc().toIso8601String(),
          },
          'creator': _person(myPersonId, 'me', displayName: 'Me'),
          'recipient': _person(alicePersonId, 'alice', displayName: 'Alice'),
        };
        privateMessages.add(pm);
        return _json(200, {'private_message_view': pm});
      }

      if (path == '/api/v3/private_message' && request.method == 'PUT') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final id = body['private_message_id'] as int;
        final idx =
            privateMessages.indexWhere((m) => m['private_message']['id'] == id);
        if (idx >= 0) {
          privateMessages[idx]['private_message']['content'] = body['content'];
          return _json(200, {'private_message_view': privateMessages[idx]});
        }
        return _json(404, {'error': 'not_found'});
      }

      if (path == '/api/v3/private_message/delete') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final id = body['private_message_id'] as int;
        final idx =
            privateMessages.indexWhere((m) => m['private_message']['id'] == id);
        if (idx >= 0) {
          privateMessages[idx]['private_message']['deleted'] = true;
          final view = privateMessages.removeAt(idx);
          return _json(200, {'private_message_view': view});
        }
        return _json(404, {'error': 'not_found'});
      }

      if (path == '/api/v3/private_message/mark_as_read') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final id = body['private_message_id'] as int;
        for (final m in privateMessages) {
          if (m['private_message']['id'] == id) {
            m['private_message']['read'] = body['read'];
          }
        }
        return _json(200, {'private_message_view': privateMessages.first});
      }

      if (path == '/api/v3/user' && request.method == 'GET') {
        return _json(200, {
          'person_view': {
            'person': _person(alicePersonId, 'alice', displayName: 'Alice'),
            'counts': {'post_count': 2, 'comment_count': 1},
          },
          'posts': posts,
          'comments': [comments[24]],
        });
      }

      if (path == '/api/v3/user/block') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        blockedUsers.add(body);
        return _json(200, {
          'person_view': {
            'person': _person(alicePersonId, 'alice', displayName: 'Alice'),
            'counts': {'post_count': 2, 'comment_count': 1},
          },
          'blocked': body['block'],
        });
      }

      if (path == '/api/v3/community/list') {
        return _json(200, {
          'communities': [
            {
              'community': _community(),
              'subscribed': 'NotSubscribed',
              'blocked': false,
              'counts': {'subscribers': 123, 'posts': 2, 'comments': 30},
            }
          ],
        });
      }

      if (path == '/api/v3/community' && request.method == 'GET') {
        return _json(200, {
          'community_view': {
            'community': _community(),
            'subscribed': 'Subscribed',
            'blocked': false,
            'counts': {'subscribers': 123, 'posts': 2, 'comments': 30},
          },
        });
      }

      if (path == '/api/v3/community/block') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        blockedCommunities.add(body);
        return _json(200, {
          'community_view': {
            'community': _community(),
            'subscribed': 'Subscribed',
            'blocked': body['block'],
            'counts': {'subscribers': 123, 'posts': 2, 'comments': 30},
          },
          'blocked': body['block'],
        });
      }

      if (path == '/api/v3/post/report') {
        postReports.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _json(200, {'post_report_view': <String, dynamic>{}});
      }

      if (path == '/api/v3/comment/report') {
        commentReports.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _json(200, {'comment_report_view': <String, dynamic>{}});
      }

      if (path == '/api/v3/post/hide') {
        return _json(200, <String, dynamic>{});
      }

      if (path == '/api/v3/post/mark_as_read') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final ids = (body['post_ids'] as List<dynamic>? ?? const [])
            .whereType<num>()
            .map((n) => n.toInt());
        markedReadPostIds.addAll(ids);
        return _json(200, {'success': true});
      }

      return _json(404, {'error': 'unhandled $path'});
    });
  }

  static http.Response _json(int status, Map<String, dynamic> body) {
    return http.Response(
      jsonEncode(body),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
