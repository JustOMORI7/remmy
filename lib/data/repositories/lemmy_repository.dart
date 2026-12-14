import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/utils/json.dart';
import '../models/comment.dart';
import '../models/community.dart';
import '../models/enums.dart';
import '../models/messaging.dart';
import '../models/notifications.dart';
import '../models/person.dart';
import '../models/post.dart';
import '../models/responses.dart';
import '../models/site.dart';

/// All Lemmy HTTP calls live here. UI and application state never build URLs
/// or parse raw JSON directly.
class LemmyRepository {
  LemmyRepository(this._api);

  final ApiClient _api;

  static const int _defaultLimit = 20;

  final Map<String, _Cached> _cache = <String, _Cached>{};
  final Map<String, Future<Object?>> _inflight = <String, Future<Object?>>{};

  /// Drops every cached response.
  void clearCache() {
    _cache.clear();
  }

  Future<T> _cached<T>(
    String key,
    Duration ttl,
    Future<T> Function() load, {
    bool bypassCache = false,
  }) async {
    if (!bypassCache) {
      final hit = _cache[key];
      if (hit != null && hit.expires.isAfter(DateTime.now())) {
        return hit.value as T;
      }
      final pending = _inflight[key];
      if (pending != null) return await pending as T;
    }
    final future = load();
    _inflight[key] = future;
    try {
      final value = await future;
      _cache[key] = _Cached(value, DateTime.now().add(ttl));
      return value;
    } finally {
      _inflight.remove(key);
    }
  }

  Future<SiteResponse> getSite() async {
    return SiteResponse.fromJson(await _api.get('/api/v3/site'));
  }

  Future<LoginResponse> login({
    required String usernameOrEmail,
    required String password,
    String? totpToken,
  }) async {
    final json = await _api.post(
      '/api/v3/user/login',
      body: <String, Object?>{
        'username_or_email': usernameOrEmail.trim(),
        'password': password,
        if (totpToken != null && totpToken.trim().isNotEmpty)
          'totp_2fa_token': totpToken.trim(),
      },
    );
    return LoginResponse.fromJson(json);
  }

  Future<PostPage> getPosts({
    PostListingType listingType = PostListingType.all,
    PostSortType sort = PostSortType.hot,
    int page = 1,
    int limit = _defaultLimit,
    int? communityId,
    bool savedOnly = false,
    String? pageCursor,
  }) async {
    final json = await _api.get(
      '/api/v3/post/list',
      query: <String, Object?>{
        'type_': listingType.apiValue,
        'sort': sort.apiValue,
        if (pageCursor == null || pageCursor.isEmpty) 'page': page,
        'limit': limit,
        if (communityId != null) 'community_id': communityId,
        if (savedOnly) 'saved_only': true,
        if (pageCursor != null && pageCursor.isNotEmpty)
          'page_cursor': pageCursor,
      },
    );
    return PostPage.fromJson(json);
  }

  Future<PostView> getPost(int id) async {
    final detail = await getPostDetail(id);
    return detail.post;
  }

  Future<({PostView post, List<PostView> crossPosts})> getPostDetail(
    int id,
  ) async {
    final json = await _api.get('/api/v3/post', query: {'id': id});
    final post = PostView.fromJson(jsonMap(json['post_view']));
    final crossPosts =
        jsonMapList(json['cross_posts']).map(PostView.fromJson).toList();
    return (post: post, crossPosts: crossPosts);
  }

  Future<CommunityView> getCommunity({
    int? id,
    String? name,
    bool bypassCache = false,
  }) {
    const ttl = Duration(seconds: 45);
    return _cached<CommunityView>(
      'community:${id ?? 'name:$name'}',
      ttl,
      () async {
        final json = await _api.get(
          '/api/v3/community',
          query: <String, Object?>{
            if (id != null) 'id': id,
            if (name != null) 'name': name,
          },
        );
        return CommunityView.fromJson(jsonMap(json['community_view']));
      },
      bypassCache: bypassCache,
    );
  }

  Future<CommunityPage> listCommunities({
    PostListingType listingType = PostListingType.all,
    PostSortType sort = PostSortType.hot,
    int page = 1,
    int limit = _defaultLimit,
    bool bypassCache = false,
  }) {
    const ttl = Duration(seconds: 30);
    return _cached<CommunityPage>(
      'communities:${listingType.name}:${sort.name}:$page:$limit',
      ttl,
      () async {
        final json = await _api.get(
          '/api/v3/community/list',
          query: <String, Object?>{
            'type_': listingType.apiValue,
            'sort': sort.apiValue,
            'page': page,
            'limit': limit,
          },
        );
        return CommunityPage.fromJson(json);
      },
      bypassCache: bypassCache,
    );
  }

  /// Communities the signed-in user follows, used by the drawer.
  Future<CommunityPage> getSubscribedCommunities({
    int limit = 50,
    bool bypassCache = false,
  }) async {
    final all = <CommunityView>[];
    final seen = <int>{};
    var page = 1;
    // Joining >50 communities is common; page until a short batch arrives
    // (capped at 40 pages = 2000 communities as a sanity bound).
    while (page <= 40) {
      final result = await listCommunities(
        listingType: PostListingType.subscribed,
        sort: PostSortType.topAll,
        page: page,
        limit: limit,
        bypassCache: bypassCache,
      );
      for (final community in result.communities) {
        if (seen.add(community.community.id)) all.add(community);
      }
      if (result.communities.length < limit) break;
      page++;
    }
    return CommunityPage(communities: all);
  }

  Future<SearchResults> search({
    required String query,
    required SearchType type,
    SearchSortType sort = SearchSortType.topAll,
    PostListingType listingType = PostListingType.all,
    int page = 1,
    int limit = _defaultLimit,
    int? communityId,
  }) async {
    final json = await _api.get(
      '/api/v3/search',
      query: <String, Object?>{
        'q': query,
        'type_': type.apiValue,
        'sort': sort.apiValue,
        'listing_type': listingType.apiValue,
        'page': page,
        'limit': limit,
        if (communityId != null) 'community_id': communityId,
      },
    );
    return SearchResults.fromJson(json);
  }

  Future<CommentPage> getComments({
    required int postId,
    CommentSortType sort = CommentSortType.hot,
    int page = 1,
    int limit = 50,
  }) async {
    final json = await _api.get(
      '/api/v3/comment/list',
      query: <String, Object?>{
        'post_id': postId,
        'sort': sort.apiValue,
        'page': page,
        'limit': limit,
      },
    );
    return CommentPage.fromJson(json);
  }

  Future<UserResponse> getUser({
    int? id,
    String? username,
    int page = 1,
    int limit = 20,
    PostSortType sort = PostSortType.hot,
  }) async {
    final json = await _api.get(
      '/api/v3/user',
      query: <String, Object?>{
        if (id != null) 'person_id': id,
        if (username != null) 'username': username,
        'page': page,
        'limit': limit,
        'sort': sort.apiValue,
      },
    );
    return UserResponse.fromJson(json);
  }

  Future<PostView> votePost(int postId, int score) async {
    final json = await _api.post(
      '/api/v3/post/like',
      body: {'post_id': postId, 'score': score},
    );
    return PostView.fromJson(jsonMap(json['post_view']));
  }

  Future<PostView> savePost(int postId, bool save) async {
    final body = <String, Object?>{'post_id': postId, 'save': save};
    // Newer Lemmy instances moved save from POST to PUT (POST returns 404).
    JsonMap json;
    try {
      json = await _api.put('/api/v3/post/save', body: body);
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      json = await _api.post('/api/v3/post/save', body: body);
    }
    return PostView.fromJson(jsonMap(json['post_view']));
  }

  Future<CommentView> voteComment(int commentId, int score) async {
    final json = await _api.post(
      '/api/v3/comment/like',
      body: {'comment_id': commentId, 'score': score},
    );
    return CommentView.fromJson(jsonMap(json['comment_view']));
  }

  Future<CommentView> saveComment(int commentId, bool save) async {
    final body = <String, Object?>{'comment_id': commentId, 'save': save};
    JsonMap json;
    try {
      json = await _api.put('/api/v3/comment/save', body: body);
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      json = await _api.post('/api/v3/comment/save', body: body);
    }
    return CommentView.fromJson(jsonMap(json['comment_view']));
  }

  Future<CommunityView> followCommunity(int communityId, bool follow) async {
    final json = await _api.post(
      '/api/v3/community/follow',
      body: {'community_id': communityId, 'follow': follow},
    );
    return CommunityView.fromJson(jsonMap(json['community_view']));
  }

  Future<PostView> createPost({
    required String name,
    required int communityId,
    String? body,
    String? url,
    bool nsfw = false,
  }) async {
    final json = await _api.post(
      '/api/v3/post',
      body: <String, Object?>{
        'name': name.trim(),
        'community_id': communityId,
        if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
        if (url != null && url.trim().isNotEmpty) 'url': url.trim(),
        'nsfw': nsfw,
      },
    );
    return PostView.fromJson(jsonMap(json['post_view']));
  }

  /// Uploads an image to this instance's pictrs host and returns its
  /// public URL, ready to use as a post URL or Markdown image.
  Future<String> uploadImage({
    required Uint8List bytes,
    required String filename,
  }) {
    return _api.uploadImage(bytes: bytes, filename: filename);
  }

  Future<PostView> editPost({
    required int postId,
    required String name,
    String? body,
    String? url,
    bool? nsfw,
  }) async {
    final json = await _api.put(
      '/api/v3/post',
      body: <String, Object?>{
        'post_id': postId,
        'name': name.trim(),
        if (body != null) 'body': body,
        if (url != null) 'url': url,
        if (nsfw != null) 'nsfw': nsfw,
      },
    );
    return PostView.fromJson(jsonMap(json['post_view']));
  }

  Future<PostView> deletePost(int postId) async {
    final json = await _api.post(
      '/api/v3/post/delete',
      body: {'post_id': postId, 'deleted': true},
    );
    return PostView.fromJson(jsonMap(json['post_view']));
  }

  Future<CommentView> editComment(int commentId, String content) async {
    final json = await _api.put(
      '/api/v3/comment',
      body: {'comment_id': commentId, 'content': content.trim()},
    );
    return CommentView.fromJson(jsonMap(json['comment_view']));
  }

  Future<CommentView> deleteComment(int commentId) async {
    final json = await _api.post(
      '/api/v3/comment/delete',
      body: {'comment_id': commentId, 'deleted': true},
    );
    return CommentView.fromJson(jsonMap(json['comment_view']));
  }

  Future<CommentView> createComment({
    required int postId,
    required String content,
    int? parentId,
  }) async {
    final json = await _api.post(
      '/api/v3/comment',
      body: <String, Object?>{
        'post_id': postId,
        'content': content.trim(),
        if (parentId != null) 'parent_id': parentId,
      },
    );
    return CommentView.fromJson(jsonMap(json['comment_view']));
  }

  Future<NotificationPage> getReplies({
    int page = 1,
    int limit = _defaultLimit,
    bool unreadOnly = false,
  }) async {
    final json = await _api.get(
      '/api/v3/user/replies',
      query: <String, Object?>{
        'sort': CommentSortType.newest.apiValue,
        'page': page,
        'limit': limit,
        'unread_only': unreadOnly,
      },
    );
    final items = jsonMapList(json['replies'])
        .map(NotificationItem.fromReplyJson)
        .toList();
    return NotificationPage(
      items: items,
      nextPage: _nextPage(json, page, limit, 'replies'),
    );
  }

  Future<NotificationPage> getMentions({
    int page = 1,
    int limit = _defaultLimit,
    bool unreadOnly = false,
  }) async {
    final json = await _api.get(
      '/api/v3/user/mention',
      query: <String, Object?>{
        'sort': CommentSortType.newest.apiValue,
        'page': page,
        'limit': limit,
        'unread_only': unreadOnly,
      },
    );
    final items = jsonMapList(json['mentions'])
        .map(NotificationItem.fromMentionJson)
        .toList();
    return NotificationPage(
      items: items,
      nextPage: _nextPage(json, page, limit, 'mentions'),
    );
  }

  /// Marks a single reply read. Newer Lemmy builds removed the
  /// single-reply endpoint (404); fall back to the bulk endpoint there.
  Future<void> markReplyRead(int replyId, bool read) async {
    final body = <String, Object?>{'comment_reply_id': replyId, 'read': read};
    try {
      await _api.post('/api/v3/user/reply/mark_as_read', body: body);
      return;
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
    try {
      await _api.put('/api/v3/user/reply/mark_as_read', body: body);
      return;
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
    await markAllAsRead();
  }

  /// Marks every reply/mention notification as read (newer Lemmy builds).
  Future<void> markAllAsRead() async {
    await _api.post('/api/v3/user/mark_all_as_read');
  }

  Future<void> markMentionRead(int mentionId, bool read) async {
    await _api.post(
      '/api/v3/user/mention/mark_as_read',
      body: {'person_mention_id': mentionId, 'read': read},
    );
  }

  Future<PrivateMessagePage> getPrivateMessages({
    int page = 1,
    int limit = 50,
    bool unreadOnly = false,
  }) async {
    final json = await _api.get(
      '/api/v3/private_message/list',
      query: <String, Object?>{
        'page': page,
        'limit': limit,
        'unread_only': unreadOnly,
      },
    );
    final parsed = PrivateMessagePage.fromJson(json);
    return PrivateMessagePage(
      messages: parsed.messages,
      nextPage: _nextPage(json, page, limit, 'private_messages'),
    );
  }

  Future<PrivateMessageView> sendPrivateMessage({
    required int recipientId,
    required String content,
  }) async {
    final json = await _api.post(
      '/api/v3/private_message',
      body: {
        'recipient_id': recipientId,
        'content': content.trim(),
      },
    );
    return PrivateMessageView.fromJson(
      jsonMap(json['private_message_view']),
    );
  }

  Future<void> markPrivateMessageRead(int messageId, bool read) async {
    await _api.post(
      '/api/v3/private_message/mark_as_read',
      body: {'private_message_id': messageId, 'read': read},
    );
  }

  Future<PrivateMessageView> editPrivateMessage({
    required int messageId,
    required String content,
  }) async {
    final json = await _api.put(
      '/api/v3/private_message',
      body: {'private_message_id': messageId, 'content': content.trim()},
    );
    return PrivateMessageView.fromJson(
      jsonMap(json['private_message_view']),
    );
  }

  Future<PrivateMessageView> deletePrivateMessage(int messageId) async {
    final json = await _api.post(
      '/api/v3/private_message/delete',
      body: {'private_message_id': messageId, 'deleted': true},
    );
    return PrivateMessageView.fromJson(
      jsonMap(json['private_message_view']),
    );
  }

  Future<bool> blockPerson(int personId, bool block) async {
    final json = await _api.post(
      '/api/v3/user/block',
      body: {'person_id': personId, 'block': block},
    );
    return jsonBool(json['blocked']);
  }

  Future<bool> blockCommunity(int communityId, bool block) async {
    final json = await _api.post(
      '/api/v3/community/block',
      body: {'community_id': communityId, 'block': block},
    );
    return jsonBool(json['blocked']);
  }

  Future<void> createPostReport({
    required int postId,
    required String reason,
  }) async {
    await _api.post(
      '/api/v3/post/report',
      body: {'post_id': postId, 'reason': reason.trim()},
    );
  }

  Future<void> createCommentReport({
    required int commentId,
    required String reason,
  }) async {
    await _api.post(
      '/api/v3/comment/report',
      body: {'comment_id': commentId, 'reason': reason.trim()},
    );
  }

  Future<void> hidePost(int postId, bool hide) async {
    await _api.post(
      '/api/v3/post/hide',
      body: {
        'post_ids': [postId],
        'hide': hide,
      },
    );
  }

  Future<void> markPostRead(int postId, bool read) async {
    await _api.post(
      '/api/v3/post/mark_as_read',
      body: {
        'post_ids': [postId],
        'read': read,
      },
    );
  }

  /// Saves editable profile fields via `PUT /user/save_user_settings`
  /// (POST 404s on newer instances). Only non-null fields are sent; an
  /// empty string clears avatar/banner. Returns the updated person when
  /// the instance replies with one.
  Future<Person?> saveUserSettings({
    String? displayName,
    String? bio,
    String? avatar,
    String? banner,
    String? matrixUserId,
  }) async {
    final body = <String, Object?>{
      if (displayName != null) 'display_name': displayName,
      if (bio != null) 'bio': bio,
      if (avatar != null) 'avatar': avatar,
      if (banner != null) 'banner': banner,
      if (matrixUserId != null) 'matrix_user_id': matrixUserId,
    };
    final json = await _api.put('/api/v3/user/save_user_settings', body: body);
    final personView = json['person_view'];
    if (personView is Map<String, dynamic>) {
      final person = personView['person'];
      if (person is Map<String, dynamic>) return Person.fromJson(person);
    }
    return null;
  }

  Future<UnreadCount> getUnreadCount() async {
    return UnreadCount.fromJson(await _api.get('/api/v3/user/unread_count'));
  }

  int? _nextPage(JsonMap json, int currentPage, int limit, String key) {
    final raw = jsonIntOrNull(json['next_page']);
    if (raw != null) return raw;
    final list = json[key];
    if (list is List && list.length >= limit) return currentPage + 1;
    return null;
  }
}

class _Cached {
  const _Cached(this.value, this.expires);

  final Object? value;
  final DateTime expires;
}
