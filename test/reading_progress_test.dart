import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/core/theme/app_theme.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/reading_progress.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/repository_providers.dart';
import 'package:english_reading/features/article/presentation/article_detail_controller.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';

import 'package:flutter_test/flutter_test.dart';

class FakeArticleRepository extends ArticleRepository {
  FakeArticleRepository(this.articles) : super();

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
  ReaderSettings persisted = ReaderSettings.defaults;

  @override
  Future<ReaderSettings> load() async => persisted;

  @override
  Future<void> saveFontSize(double value) async {
    persisted = persisted.copyWith(fontSize: ReaderSettings.clampFontSize(value));
  }

  @override
  Future<void> saveLineHeight(double value) async {
    persisted = persisted.copyWith(lineHeight: ReaderSettings.clampLineHeight(value));
  }

  @override
  Future<void> saveTheme(ReaderTheme theme) async {
    persisted = persisted.copyWith(theme: theme);
  }
}

class FakeReadingProgressRepository extends ReadingProgressRepository {
  FakeReadingProgressRepository({Iterable<ReadingProgress>? initial}) {
    for (final progress in initial ?? const <ReadingProgress>[]) {
      _records[progress.articleId] = progress;
    }
  }

  final Map<String, ReadingProgress> _records = {};
  final List<ReadingProgress> saved = [];

  Map<String, ReadingProgress> get records => Map.unmodifiable(_records);

  @override
  Future<ReadingProgress?> find(String articleId) async => _records[articleId];

  @override
  Future<void> save(ReadingProgress progress) async {
    saved.add(progress);
    _records[progress.articleId] = progress;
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

List<Article> _articles() {
  final paragraphs = List.generate(
    40,
    (index) => 'Paragraph $index with enough text to make this article scrollable.',
  );
  return [
    Article(
      id: 'seed-1',
      title: 'First Article',
      coverUrl: '',
      category: ArticleCategory.tech,
      difficulty: ArticleDifficulty.beginner,
      content: paragraphs.join('\n\n'),
      wordCount: 320,
      publishedAt: DateTime.utc(2026, 1, 1),
    ),
    Article(
      id: 'seed-2',
      title: 'Second Article',
      coverUrl: '',
      category: ArticleCategory.business,
      difficulty: ArticleDifficulty.elementary,
      content: paragraphs.join('\n\n'),
      wordCount: 320,
      publishedAt: DateTime.utc(2026, 1, 2),
    ),
  ];
}

ReadingProgress _progress(
  String articleId, {
  required int offset,
  required double percent,
  bool completed = false,
  int seconds = 0,
}) {
  return ReadingProgress(
    id: articleId,
    articleId: articleId,
    scrollOffset: offset,
    progressPercent: percent,
    isCompleted: completed,
    totalReadSeconds: seconds,
    updatedAt: DateTime.utc(2026, 1, 3),
  );
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required FakeReadingProgressRepository progressRepository,
  String articleId = 'seed-1',
}) async {
  final router = GoRouter(
    initialLocation: '/articles/$articleId',
    routes: [
      GoRoute(
        path: '/articles/:id',
        builder: (_, state) => ArticleDetailPage(
          articleId: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        articleRepositoryProvider.overrideWithValue(
          FakeArticleRepository(_articles()),
        ),
        readerSettingsRepositoryProvider.overrideWithValue(
          FakeReaderSettingsRepository(),
        ),
        readingProgressRepositoryProvider.overrideWithValue(progressRepository),
      ],
      child: _TestApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
}

ListView _bodyList(WidgetTester tester) =>
    tester.widget<ListView>(find.byType(ListView).first);

void main() {
  test('进度 UPSERT 幂等，累计时长按增量合并而不被覆盖', () async {
    final repository = FakeReadingProgressRepository();
    final container = ProviderContainer(
      overrides: [
        readingProgressRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final controller = container.read(
      articleDetailProvider('seed-1').notifier,
    );

    await controller.saveProgress(
      progressPercent: 0.4,
      scrollOffset: 120,
      additionalSeconds: 2,
    );
    await controller.saveProgress(
      progressPercent: 0.4,
      scrollOffset: 120,
      additionalSeconds: 0,
    );

    expect(repository.records, hasLength(1));
    final saved = await repository.find('seed-1');
    expect(saved!.progressPercent, closeTo(0.4, 1e-9));
    expect(saved.scrollOffset, 120);
    expect(saved.totalReadSeconds, 2);
    container.dispose();
  });

  testWidgets('单篇独立恢复：切换上/下篇时只恢复目标文章自己的位置', (tester) async {
    final repository = FakeReadingProgressRepository(
      initial: [
        _progress('seed-1', offset: 240, percent: 0.45),
        _progress('seed-2', offset: 80, percent: 0.15),
      ],
    );
    await _pumpDetail(tester, progressRepository: repository);

    expect(_bodyList(tester).controller!.offset, closeTo(240, 1));

    await tester.tap(find.text('下一篇'));
    await tester.pumpAndSettle();

    expect(find.text('Second Article'), findsWidgets);
    expect(_bodyList(tester).controller!.offset, closeTo(80, 1));
    final first = await repository.find('seed-1');
    expect(first!.scrollOffset, closeTo(240, 1));
  });

  testWidgets('重建详情页（模拟杀进程后重启）仍按文章恢复进度', (tester) async {
    final repository = FakeReadingProgressRepository(
      initial: [_progress('seed-1', offset: 180, percent: 0.3, seconds: 12)],
    );
    await _pumpDetail(tester, progressRepository: repository);
    expect(_bodyList(tester).controller!.offset, closeTo(180, 1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await _pumpDetail(tester, progressRepository: repository);
    expect(_bodyList(tester).controller!.offset, closeTo(180, 1));
    final saved = await repository.find('seed-1');
    expect(saved!.totalReadSeconds, greaterThanOrEqualTo(12));
  });

  testWidgets('滚动到底部标记完成，详情页以小色块显示已读', (tester) async {
    final repository = FakeReadingProgressRepository();
    await _pumpDetail(tester, progressRepository: repository);

    final controller = _bodyList(tester).controller!;
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final saved = await repository.find('seed-1');
    expect(saved!.isCompleted, isTrue);
    expect(saved.progressPercent, greaterThanOrEqualTo(0.99));
    expect(find.text('已读'), findsOneWidget);
  });

  testWidgets('前台停留按秒累计，页面销毁后保留已累计时长', (tester) async {
    final repository = FakeReadingProgressRepository();
    await _pumpDetail(tester, progressRepository: repository);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final first = await repository.find('seed-1');
    expect(first!.totalReadSeconds, greaterThanOrEqualTo(1));

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final second = await repository.find('seed-1');
    expect(second!.totalReadSeconds, greaterThan(first.totalReadSeconds));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final finalRecord = await repository.find('seed-1');
    expect(
      finalRecord!.totalReadSeconds,
      greaterThanOrEqualTo(second.totalReadSeconds),
    );
  });
}
