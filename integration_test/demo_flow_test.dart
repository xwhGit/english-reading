import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/article_rich_text.dart';
import 'package:english_reading/features/article/presentation/word_pick_overlay.dart';
import 'package:english_reading/features/settings/presentation/settings_page.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineDemoFlowTests();
}

Future<void> _show(WidgetTester tester, Duration duration) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < duration) {
    await tester.pump(const Duration(milliseconds: 16));
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
  await tester.pump();
}

Future<void> _animateAndSettle(
  WidgetTester tester, [
  Duration duration = const Duration(milliseconds: 320),
]) async {
  await _show(tester, duration);
  await tester.pumpAndSettle();
}

void defineDemoFlowTests() {
  testWidgets('完整演示：登录、筛选、转场、取词、高亮、手势、庆祝、生词与设置', (tester) async {
    await startApp(tester);
    await signInIfNeeded(tester);
    // 留出时间让外部录屏开始捕获应用画面。
    await _show(tester, const Duration(seconds: 8));

    // 侧边栏入场 + 跳文章列表
    await tester.tap(find.byIcon(Icons.menu));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('文章列表'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 400));

    // 分类筛选与卡片 stagger
    await tester.tap(find.text('科技'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('全部'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 300));

    final articles = await ArticleRepository().getArticles();
    final article = articles.first;
    await tester.tap(find.text(article.title).first);
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 500));

    final paragraphs = splitArticleParagraphs(article.content);
    final paragraph = paragraphs.first;
    final finder = find.text(paragraph.text).first;

    // 单击有释义词：解释浮层 + 收藏反馈
    final dictionaryWords = dictionaryWordsForArticle(article.content);
    var collectWord = '';
    for (final candidate in dictionaryWords) {
      final index = paragraph.text.toLowerCase().indexOf(candidate);
      if (index < 0) continue;
      collectWord = wordMatchAt(paragraph.text, index)!.word;
      await tester.tapAt(centerOfWord(tester, finder, collectWord));
      await _animateAndSettle(tester);
      await _show(tester, const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey<String>('word-collect-button')));
      await _animateAndSettle(tester);
      await _show(tester, const Duration(milliseconds: 400));
      await tester.tapAt(const Offset(2, 2));
      await _animateAndSettle(tester);
      break;
    }

    // 长按任意词：取词浮层
    final rawWord =
        RegExp(r'[A-Za-z]{4,}').firstMatch(paragraph.text)!.group(0)!;
    final longWord = wordMatchAt(
      paragraph.text,
      paragraph.text.indexOf(rawWord),
    )!.word;
    await tester.longPressAt(centerOfWord(tester, finder, longWord));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 500));
    await tester.tapAt(const Offset(2, 2));
    await _animateAndSettle(tester);

    // 字号、行距与主题切换
    await tester.tap(find.text('A+'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('+'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('浅色'));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 400));

    // 滚动到底：进度 + 完成庆祝
    final list = find.descendant(
      of: find.byType(ArticleDetailPage),
      matching: find.byType(ListView),
    );
    for (var i = 0; i < 8; i++) {
      await tester.drag(list.first, const Offset(0, -320));
      await _animateAndSettle(tester);
    }
    await _show(tester, const Duration(milliseconds: 700));

    // 分享（剪贴板）反馈
    await tester.tap(find.byKey(const ValueKey<String>('article-share-button')));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 500));

    // 手势返回：跟手取消 + 完成返回
    var gesture = await tester.startGesture(const Offset(8, 400));
    await gesture.moveBy(const Offset(120, 0));
    await _show(tester, const Duration(milliseconds: 400));
    await gesture.up();
    await _animateAndSettle(tester);
    gesture = await tester.startGesture(const Offset(8, 400));
    await gesture.moveBy(const Offset(340, 0));
    await gesture.up();
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 400));

    // 生词本 -> 跳回目标词高亮激活
    await tester.tap(find.byKey(const ValueKey<String>('tab-vocabulary')));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(milliseconds: 400));
    expect(find.byType(VocabularyPage), findsOneWidget);

    if (collectWord.isNotEmpty) {
      final items = await VocabularyRepository().getAll();
      expect(items.isNotEmpty, isTrue);
      await tester.tap(
        find.byKey(ValueKey<String>('vocabulary-item-${items.first.word}')),
      );
      await _animateAndSettle(tester);
      await _show(tester, const Duration(milliseconds: 800));
    }

    // 设置页 stagger 入场
    await tester.tap(find.byKey(const ValueKey<String>('tab-settings')));
    await _animateAndSettle(tester);
    await _show(tester, const Duration(seconds: 4));
    expect(find.byType(SettingsPage), findsOneWidget);
  });
}
