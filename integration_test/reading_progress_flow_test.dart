import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineReadingProgressFlowTests();
}

void defineReadingProgressFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阅读进度：恢复、上下篇独立、完成态与累计时长', (tester) async {
    await startApp(tester);
    if (screenshotsEnabled && Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await signInIfNeeded(tester);

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);

    final articles = await ArticleRepository().getArticles();
    expect(articles.length, greaterThanOrEqualTo(2));
    final first = articles[0];
    final second = articles[1];
    final progressRepository = ReadingProgressRepository();

    await tester.tap(find.text(first.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);

    final firstList = _detailList(tester);
    firstList.controller!.jumpTo(300);
    await tester.pumpAndSettle();
    await waitUntil(
      tester,
      () async {
        final saved = await progressRepository.find(first.id);
        return saved != null && saved.scrollOffset > 0;
      },
      description: '首篇阅读进度落库',
    );
    final firstSaved = (await progressRepository.find(first.id))!;
    expect(firstSaved.scrollOffset, greaterThan(0));
    await capture(binding, tester, 'progress-scrolled');

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);

    await tester.tap(find.text(first.title).first);
    await tester.pumpAndSettle();
    final restored = _detailList(tester).controller!.offset;
    expect(restored, closeTo(firstSaved.scrollOffset, 24));
    await capture(binding, tester, 'progress-restored');

    await tester.tap(find.text('下一篇'));
    await tester.pumpAndSettle();
    expect(find.text(second.title), findsWidgets);
    final secondList = _detailList(tester);
    expect(secondList.controller!.offset, 0);

    secondList.controller!.jumpTo(120);
    await tester.pumpAndSettle();
    final secondSaved = await progressRepository.find(second.id);
    expect(secondSaved, isNotNull);
    expect(secondSaved!.scrollOffset, greaterThan(0));
    await capture(binding, tester, 'progress-independent');

    await tester.tap(find.text('上一篇'));
    await tester.pumpAndSettle();
    expect(
      _detailList(tester).controller!.offset,
      closeTo(firstSaved.scrollOffset, 24),
    );

    final bottomList = _detailList(tester);
    bottomList.controller!.jumpTo(bottomList.controller!.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final completed = await progressRepository.find(first.id);
    expect(completed!.isCompleted, isTrue);
    expect(find.text('已读'), findsOneWidget);
    await capture(binding, tester, 'progress-completed');

    final beforeSeconds = completed.totalReadSeconds;
    await waitUntil(
      tester,
      () async {
        final after = await progressRepository.find(first.id);
        return after != null && after.totalReadSeconds > beforeSeconds;
      },
      description: '阅读时长累计',
    );
    await capture(binding, tester, 'progress-duration');
  });
}

ListView _detailList(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(ArticleDetailPage),
    matching: find.byType(ListView),
  );
  return tester.widget<ListView>(finder.first);
}
