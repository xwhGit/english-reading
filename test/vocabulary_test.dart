import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/core/theme/app_theme.dart';
import 'package:english_reading/data/dictionary/mock_dictionary.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/reading_progress.dart';
import 'package:english_reading/data/models/vocabulary_item.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/repository_providers.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/word_pick_overlay.dart';
import 'package:english_reading/features/settings/presentation/reader_settings_controller.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';

import 'package:flutter_test/flutter_test.dart';

class FakeVocabularyRepository extends VocabularyRepository {
  final Map<String, VocabularyItem> items = {};
  bool fail = false;

  @override
  Future<List<VocabularyItem>> getAll() async {
    if (fail) throw Exception('fake vocabulary failure');
    return items.values.toList();
  }

  @override
  Future<void> collect(VocabularyItem item) async {
    items[item.id] = item;
  }

  @override
  Future<void> remove(String id) async {
    items.remove(id);
  }
}

class FakeArticleRepository extends ArticleRepository {
  FakeArticleRepository(this.articles);

  final List<Article> articles;

  @override
  Future<List<Article>> getArticles({String? category, String? difficulty}) async =>
      List<Article>.from(articles);

  @override
  Future<Article?> getArticle(String id) async {
    for (final article in articles) {
      if (article.id == id) return article;
    }
    return null;
  }

  @override
  Future<Set<String>> completedArticleIds() async => const {};
}

class FakeReaderSettingsRepository extends ReaderSettingsRepository {
  @override
  Future<ReaderSettings> load() async => ReaderSettings.defaults;
}

class FakeReadingProgressRepository extends ReadingProgressRepository {
  FakeReadingProgressRepository({Iterable<ReadingProgress>? initial}) {
    for (final progress in initial ?? const <ReadingProgress>[]) {
      records[progress.articleId] = progress;
    }
  }

  final Map<String, ReadingProgress> records = {};

  @override
  Future<ReadingProgress?> find(String articleId) async => records[articleId];

  @override
  Future<void> save(ReadingProgress progress) async {
    records[progress.articleId] = progress;
  }
}

class _TestApp extends ConsumerWidget {
  const _TestApp({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}

Article _article({String id = 'seed-1', required int paragraphCount}) {
  return Article(
    id: id,
    title: 'Vocabulary Source',
    coverUrl: '',
    category: ArticleCategory.tech,
    difficulty: ArticleDifficulty.beginner,
    content: List.generate(
      paragraphCount,
      (index) => index == 0
          ? 'The apprentice watched a loom move in a quiet room.'
          : 'Paragraph $index carries a Target word and enough text to scroll.',
    ).join('\n\n'),
    wordCount: paragraphCount * 12,
    publishedAt: DateTime.utc(2026, 1, 1),
  );
}

GoRouter _router(String initialLocation) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/vocabulary',
          builder: (_, _) => const VocabularyPage(),
        ),
        GoRoute(
          path: '/articles/:id',
          builder: (_, state) => ArticleDetailPage(
            articleId: state.pathParameters['id'] ?? '',
            sourceOffset: int.tryParse(
              state.uri.queryParameters['sourceOffset'] ?? '',
            ),
          ),
        ),
      ],
    );

Future<void> _pumpApp(
  WidgetTester tester, {
  required String initialLocation,
  required FakeVocabularyRepository vocabularyRepository,
  required FakeArticleRepository articleRepository,
  FakeReadingProgressRepository? progressRepository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vocabularyRepositoryProvider.overrideWithValue(vocabularyRepository),
        articleRepositoryProvider.overrideWithValue(articleRepository),
        readerSettingsRepositoryProvider.overrideWithValue(
          FakeReaderSettingsRepository(),
        ),
        readingProgressRepositoryProvider.overrideWithValue(
          progressRepository ?? FakeReadingProgressRepository(),
        ),
        readerSettingsProvider.overrideWith(
          () => ReaderSettingsController(ReaderSettings.defaults),
        ),
      ],
      child: _TestApp(router: _router(initialLocation)),
    ),
  );
  await tester.pumpAndSettle();
}

/// 计算正文中某个单词的屏幕中心，用于模拟真实的长按位置。
Offset _wordCenter(WidgetTester tester, String paragraph, String word) {
  final render = tester.renderObject<RenderParagraph>(find.text(paragraph));
  final start = paragraph.indexOf(word);
  final boxes = render.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + word.length),
  );
  final box = boxes.first;
  return render.localToGlobal(
    Offset((box.left + box.right) / 2, (box.top + box.bottom) / 2),
  );
}

ListView _bodyList(WidgetTester tester) =>
    tester.widget<ListView>(find.byType(ListView).first);

void main() {
  group('取词边界与内置词表', () {
    test('英文单词正则按词边界扩展，支持撇号与相邻空白', () {
      const text = "The apprentice watched a tailor's shop.";
      expect(wordMatchAt(text, 5)!.word, 'apprentice');
      expect(wordMatchAt(text, 5)!.start, 4);
      expect(wordMatchAt(text, 13)!.word, 'apprentice');
      expect(
        wordMatchAt(text, text.indexOf("tailor's") + 2)!.word,
        'tailor\'s',
      );
      expect(wordAtOffset('Hello, world!', 8), 'world');
      expect(wordAtOffset('   ', 1), isNull);
    });

    test('已知词与非词表词都返回非空释义并标注来源', () {
      final known = MockDictionary.lookup('Loom');
      expect(known.meaning, isNotEmpty);
      expect(known.storedDefinition, contains('来源：内置词表'));

      final unknown = MockDictionary.lookup('quantum entanglement');
      expect(unknown.source, DictionarySource.contextual);
      expect(unknown.storedDefinition, contains('语境释义'));
      expect(unknown.storedDefinition, contains('来源：语境占位'));
    });
  });

  group('生词落库与仓储', () {
    test('确定性 ID 与 replace 语义保证同一出处重复收藏幂等', () {
      final id = VocabularyItem.buildId('seed-1', 'Loom', 128);
      expect(id, VocabularyItem.buildId('seed-1', 'loom', 128));
      expect(id, isNot(VocabularyItem.buildId('seed-1', 'loom', 129)));

      final repository = FakeVocabularyRepository();
      VocabularyItem item() => VocabularyItem(
            id: id,
            word: 'loom',
            definition: '织布机（来源：内置词表）',
            articleId: 'seed-1',
            sourceOffset: 128,
            createdAt: DateTime.utc(2026, 1, 1),
          );
      repository.collect(item());
      repository.collect(item());
      expect(repository.items, hasLength(1));

      final restored = VocabularyItem.fromJson(item().toJson());
      expect(restored.articleId, 'seed-1');
      expect(restored.sourceOffset, 128);
      expect(restored.definition, item().definition);
    });

    testWidgets('生词本读取真实仓储、展示释义与来源并可删除', (tester) async {
      final repository = FakeVocabularyRepository();
      final item = VocabularyItem(
        id: VocabularyItem.buildId('seed-1', 'loom', 42),
        word: 'loom',
        definition: '织布机（来源：内置词表）',
        articleId: 'seed-1',
        sourceOffset: 42,
        createdAt: DateTime.utc(2026, 1, 1, 9, 30),
      );
      repository.collect(item);

      await _pumpApp(
        tester,
        initialLocation: '/vocabulary',
        vocabularyRepository: repository,
        articleRepository: FakeArticleRepository([_article(paragraphCount: 4)]),
      );

      expect(find.byKey(const ValueKey('vocabulary-item-loom')), findsOneWidget);
      expect(find.text('织布机（来源：内置词表）'), findsOneWidget);
      expect(find.textContaining('来源：Vocabulary Source'), findsOneWidget);
      expect(find.textContaining('2026-01-01'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('delete-word-loom')));
      await tester.pumpAndSettle();

      expect(repository.items, isEmpty);
      expect(find.byKey(const ValueKey('vocabulary-item-loom')), findsNothing);
      expect(find.byKey(const ValueKey('vocabulary-empty')), findsOneWidget);
    });

    testWidgets('生词仓储出错时展示错误态并可重试', (tester) async {
      final repository = FakeVocabularyRepository()..fail = true;
      await _pumpApp(
        tester,
        initialLocation: '/vocabulary',
        vocabularyRepository: repository,
        articleRepository: FakeArticleRepository([_article(paragraphCount: 2)]),
      );

      expect(find.byKey(const ValueKey('vocabulary-error')), findsOneWidget);
      repository.fail = false;
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('vocabulary-empty')), findsOneWidget);
    });
  });

  group('长按取词与跳回原文', () {
    testWidgets('长按识别单词、落库幂等且收藏动画收敛', (tester) async {
      final repository = FakeVocabularyRepository();
      final article = _article(paragraphCount: 3);
      final paragraph = splitArticleParagraphs(article.content).first.text;

      await _pumpApp(
        tester,
        initialLocation: '/articles/seed-1',
        vocabularyRepository: repository,
        articleRepository: FakeArticleRepository([article]),
      );

      final offsetBefore = _bodyList(tester).controller!.offset;
      await tester.longPressAt(_wordCenter(tester, paragraph, 'apprentice'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('word-pick-apprentice')),
        findsOneWidget,
      );
      final definitionFinder = find.byKey(
        const ValueKey('definition-apprentice'),
      );
      expect(definitionFinder, findsOneWidget);
      expect(tester.widget<Text>(definitionFinder).data!.trim().isNotEmpty, isTrue);
      expect(_bodyList(tester).controller!.offset, offsetBefore);

      await tester.tap(find.byKey(const ValueKey('word-collect-button')));
      await tester.pumpAndSettle();
      expect(repository.items, hasLength(1));
      final saved = repository.items.values.single;
      expect(saved.word, 'apprentice');
      expect(saved.definition, isNotEmpty);
      expect(
        saved.sourceOffset,
        paragraph.indexOf('apprentice'),
      );
      expect(find.text('已收藏'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(_bodyList(tester).controller!.offset, offsetBefore);

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      await tester.longPressAt(_wordCenter(tester, paragraph, 'apprentice'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('word-collect-button')));
      await tester.pumpAndSettle();
      expect(repository.items, hasLength(1));
    });

    testWidgets('显式 sourceOffset 优先于进度恢复且不污染后续进度', (tester) async {
      final repository = FakeVocabularyRepository();
      final article = _article(paragraphCount: 14);
      final paragraphs = splitArticleParagraphs(article.content);
      final target = paragraphs[8];
      final sourceOffset = target.start + target.text.indexOf('Target');

      final progressRepository = FakeReadingProgressRepository(
        initial: [
          ReadingProgress(
            id: 'seed-1',
            articleId: 'seed-1',
            scrollOffset: 0,
            progressPercent: 0,
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );

      await _pumpApp(
        tester,
        initialLocation: '/articles/seed-1?sourceOffset=$sourceOffset',
        vocabularyRepository: repository,
        articleRepository: FakeArticleRepository([article]),
        progressRepository: progressRepository,
      );

      final list = _bodyList(tester);
      expect(list.controller!.offset, greaterThan(0));
      final targetRect = tester.getRect(find.text(target.text));
      final viewportRect = tester.getRect(find.byType(ListView).first);
      expect(targetRect.top, lessThan(viewportRect.bottom));
      expect(targetRect.bottom, greaterThan(viewportRect.top));

      final progress = await progressRepository.find('seed-1');
      expect(progress!.scrollOffset, 0);
    });
  });
}
