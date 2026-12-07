import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/app/app.dart';
import 'package:english_reading/core/theme/app_theme.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/reading_progress.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/repository_providers.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/settings/presentation/reader_settings_controller.dart';
import 'package:english_reading/shared/widgets/skeleton_loader.dart';

import 'package:flutter_test/flutter_test.dart';

class FakeArticleRepository extends ArticleRepository {
  FakeArticleRepository(this.articles, {this.fail = false}) : super();

  final List<Article> articles;
  bool fail;

  @override
  Future<List<Article>> getArticles({String? category, String? difficulty}) async {
    if (fail) throw Exception('fake failure');
    return List<Article>.from(articles);
  }

  @override
  Future<Article?> getArticle(String id) async {
    if (fail) throw Exception('fake failure');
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
    persisted = persisted.copyWith(
      fontSize: ReaderSettings.clampFontSize(value),
    );
  }

  @override
  Future<void> saveLineHeight(double value) async {
    persisted = persisted.copyWith(
      lineHeight: ReaderSettings.clampLineHeight(value),
    );
  }

  @override
  Future<void> saveTheme(ReaderTheme theme) async {
    persisted = persisted.copyWith(theme: theme);
  }
}

class FakeReadingProgressRepository extends ReadingProgressRepository {
  final List<ReadingProgress> saved = [];
  final Map<String, ReadingProgress> records = {};

  @override
  Future<ReadingProgress?> find(String articleId) async => records[articleId];

  @override
  Future<void> save(ReadingProgress progress) async {
    saved.add(progress);
    records[progress.articleId] = progress;
  }
}

class _DetailTestApp extends ConsumerWidget {
  const _DetailTestApp({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(readerSettingsProvider);
    return MaterialApp.router(
      theme: readerThemeData(settings.theme),
      darkTheme: AppTheme.dark,
      themeMode:
          settings.theme == ReaderTheme.dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
    );
  }
}

List<Article> _articles() {
  return [
    Article(
      id: 'seed-1',
      title: 'Sample One',
      coverUrl: '',
      category: ArticleCategory.tech,
      difficulty: ArticleDifficulty.beginner,
      content: [
        'Alpha paragraph.',
        'Beta paragraph.',
        'Gamma paragraph.',
        ...List.generate(12, (index) => 'Filler paragraph $index with enough text to scroll.'),
      ].join('\n\n'),
      wordCount: 90,
      publishedAt: DateTime.utc(2026, 1, 1),
    ),
    Article(
      id: 'seed-2',
      title: 'Sample Two',
      coverUrl: '',
      category: ArticleCategory.business,
      difficulty: ArticleDifficulty.elementary,
      content: 'Second article paragraph.\n\nAnother paragraph.',
      wordCount: 80,
      publishedAt: DateTime.utc(2026, 1, 2),
    ),
    Article(
      id: 'seed-3',
      title: 'Sample Three',
      coverUrl: '',
      category: ArticleCategory.culture,
      difficulty: ArticleDifficulty.intermediate,
      content: 'Third article paragraph.',
      wordCount: 70,
      publishedAt: DateTime.utc(2026, 1, 3),
    ),
  ];
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required FakeArticleRepository articleRepository,
  FakeReaderSettingsRepository? settingsRepository,
  FakeReadingProgressRepository? progressRepository,
  ReaderSettings initialSettings = ReaderSettings.defaults,
  String articleId = 'seed-1',
}) async {
  final settings = settingsRepository ?? FakeReaderSettingsRepository();
  final progress = progressRepository ?? FakeReadingProgressRepository();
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
        articleRepositoryProvider.overrideWithValue(articleRepository),
        readerSettingsRepositoryProvider.overrideWithValue(settings),
        readingProgressRepositoryProvider.overrideWithValue(progress),
        readerSettingsProvider.overrideWith(
          () => ReaderSettingsController(initialSettings),
        ),
      ],
      child: _DetailTestApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('正文按空行分段加载真实内容，不再显示占位假文本', (tester) async {
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
    );

    expect(find.text('Alpha paragraph.'), findsOneWidget);
    expect(find.text('Beta paragraph.'), findsOneWidget);
    expect(find.text('Gamma paragraph.'), findsOneWidget);
    expect(find.textContaining('Long press a word to collect'), findsNothing);
    expect(find.byType(SkeletonLoader), findsNothing);
  });

  testWidgets('字号与行距按钮实时生效并持久化', (tester) async {
    final settingsRepository = FakeReaderSettingsRepository();
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
      settingsRepository: settingsRepository,
    );

    final bodyStyleFinder = find.ancestor(
      of: find.text('Alpha paragraph.'),
      matching: find.byType(AnimatedDefaultTextStyle),
    );
    TextStyle style() =>
        tester.widget<AnimatedDefaultTextStyle>(bodyStyleFinder.first).style;

    expect(style().fontSize, ReaderSettings.defaultFontSize);
    expect(style().height, ReaderSettings.defaultLineHeight);

    await tester.tap(find.bySemanticsLabel('font-size-increase'));
    await tester.tap(find.bySemanticsLabel('line-height-increase'));
    await tester.pumpAndSettle();

    expect(style().fontSize, 18);
    expect(style().height, closeTo(1.6, 1e-9));
    expect(settingsRepository.persisted.fontSize, 18);
    expect(settingsRepository.persisted.lineHeight, closeTo(1.6, 1e-9));
  });

  testWidgets('主题按钮切换夜间与护眼主题且即时生效', (tester) async {
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
    );

    ThemeData currentTheme() =>
        Theme.of(tester.element(find.byType(ArticleDetailPage)));

    expect(currentTheme().colorScheme.surface, AppTheme.light.colorScheme.surface);

    await tester.tap(find.bySemanticsLabel('theme-toggle'));
    await tester.pumpAndSettle();
    expect(currentTheme().colorScheme.surface, AppTheme.dark.colorScheme.surface);

    await tester.tap(find.bySemanticsLabel('theme-toggle'));
    await tester.pumpAndSettle();
    expect(
      currentTheme().colorScheme.surface,
      AppTheme.eyeCare.colorScheme.surface,
    );
  });

  testWidgets('上一篇/下一篇真实跳转，无记录文章从 0 开始', (tester) async {
    final progressRepository = FakeReadingProgressRepository();
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
      progressRepository: progressRepository,
    );

    final firstList = tester.widget<ListView>(find.byType(ListView).first);
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(
      progressRepository.saved.any(
        (progress) => progress.articleId == 'seed-1' && progress.scrollOffset > 0,
      ),
      isTrue,
    );
    expect(firstList.controller!.offset, greaterThan(0));

    await tester.tap(find.text('下一篇'));
    await tester.pumpAndSettle();

    expect(find.text('Sample Two'), findsWidgets);
    expect(find.text('Alpha paragraph.'), findsNothing);
    final secondList = tester.widget<ListView>(find.byType(ListView).first);
    expect(secondList.controller!.offset, 0);
    expect(
      progressRepository.saved.any((progress) => progress.articleId == 'seed-2'),
      isFalse,
    );

    await tester.tap(find.text('上一篇'));
    await tester.pumpAndSettle();
    expect(find.text('Sample One'), findsWidgets);
  });

  testWidgets('正文首屏使用有限淡入位移动画并收敛', (tester) async {
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
    );

    final fadeFinder = find.ancestor(
      of: find.byType(ListView).first,
      matching: find.byType(FadeTransition),
    );
    final slideFinder = find.ancestor(
      of: find.byType(ListView).first,
      matching: find.byType(SlideTransition),
    );

    expect(fadeFinder.evaluate().isNotEmpty, isTrue);
    expect(slideFinder.evaluate().isNotEmpty, isTrue);
    expect(
      tester.widget<FadeTransition>(fadeFinder.first).opacity.value,
      closeTo(1, 1e-6),
    );
    expect(
      tester.widget<SlideTransition>(slideFinder.first).position.value,
      Offset.zero,
    );
  });

  testWidgets('阅读完成触发一次有限庆祝，且不阻塞进度写入', (tester) async {
    final progressRepository = FakeReadingProgressRepository();
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository(_articles()),
      progressRepository: progressRepository,
    );

    final list = tester.widget<ListView>(find.byType(ListView).first);
    list.controller!.jumpTo(list.controller!.position.maxScrollExtent);

    var appeared = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (find.bySemanticsLabel('completion-celebration').evaluate().isNotEmpty) {
        appeared = true;
        break;
      }
    }
    expect(appeared, isTrue);

    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('completion-celebration'), findsNothing);
    expect(
      progressRepository.saved.any(
        (progress) =>
            progress.articleId == 'seed-1' && progress.isCompleted == true,
      ),
      isTrue,
    );

    await tester.tap(find.bySemanticsLabel('font-size-increase'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('completion-celebration'), findsNothing);
  });

  testWidgets('加载失败显示错误态，重试后加载正文', (tester) async {
    final repository = FakeArticleRepository(_articles(), fail: true);
    await _pumpDetail(tester, articleRepository: repository);

    expect(find.text('重试'), findsOneWidget);

    repository.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('Alpha paragraph.'), findsOneWidget);
    expect(find.bySemanticsLabel('detail-error'), findsNothing);
  });

  testWidgets('空正文给出明确提示', (tester) async {
    final empty = Article(
      id: 'seed-1',
      title: 'Empty Article',
      coverUrl: '',
      category: ArticleCategory.daily,
      difficulty: ArticleDifficulty.beginner,
      content: '',
      wordCount: 0,
      publishedAt: DateTime.utc(2026, 1, 4),
    );
    await _pumpDetail(
      tester,
      articleRepository: FakeArticleRepository([empty]),
    );

    expect(find.text('这篇文章暂无正文'), findsOneWidget);
  });
}
