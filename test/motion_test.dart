import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/local/daos/config_dao.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/user.dart';
import 'package:english_reading/data/models/vocabulary_item.dart';
import 'package:english_reading/data/repositories/auth_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/repository_providers.dart';
import 'package:english_reading/features/article/presentation/article_list_controller.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';
import 'package:english_reading/features/auth/presentation/auth_controller.dart';
import 'package:english_reading/features/home/presentation/home_page.dart';
import 'package:english_reading/features/settings/presentation/settings_page.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_controller.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';
import 'package:english_reading/shared/widgets/app_drawer.dart';
import 'package:english_reading/shared/widgets/skeleton_loader.dart';

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(ConfigDao());

  @override
  Future<User?> currentUser() async => const User(
        id: 'fake-1',
        username: 'reader@example.com',
        token: 'fake-token',
      );
}

class FakeReaderSettingsRepository extends ReaderSettingsRepository {
  @override
  Future<ReaderSettings> load() async => ReaderSettings.defaults;

  @override
  Future<void> saveFontSize(double value) async {}

  @override
  Future<void> saveLineHeight(double value) async {}

  @override
  Future<void> saveTheme(ReaderTheme theme) async {}
}

class FakeArticleListController extends ArticleListController {
  FakeArticleListController(this.articles);

  final List<Article> articles;

  @override
  ArticleListState build() => ArticleListState(
        status: ArticleListStatus.ready,
        articles: articles,
        visibleCount: 6,
      );
}

class FakeVocabularyController extends VocabularyController {
  FakeVocabularyController(this.items);

  final List<VocabularyItem> items;

  @override
  VocabularyState build() => VocabularyState(
        status: VocabularyStatus.ready,
        items: items,
      );

  @override
  Future<void> remove(String id) async {
    state = state.copyWith(
      items: state.items.where((item) => item.id != id).toList(),
    );
  }
}

ProviderScope buildScope({
  required Widget child,
  List<Article> articles = const [],
  List<VocabularyItem> vocabulary = const [],
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      readerSettingsRepositoryProvider.overrideWithValue(
        FakeReaderSettingsRepository(),
      ),
      articleListProvider.overrideWith(() => FakeArticleListController(articles)),
      vocabularyProvider.overrideWith(() => FakeVocabularyController(vocabulary)),
    ],
    child: MaterialApp(home: child),
  );
}

List<Article> _articles() => [
      Article(
        id: 'a1',
        title: 'Tech',
        coverUrl: '',
        category: ArticleCategory.tech,
        difficulty: ArticleDifficulty.beginner,
        content: 'hello world',
        wordCount: 2,
        publishedAt: DateTime(2026),
      ),
      Article(
        id: 'a2',
        title: 'Daily',
        coverUrl: '',
        category: ArticleCategory.daily,
        difficulty: ArticleDifficulty.elementary,
        content: 'hello reader',
        wordCount: 2,
        publishedAt: DateTime(2026),
      ),
    ];

List<VocabularyItem> _vocabulary() => [
      VocabularyItem(
        id: 'v1',
        word: 'reader',
        definition: '读者',
        articleId: 'a1',
        sourceOffset: 0,
        createdAt: DateTime(2026),
      ),
    ];

void main() {
  testWidgets('设置页列表项 stagger 渐入且有限时长收敛', (tester) async {
    await tester.pumpWidget(
      buildScope(child: const SettingsPage()),
    );
    await tester.pump(const Duration(milliseconds: 20));

    expect(tester.widgetList<FadeTransition>(find.byType(FadeTransition)).length,
        greaterThanOrEqualTo(4));
    await tester.pumpAndSettle();

    for (final fade in tester.widgetList<FadeTransition>(
      find.byType(FadeTransition),
    )) {
      expect(fade.opacity.value, 1);
    }
    expect(find.text('阅读偏好'), findsOneWidget);
  });

  testWidgets('生词本卡片渐入，删除时横向滑出后再移除', (tester) async {
    await tester.pumpWidget(
      buildScope(child: const VocabularyPage(), vocabulary: _vocabulary()),
    );
    await tester.pumpAndSettle();

    expect(find.text('reader'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('delete-word-reader')));
    await tester.pump(const Duration(milliseconds: 80));

    final slide = tester.widget<AnimatedSlide>(find.byType(AnimatedSlide).first);
    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity).first,
    );
    expect(slide.offset.dx, greaterThan(0));
    expect(opacity.opacity, lessThan(1));

    await tester.pumpAndSettle();
    expect(find.text('reader'), findsNothing);
  });

  testWidgets('HOME-01 首页卡片 stagger 渐入并可收敛', (tester) async {
    await tester.pumpWidget(
      buildScope(child: const HomePage(), articles: _articles()),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.widgetList<FadeTransition>(find.byType(FadeTransition)).length,
        greaterThanOrEqualTo(3));
    await tester.pumpAndSettle();
    expect(find.text('今日推荐'), findsOneWidget);
  });

  testWidgets('HOME-02 侧边栏入场渐入并可收敛', (tester) async {
    await tester.pumpWidget(
      buildScope(
        child: AppDrawer(
          username: 'reader@example.com',
          articleCount: 2,
          completedCount: 0,
          vocabularyCount: 1,
          selectedIndex: 0,
          onNavigate: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.widgetList<FadeTransition>(find.byType(FadeTransition)).length,
        greaterThanOrEqualTo(3));
    await tester.pumpAndSettle();
    expect(find.text('首页'), findsWidgets);
  });

  testWidgets('列表 stagger 渐入与骨架屏 shimmer 均为有限动画', (tester) async {
    await tester.pumpWidget(
      buildScope(child: const ArticleListPage()),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.widgetList<FadeTransition>(find.byType(FadeTransition)).length,
        greaterThanOrEqualTo(2));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      buildScope(child: const MaterialApp(home: SkeletonLoader(itemCount: 3))),
    );
    expect(
      tester.widgetList<ShaderMask>(find.byType(ShaderMask)).length,
      greaterThanOrEqualTo(3),
    );
    await tester.pumpAndSettle();
  });
}
