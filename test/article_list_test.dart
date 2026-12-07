import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/core/theme/app_theme.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/repository_providers.dart';
import 'package:english_reading/features/article/presentation/article_list_controller.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';
import 'package:english_reading/shared/widgets/skeleton_loader.dart';

class FakeArticleRepository extends ArticleRepository {
  FakeArticleRepository(
    List<Article> articles, {
    this.completedIds = const {},
    this.gate,
    this.fail = false,
  }) : _articles = List<Article>.from(articles),
      super();

  List<Article> _articles;
  final Set<String> completedIds;
  final Completer<void>? gate;
  final bool fail;

  int callCount = 0;

  void replaceArticles(List<Article> articles) {
    _articles = List<Article>.from(articles);
  }

  @override
  Future<List<Article>> getArticles({String? category, String? difficulty}) async {
    callCount++;
    if (gate != null) await gate!.future;
    if (fail) throw Exception('fake failure');
    return List<Article>.from(_articles);
  }

  @override
  Future<Set<String>> completedArticleIds() async => completedIds;
}

List<Article> _sampleArticles([int count = 12]) {
  final categories = ArticleCategory.values;
  final difficulties = ArticleDifficulty.values;
  return List.generate(count, (index) {
    return Article(
      id: 'seed-${index + 1}',
      title: 'Sample ${index + 1} ${categories[index % 4].name}',
      coverUrl: '',
      category: categories[index % 4],
      difficulty: difficulties[(index ~/ 4) % 4],
      content: 'word ' * 200,
      wordCount: 200,
      publishedAt: DateTime.utc(2026, 1, index + 1),
    );
  });
}

Widget _buildApp(ArticleRepository repository) {
  return ProviderScope(
    overrides: [articleRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp.router(
      theme: AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/articles',
        routes: [
          GoRoute(
            path: '/articles',
            builder: (_, _) => const ArticleListPage(),
          ),
          GoRoute(
            path: '/articles/:id',
            builder: (_, state) {
              final id = state.pathParameters['id'] ?? '';
              return Scaffold(
                appBar: AppBar(title: Text('Detail $id')),
                body: Center(child: Text('detail-$id')),
              );
            },
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('分类与难度筛选可叠加并实时过滤', (tester) async {
    await tester.pumpWidget(_buildApp(FakeArticleRepository(_sampleArticles())));
    await tester.pumpAndSettle();

    expect(_notifier(tester).state.articles, hasLength(12));
    expect(_semantics('article-card-seed-1'), findsOneWidget);

    await tester.tap(find.text('科技'));
    await tester.pumpAndSettle();
    expect(_notifier(tester).state.articles, hasLength(3));
    expect(find.text('Sample 1 tech'), findsOneWidget);
    expect(find.text('Sample 2 business'), findsNothing);

    await tester.tap(find.text('中级'));
    await tester.pumpAndSettle();
    expect(_notifier(tester).state.articles, hasLength(1));
    expect(find.text('Sample 9 tech'), findsOneWidget);
    expect(find.text('Sample 1 tech'), findsNothing);

    await tester.tap(find.text('全部难度'));
    await tester.pumpAndSettle();
    expect(_notifier(tester).state.articles, hasLength(3));
  });

  testWidgets('下拉刷新调用真实仓储并重置分页', (tester) async {
    final repository = FakeArticleRepository(_sampleArticles(25));
    await tester.pumpWidget(_buildApp(repository));
    await tester.pumpAndSettle();

    final notifier = _notifier(tester);
    expect(notifier.state.visibleCount, 20);
    notifier.loadMore();
    await tester.pumpAndSettle();
    expect(notifier.state.visibleCount, 25);

    repository.replaceArticles([
      Article(
        id: 'refreshed-1',
        title: 'Refreshed Article',
        coverUrl: '',
        category: ArticleCategory.tech,
        difficulty: ArticleDifficulty.beginner,
        content: 'word ' * 200,
        wordCount: 200,
        publishedAt: DateTime.utc(2026, 3, 1),
      ),
    ]);

    final indicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    final refreshFuture = indicator.onRefresh();
    await tester.pump();
    await refreshFuture;
    await tester.pumpAndSettle();

    expect(repository.callCount, 2);
    expect(find.text('Refreshed Article'), findsOneWidget);
    expect(notifier.state.articles, hasLength(1));
    expect(notifier.state.visibleCount, 1);
  });

  testWidgets('骨架屏在加载期间显示，数据到达后收敛为列表', (tester) async {
    final gate = Completer<void>();
    final repository = FakeArticleRepository(_sampleArticles(), gate: gate);
    await tester.pumpWidget(_buildApp(repository));
    await tester.pump(Duration.zero);

    expect(find.byType(SkeletonLoader), findsOneWidget);
    expect(_semantics('文章加载中'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.byType(SkeletonLoader), findsNothing);
    expect(_notifier(tester).state.articles, hasLength(12));
  });

  testWidgets('分批加载只追加不重复', (tester) async {
    await tester.pumpWidget(
      _buildApp(FakeArticleRepository(_sampleArticles(25))),
    );
    await tester.pumpAndSettle();

    final notifier = _notifier(tester);
    expect(notifier.state.visibleCount, 20);
    expect(_semantics('article-card-seed-1'), findsOneWidget);

    notifier.loadMore();
    await tester.pumpAndSettle();
    expect(notifier.state.visibleCount, 25);
    expect(notifier.state.hasMore, isFalse);

    final ids = notifier.state.visibleArticles.map((article) => article.id).toList();
    expect(ids, hasLength(25));
    expect(ids.toSet(), hasLength(25));
  });

  testWidgets('空态提供重置筛选入口', (tester) async {
    await tester.pumpWidget(_buildApp(FakeArticleRepository([])));
    await tester.pumpAndSettle();
    expect(find.text('没有符合条件的文章'), findsOneWidget);
    expect(find.text('重置筛选'), findsOneWidget);
  });

  testWidgets('错误态提供重试入口', (tester) async {
    await tester.pumpWidget(
      _buildApp(FakeArticleRepository(_sampleArticles(), fail: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('加载文章失败，请下拉刷新或重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('已完成文章显示已读标识', (tester) async {
    await tester.pumpWidget(
      _buildApp(
        FakeArticleRepository(
          _sampleArticles(),
          completedIds: {'seed-1'},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已读'), findsOneWidget);
  });

  testWidgets('点击卡片进入详情', (tester) async {
    await tester.pumpWidget(_buildApp(FakeArticleRepository(_sampleArticles())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sample 1 tech'));
    await tester.pumpAndSettle();

    expect(find.text('detail-seed-1'), findsOneWidget);
  });
}

Finder _semantics(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  );
}

ArticleListController _notifier(WidgetTester tester) {
  final element = tester.element(find.byType(ArticleListPage));
  return ProviderScope.containerOf(element).read(articleListProvider.notifier);
}
