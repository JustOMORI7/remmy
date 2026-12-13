import 'package:flutter_test/flutter_test.dart';
import 'package:remmy/core/api/api_client.dart';
import 'package:remmy/core/storage/preferences_store.dart';
import 'package:remmy/core/storage/secure_token_store.dart';
import 'package:remmy/data/models/comment.dart';
import 'package:remmy/data/models/enums.dart';
import 'package:remmy/data/models/responses.dart';
import 'package:remmy/data/repositories/lemmy_repository.dart';
import 'package:remmy/features/post/comments_controller.dart';
import 'package:remmy/features/shell/session_controller.dart';
import 'package:remmy/l10n/app_localizations_en.dart';
import 'package:remmy/features/post/post_detail_screen.dart';
import 'package:remmy/widgets/deletion_label.dart';

CommentView _cv(int id, String path) {
  return CommentView.fromJson({
    'comment': {
      'id': id,
      'creator_id': 1,
      'post_id': 42,
      'content': 'comment $id',
      'path': path,
      'ap_id': 'https://example.com/comment/$id',
      'published': '2026-01-01T00:00:00Z',
    },
    'creator': {
      'id': 1,
      'name': 'alice',
      'actor_id': 'https://example.com/u/alice',
      'published': '2025-01-01T00:00:00Z',
    },
    'post': {
      'id': 42,
      'name': 'A post',
      'creator_id': 1,
      'community_id': 2,
      'ap_id': 'https://example.com/post/42',
      'published': '2026-01-01T00:00:00Z',
    },
    'community': {
      'id': 2,
      'name': 'pics',
      'title': 'Pics',
      'actor_id': 'https://example.com/c/pics',
    },
    'counts': {
      'score': id,
      'upvotes': id,
      'downvotes': 0,
      'child_count': 0,
      'published': '2026-01-01T00:00:00Z',
    },
  });
}

class _FakeRepo extends LemmyRepository {
  _FakeRepo(this.pages) : super(ApiClient());

  final List<List<CommentView>> pages;
  final List<int> fetchedPages = [];

  @override
  Future<CommentPage> getComments({
    required int postId,
    CommentSortType sort = CommentSortType.hot,
    int page = 1,
    int limit = 50,
    int maxDepth = 20,
  }) async {
    fetchedPages.add(page);
    if (page < 1 || page > pages.length) {
      return const CommentPage(comments: []);
    }
    return CommentPage(comments: pages[page - 1]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('orphaned reply re-attaches when its parent page arrives', () async {
    // Page 1: a reply (id 1000) whose parent (999) is not fetched yet,
    // padded to a full page of 50 with roots.
    final page1 = <CommentView>[
      _cv(1000, '0.999.1000'),
      for (var i = 1; i <= 49; i++) _cv(i, '0.$i'),
    ];
    // Page 2: the missing parent plus more roots (another full page).
    final page2 = <CommentView>[
      _cv(999, '0.999'),
      for (var i = 50; i <= 98; i++) _cv(i, '0.$i'),
    ];

    final repo = _FakeRepo([page1, page2]);
    final api = ApiClient();
    final session = SessionController(
      repository: repo,
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: const SecureTokenStore(),
    );
    final controller = CommentsController(
      repository: repo,
      session: session,
      postId: 42,
    );

    await controller.load();
    expect(repo.fetchedPages, [1, 2]);
    final rootIds = controller.roots.map((n) => n.view.comment.id).toSet();
    expect(rootIds, contains(999));
    expect(rootIds, isNot(contains(1000)));

    final parent = controller.roots.firstWhere(
      (n) => n.view.comment.id == 999,
    );
    expect(
      parent.children.map((n) => n.view.comment.id),
      contains(1000),
    );
    expect(controller.loadedCount, 100);

    controller.dispose();
    session.dispose();
    api.close();
  });

  test('reply attaches to nearest loaded ancestor when parent is missing',
      () async {
    // Grandchild 300 -> parent 20 (never returned) -> grandparent 10.
    final page1 = <CommentView>[
      _cv(300, '0.10.20.300'),
      _cv(10, '0.10'),
      for (var i = 0; i < 48; i++) _cv(2000 + i, '0.${2000 + i}'),
    ];
    final repo = _FakeRepo([page1, <CommentView>[]]);
    final api = ApiClient();
    final session = SessionController(
      repository: repo,
      apiClient: api,
      preferences: PreferencesStore(),
      tokenStore: const SecureTokenStore(),
    );
    final controller = CommentsController(
      repository: repo,
      session: session,
      postId: 42,
    );

    await controller.load();

    final grandparent = controller.roots.firstWhere(
      (n) => n.view.comment.id == 10,
    );
    expect(
      grandparent.children.map((n) => n.view.comment.id),
      contains(300),
    );
    expect(
      controller.roots.map((n) => n.view.comment.id),
      isNot(contains(300)),
    );

    controller.dispose();
    session.dispose();
    api.close();
  });

  test('deletionNotice distinguishes removed from deleted', () {
    final l = AppLocalizationsEn();
    expect(
      deletionNotice(l, removed: true, deleted: false),
      l.removedLabel,
    );
    expect(
      deletionNotice(l, removed: false, deleted: true),
      l.deletedLabel,
    );
    expect(
      deletionNotice(l, removed: false, deleted: false),
      isNull,
    );
  });

  test('deep threads render as segments with re-based depths', () {
    CommentNode chain(int depth) {
      CommentNode? node;
      for (var i = depth; i >= 1; i--) {
        final path = [for (var j = 1; j <= i; j++) j].join('.');
        final view = _cv(i, '0.$path');
        node = CommentNode(
          view: view,
          children: node == null ? [] : [node],
        );
      }
      return node!;
    }

    final collapsed = buildCommentDisplayItems(
      [chain(8)],
      isCollapsed: (_) => false,
      expandedSegments: const {},
    );
    expect(collapsed.length, 6);
    final collapsedRows =
        collapsed.whereType<CommentRowItem>().map((i) => i.row).toList();
    expect(collapsedRows.map((r) => r.depth), [0, 1, 2, 3, 4, 4]);
    expect(collapsedRows.last.isExpander, isTrue);
    expect(collapsedRows.last.hiddenCount, 3);

    final expanded = buildCommentDisplayItems(
      [chain(8)],
      isCollapsed: (_) => false,
      expandedSegments: {5},
    );
    expect(expanded.length, 6);
    final segment = expanded.last as CommentSegmentItem;
    expect(segment.boundary.comment.id, 5);
    final segmentRows =
        segment.children.whereType<CommentRowItem>().map((i) => i.row).toList();
    expect(segmentRows.map((r) => r.node.view.comment.id), [6, 7, 8]);
    expect(segmentRows.map((r) => r.depth), [0, 1, 2]);
  });
}
