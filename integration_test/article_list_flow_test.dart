import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_list_controller.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineArticleListFlowTests();
}

void defineArticleListFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('文章列表：种子、筛选、刷新、骨架屏、长列表与详情', (tester) async {
    await startApp(tester);
    if (screenshotsEnabled && Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    final seeded = await ArticleRepository().getArticles();
    expect(seeded, hasLength(20));

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ArticleListPage)),
    );

    // 主动重新加载：立即断言进入骨架屏状态，再等待真实 Repository 收敛。
    container.read(articleListProvider.notifier).load();
    expect(container.read(articleListProvider).showSkeleton, isTrue);
    await tester.pumpAndSettle();
    expect(container.read(articleListProvider).showSkeleton, isFalse);
    await capture(binding, tester, 'article-list-initial');

    ArticleListState readState() => container.read(articleListProvider);

    var state = readState();
    expect(state.articles, hasLength(20));
    expect(state.visibleCount, 20);
    expect(
      state.visibleArticles.map((article) => article.id).toSet(),
      hasLength(20),
    );

    // 分类筛选：科技 5 篇。
    await tester.tap(find.text('科技'));
    await tester.pumpAndSettle();
    state = readState();
    expect(state.articles, hasLength(5));
    expect(
      state.articles.every((article) => article.category == ArticleCategory.tech),
      isTrue,
    );
    await capture(binding, tester, 'article-list-tech');

    // 难度叠加：科技 + 中级 2 篇。
    await tester.tap(find.text('中级'));
    await tester.pumpAndSettle();
    state = readState();
    expect(state.articles, hasLength(2));
    expect(
      state.articles.every(
        (article) => article.difficulty == ArticleDifficulty.intermediate,
      ),
      isTrue,
    );

    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部难度'));
    await tester.pumpAndSettle();

    // 下拉刷新走真实 Repository。
    final indicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await tester.runAsync(() => indicator.onRefresh());
    await tester.pumpAndSettle();
    state = readState();
    expect(state.articles, hasLength(20));
    expect(state.visibleCount, 20);
    await capture(binding, tester, 'article-list-refreshed');

    // 长列表分批滚动：连续拖动后不应出现重复项。
    final listFinder = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(ListView),
    );
    for (var i = 0; i < 4; i++) {
      await tester.drag(listFinder, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    state = readState();
    expect(state.visibleCount, 20);
    expect(
      state.visibleArticles.map((article) => article.id).toSet(),
      hasLength(20),
    );
    await capture(binding, tester, 'article-list-scrolled');

    // 进入详情。
    await tester.tap(find.text('The Loom and the Ladder'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    await capture(binding, tester, 'article-detail');
  });
}
