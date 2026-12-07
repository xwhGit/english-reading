import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/article_rich_text.dart';
import 'package:english_reading/features/article/presentation/word_pick_overlay.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineVocabularyFlowTests();
}

void defineVocabularyFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('生词与收藏：取词、幂等、生词本、跳回原文与删除', (tester) async {
    await startApp(tester);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();

    final articles = await ArticleRepository().getArticles();
    expect(articles.isNotEmpty, isTrue);
    final article = articles.first;
    await tester.tap(find.text(article.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);

    final paragraphs = splitArticleParagraphs(article.content);
    expect(paragraphs.length, greaterThan(1));

    // 单击有内置释义的词只展示解释，不写入生词表。
    final dictionaryWords = dictionaryWordsForArticle(article.content);
    final firstParagraph = paragraphs.first;
    final firstFinder = find.text(firstParagraph.text).first;
    var tappedDefinitionWord = false;
    for (final candidate in dictionaryWords) {
      final index = firstParagraph.text.toLowerCase().indexOf(candidate);
      if (index < 0) continue;
      final tapWord = wordMatchAt(firstParagraph.text, index)!.word;
      await tester.tapAt(centerOfWord(tester, firstFinder, tapWord));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('word-pick-$tapWord')), findsOneWidget);
      await capturePlatform(binding, tester, 'word-single-tap');
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      tappedDefinitionWord = true;
      break;
    }
    expect(tappedDefinitionWord, isTrue);

    final lastParagraph = paragraphs.last;
    final bottomList = _detailList(tester);
    bottomList.controller!.jumpTo(bottomList.controller!.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final rawWord = RegExp(r'[A-Za-z]{4,}')
        .firstMatch(lastParagraph.text)!
        .group(0)!;
    final match = wordMatchAt(
      lastParagraph.text,
      lastParagraph.text.indexOf(rawWord),
    )!;
    final word = match.word;
    final expectedOffset = lastParagraph.start + match.start;
    final paragraphFinder = find.text(lastParagraph.text).first;

    await tester.longPressAt(centerOfWord(tester, paragraphFinder, word));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('word-pick-$word')), findsOneWidget);

    final definition = tester.widget<Text>(
      find.byKey(ValueKey('definition-$word')),
    ).data!;
    expect(definition.trim().isNotEmpty, isTrue);
    expect(definition, contains('来源：'));
    await capturePlatform(binding, tester, 'word-pick');

    final repository = VocabularyRepository();
    await tester.tap(find.byKey(const ValueKey('word-collect-button')));
    await tester.pumpAndSettle();
    expect(find.text('已收藏'), findsOneWidget);
    await waitUntil(
      tester,
      () async => (await repository.getAll()).isNotEmpty,
      description: '生词落库',
    );
    var items = await repository.getAll();
    expect(items, hasLength(1));
    expect(items.first.word, word);
    expect(items.first.articleId, article.id);
    expect(items.first.sourceOffset, expectedOffset);
    expect(items.first.definition.trim().isNotEmpty, isTrue);
    await capturePlatform(binding, tester, 'collect-feedback');

    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    await tester.longPressAt(centerOfWord(tester, paragraphFinder, word));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('word-collect-button')));
    await tester.pumpAndSettle();
    items = await repository.getAll();
    expect(items, hasLength(1));
    await capturePlatform(binding, tester, 'word-idempotent');

    _detailList(tester).controller!.jumpTo(0);
    await tester.pumpAndSettle();
    await waitUntil(
      tester,
      () async {
        final progress = await ReadingProgressRepository().find(article.id);
        return progress != null && progress.scrollOffset < 40;
      },
      description: '回到文章顶部后的进度落库',
    );

    await _goToVocabularyFromHome(tester);
    expect(find.byType(VocabularyPage), findsOneWidget);
    expect(
      find.byKey(ValueKey('vocabulary-item-$word')),
      findsOneWidget,
    );
    expect(find.textContaining(definition.substring(0, 4)), findsWidgets);
    expect(find.textContaining('来源：${article.title}'), findsOneWidget);
    await capturePlatform(binding, tester, 'vocab-list');

    await tester.tap(find.byKey(ValueKey('vocabulary-item-$word')));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    final jumpedList = _detailList(tester);
    expect(jumpedList.controller!.offset, greaterThan(0));
    final targetRect = tester.getRect(paragraphFinder);
    final viewportRect = tester.getRect(
      find
          .descendant(
            of: find.byType(ArticleDetailPage),
            matching: find.byType(ListView),
          )
          .first,
    );
    expect(targetRect.top, lessThan(viewportRect.bottom));
    expect(targetRect.bottom, greaterThan(viewportRect.top));
    final afterJump = await ReadingProgressRepository().find(article.id);
    expect(afterJump!.scrollOffset, lessThan(40));
    await tester.pumpAndSettle();
    final activeSpan = _wordSpan(tester, paragraphFinder, word);
    expect(activeSpan.style?.fontWeight, FontWeight.w700);
    expect(activeSpan.style?.background, isNotNull);
    await capturePlatform(binding, tester, 'vocab-jump');

    GoRouter.of(tester.element(find.byType(ArticleDetailPage)))
        .go('/vocabulary');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('delete-word-$word')));
    await tester.pumpAndSettle();
    await waitUntil(
      tester,
      () async => (await repository.getAll()).isEmpty,
      description: '删除生词落库',
    );
    expect(find.byKey(const ValueKey('vocabulary-empty')), findsOneWidget);
    await capturePlatform(binding, tester, 'vocab-deleted');
  });
}

Iterable<TextSpan> _spans(InlineSpan span) sync* {
  if (span is! TextSpan) return;
  yield span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _spans(child);
  }
}

TextSpan _wordSpan(WidgetTester tester, Finder paragraphFinder, String word) {
  final rich = tester.widget<RichText>(
    find.descendant(of: paragraphFinder, matching: find.byType(RichText)),
  );
  return _spans(rich.text).firstWhere((span) => span.text == word);
}

Future<void> _goToVocabularyFromHome(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.arrow_back));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.menu));
  await tester.pumpAndSettle();
  await tester.tap(find.text('生词本'));
  await tester.pumpAndSettle();
}

ListView _detailList(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(ArticleDetailPage),
    matching: find.byType(ListView),
  );
  return tester.widget<ListView>(finder.first);
}
