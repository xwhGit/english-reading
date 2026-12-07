import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/settings/presentation/reader_settings_controller.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineArticleDetailFlowTests();
}

void defineArticleDetailFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('文章详情：正文加载、排版调整、主题切换与上下篇', (tester) async {
    await startApp(tester);
    if (screenshotsEnabled && Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);

    final repository = ArticleRepository();
    final articles = await repository.getArticles();
    expect(articles.isNotEmpty, isTrue);
    final current = articles.first;
    final firstParagraph = current.content.split('\n\n').first.trim();
    final nextIndex = articles.indexWhere((article) => article.id == current.id) + 1;

    await tester.tap(find.text(current.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    expect(find.textContaining(firstParagraph.substring(0, 24)), findsWidgets);
    await capture(binding, tester, 'detail-loaded');

    TextStyle bodyStyle() {
      final finder = find.ancestor(
        of: find.text(firstParagraph),
        matching: find.byType(AnimatedDefaultTextStyle),
      );
      return tester.widget<AnimatedDefaultTextStyle>(finder.first).style;
    }

    final beforeFontSize = bodyStyle().fontSize;
    final beforeLineHeight = bodyStyle().height;
    await tester.tap(find.text('A+'));
    await tester.tap(find.text('+'));
    await tester.pumpAndSettle();
    expect(bodyStyle().fontSize, closeTo(beforeFontSize! + 2, 1e-9));
    expect(bodyStyle().height, closeTo(beforeLineHeight! + 0.1, 1e-9));
    await capture(binding, tester, 'detail-typography');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ArticleDetailPage)),
    );
    final beforeTheme = container.read(readerSettingsProvider).theme;
    await tester.tap(find.text(_themeLabel(beforeTheme)));
    await tester.pumpAndSettle();
    expect(container.read(readerSettingsProvider).theme, isNot(beforeTheme));
    await capture(binding, tester, 'detail-theme');

    if (nextIndex < articles.length) {
      await tester.tap(find.text('下一篇'));
      await tester.pumpAndSettle();
      expect(find.text(articles[nextIndex].title), findsWidgets);
      await capture(binding, tester, 'detail-next');

      await tester.tap(find.text('上一篇'));
      await tester.pumpAndSettle();
      expect(find.text(current.title), findsWidgets);
    }
  });
}

String _themeLabel(ReaderTheme theme) {
  return switch (theme) {
    ReaderTheme.light => '浅色',
    ReaderTheme.dark => '夜间',
    ReaderTheme.eyeCare => '护眼',
  };
}
