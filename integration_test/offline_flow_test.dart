import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/analytics/analytics_service.dart';
import 'package:english_reading/data/local/database.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/reading_progress.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';
import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/word_pick_overlay.dart';
import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/features/home/presentation/home_page.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';
import 'package:english_reading/main.dart' as app;

import 'support/harness.dart';

/// iOS 模拟器没有 CLI 飞行模式：在用例内拒绝所有 dart:io HTTP 请求，
/// 结合应用零网络依赖，等价于「应用侧网络请求全部阻断」。
class _DenyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    throw UnsupportedError('offline integration test: network is blocked');
  }
}

const String _offlineEventId = 'offline-flow-event-id';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineOfflineFlowTests();
}

void defineOfflineFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _DenyHttpOverrides();

  testWidgets('离线全链路：列表、详情取词、收藏、进度、幂等与热重启恢复', (tester) async {
    await _startOfflineApp(tester);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);
    expect(find.text('加载文章失败'), findsNothing);
    expect(find.text('没有符合条件的文章'), findsNothing);

    final articles = await ArticleRepository().getArticles();
    expect(articles, hasLength(20));
    await _assertOfflineFilter(tester);
    await capturePlatform(binding, tester, 'offline-list');

    final article = articles.first;
    await tester.tap(find.text(article.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    expect(find.bySemanticsLabel('detail-error'), findsNothing);
    expect(find.bySemanticsLabel('empty-article'), findsNothing);
    final paragraphs = splitArticleParagraphs(article.content);
    expect(paragraphs.length, greaterThanOrEqualTo(3));
    expect(find.text(paragraphs.first.text), findsOneWidget);
    await capturePlatform(binding, tester, 'offline-detail');

    await _changeSettingsOffline(tester);
    final savedProgress = await _saveProgressOffline(tester, article);
    final word = await _collectWordOffline(tester, article, paragraphs);

    await _goToVocabularyFromHome(tester);
    expect(find.byType(VocabularyPage), findsOneWidget);
    expect(find.byKey(ValueKey('vocabulary-item-$word')), findsOneWidget);
    await capturePlatform(binding, tester, 'offline-vocabulary');
    await _assertWriteIdempotency(tester, article, word, savedProgress);

    await tester.pumpWidget(const SizedBox.shrink());
    await app.main(overrides: integrationTestOverrides);
    await tester.pumpAndSettle();
    await _assertPersistedState(tester, binding, expectedProgress: savedProgress);
  });
}

Future<void> _startOfflineApp(WidgetTester tester) async {
  await resetIntegrationState();
  await app.main(overrides: integrationTestOverrides);
  await tester.pumpAndSettle();
}

Future<void> _assertOfflineFilter(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('分类-chip-科技')));
  await tester.pumpAndSettle();
  final tech = await ArticleRepository().getArticles(category: 'tech');
  expect(tech, hasLength(5));
  expect(find.byKey(const ValueKey('分类-chip-科技')), findsOneWidget);
  expect(find.text('没有符合条件的文章'), findsNothing);
  final list = tester.widget<ListView>(
    find
        .descendant(
          of: find.byType(ArticleListPage),
          matching: find.byType(ListView),
        )
        .last,
  );
  list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(find.textContaining('共 ${tech.length} 篇'), findsOneWidget);

  await tester.tap(find.byKey(const ValueKey('分类-chip-全部')));
  await tester.pumpAndSettle();
  expect(find.text('加载文章失败'), findsNothing);
  final allList = tester.widget<ListView>(
    find
        .descendant(
          of: find.byType(ArticleListPage),
          matching: find.byType(ListView),
        )
        .last,
  );
  allList.controller!.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _changeSettingsOffline(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('font-size-increase'));
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('line-height-increase'));
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('theme-toggle'));
  await tester.pumpAndSettle();

  final settings = await ReaderSettingsRepository().load();
  expect(settings.fontSize, greaterThan(ReaderSettings.defaultFontSize));
  expect(settings.lineHeight, greaterThan(ReaderSettings.defaultLineHeight));
  expect(settings.theme, isNot(ReaderTheme.light));
}

Future<ReadingProgress> _saveProgressOffline(
  WidgetTester tester,
  Article article,
) async {
  final list = _detailList(tester);
  list.controller!.jumpTo(300);
  await tester.pumpAndSettle();
  final repository = ReadingProgressRepository();
  await waitUntil(
    tester,
    () async {
      final saved = await repository.find(article.id);
      return saved != null && saved.scrollOffset > 0;
    },
    description: '离线阅读进度落库',
  );
  return (await repository.find(article.id))!;
}

Future<String> _collectWordOffline(
  WidgetTester tester,
  Article article,
  List<ArticleParagraph> paragraphs,
) async {
  final list = _detailList(tester);
  list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
  await tester.pumpAndSettle();

  final lastParagraph = paragraphs.last;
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

  final repository = VocabularyRepository();
  await tester.tap(find.byKey(const ValueKey('word-collect-button')));
  await tester.pumpAndSettle();
  await waitUntil(
    tester,
    () async => (await repository.getAll()).isNotEmpty,
    description: '离线生词落库',
  );

  await tester.tapAt(const Offset(2, 2));
  await tester.pumpAndSettle();
  await tester.longPressAt(centerOfWord(tester, paragraphFinder, word));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('word-collect-button')));
  await tester.pumpAndSettle();
  await tester.tapAt(const Offset(2, 2));
  await tester.pumpAndSettle();

  final items = await repository.getAll();
  final sameWord = items.where((item) => item.word == word).toList();
  expect(sameWord, hasLength(1));
  expect(sameWord.single.articleId, article.id);
  expect(sameWord.single.sourceOffset, expectedOffset);
  return word;
}

Future<void> _assertWriteIdempotency(
  WidgetTester tester,
  Article article,
  String word,
  ReadingProgress savedProgress,
) async {
  final db = await AppDatabase().database;

  await ArticleRepository().seedIfEmpty();
  await ArticleRepository().seedIfEmpty();
  final articleRows = await db.query('articles');
  expect(articleRows, hasLength(20));

  final progressRepository = ReadingProgressRepository();
  await progressRepository.save(savedProgress);
  await progressRepository.save(savedProgress);
  final progressRows = await db.query(
    'reading_progress',
    where: 'article_id = ?',
    whereArgs: [article.id],
  );
  expect(progressRows, hasLength(1));

  final vocabularyRows = await db.query(
    'vocabulary',
    where: 'article_id = ? AND word = ?',
    whereArgs: [article.id, word],
  );
  expect(vocabularyRows, hasLength(1));

  final analytics = AnalyticsService();
  await analytics.track(
    'offline_hit',
    params: {'phase': 'write'},
    eventId: _offlineEventId,
  );
  await analytics.track(
    'offline_hit',
    params: {'phase': 'retry'},
    eventId: _offlineEventId,
  );
  final eventRows = await db.query(
    'event_queue',
    where: 'event_id = ?',
    whereArgs: [_offlineEventId],
  );
  expect(eventRows, hasLength(1));
}

Future<void> _assertPersistedState(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding, {
  ReadingProgress? expectedProgress,
}) async {
  expect(find.byType(LoginPage), findsNothing);

  final db = await AppDatabase().database;
  final articles = await ArticleRepository().getArticles();
  expect(articles, hasLength(20));
  expect((await db.query('articles')), hasLength(20));

  final settings = await ReaderSettingsRepository().load();
  expect(settings.fontSize, greaterThan(ReaderSettings.defaultFontSize));
  expect(settings.lineHeight, greaterThan(ReaderSettings.defaultLineHeight));
  expect(settings.theme, isNot(ReaderTheme.light));

  final vocabulary = await VocabularyRepository().getAll();
  expect(vocabulary, isNotEmpty);
  final word = vocabulary.first.word;
  final articleId = vocabulary.first.articleId;

  final progress = (await ReadingProgressRepository().find(articleId))!;
  expect(progress.scrollOffset, greaterThan(0));
  if (expectedProgress != null) {
    expect(progress.scrollOffset, expectedProgress.scrollOffset);
  }

  final eventRows = await db.query(
    'event_queue',
    where: 'event_id = ?',
    whereArgs: [_offlineEventId],
  );
  expect(eventRows, hasLength(1));

  expect(find.byType(HomePage), findsOneWidget);
  await tester.tap(find.text('开始阅读'));
  await tester.pumpAndSettle();
  expect(find.byType(ArticleListPage), findsOneWidget);
  expect(find.text('加载文章失败'), findsNothing);

  final article = articles.firstWhere((item) => item.id == articleId);
  await tester.tap(find.text(article.title).first);
  await tester.pumpAndSettle();
  expect(find.byType(ArticleDetailPage), findsOneWidget);
  expect(find.bySemanticsLabel('detail-error'), findsNothing);
  final paragraphs = splitArticleParagraphs(article.content);
  expect(find.text(paragraphs.first.text), findsOneWidget);
  await tester.pumpAndSettle();
  expect(
    _detailList(tester).controller!.offset,
    closeTo(progress.scrollOffset, 24),
  );
  await capturePlatform(binding, tester, 'offline-restored');

  await _goToVocabularyFromHome(tester);
  expect(find.byType(VocabularyPage), findsOneWidget);
  expect(find.byKey(ValueKey('vocabulary-item-$word')), findsOneWidget);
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
