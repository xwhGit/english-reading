import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:english_reading/core/constants.dart';
import 'package:english_reading/data/local/daos/article_dao.dart';
import 'package:english_reading/data/local/daos/config_dao.dart';
import 'package:english_reading/data/local/daos/progress_dao.dart';
import 'package:english_reading/data/local/daos/vocabulary_dao.dart';
import 'package:english_reading/data/models/article.dart';
import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/models/reading_progress.dart';
import 'package:english_reading/data/models/vocabulary_item.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/auth_repository.dart';
import 'package:english_reading/data/repositories/reader_settings_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';

/// 测试用 AssetBundle：默认从仓库文件读取种子；[fail] 时模拟离线无法加载远端/资源。
class _TestAssetBundle extends AssetBundle {
  _TestAssetBundle({this.fail = false});

  final bool fail;
  int loadCount = 0;

  Future<String> _read(String key) async {
    loadCount++;
    if (fail) throw UnsupportedError('offline: content unavailable');
    return File(key).readAsString();
  }

  @override
  Future<ByteData> load(String key) async {
    final bytes = Uint8List.fromList(utf8.encode(await _read(key)));
    return ByteData.sublistView(bytes);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) => _read(key);

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) async {
    return parser(await _read(key));
  }

  @override
  void evict(String key) {}

  @override
  void clear() {}
}

class _InMemoryArticleDao extends ArticleDao {
  final Map<String, Article> rows = {};
  int insertBatches = 0;
  int updateBatches = 0;

  @override
  Future<List<Article>> queryAll({String? category, String? difficulty}) async {
    final articles = rows.values.where((article) {
      if (category != null && article.category.name != category) return false;
      if (difficulty != null && article.difficulty.name != difficulty) {
        return false;
      }
      return true;
    }).toList();
    articles.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return articles;
  }

  @override
  Future<Article?> findById(String id) async => rows[id];

  @override
  Future<void> insertAll(List<Article> articles) async {
    insertBatches++;
    for (final article in articles) {
      if (rows.containsKey(article.id)) {
        throw StateError('UNIQUE constraint failed: articles.id');
      }
      rows[article.id] = article;
    }
  }

  @override
  Future<void> updateAll(List<Article> articles) async {
    updateBatches++;
    for (final article in articles) {
      rows[article.id] = article;
    }
  }
}

class _InMemoryProgressDao extends ProgressDao {
  final Map<String, ReadingProgress> byArticle = {};
  int saves = 0;

  @override
  Future<ReadingProgress?> findByArticle(String articleId) async =>
      byArticle[articleId];

  @override
  Future<void> save(ReadingProgress progress) async {
    saves++;
    byArticle[progress.articleId] = progress;
  }

  @override
  Future<Set<String>> completedIds() async => byArticle.entries
      .where((entry) => entry.value.isCompleted)
      .map((entry) => entry.key)
      .toSet();
}

class _InMemoryVocabularyDao extends VocabularyDao {
  final Map<String, VocabularyItem> rows = {};

  @override
  Future<List<VocabularyItem>> queryAll() async => rows.values.toList();

  @override
  Future<void> insert(VocabularyItem item) async {
    rows[item.id] = item;
  }

  @override
  Future<void> delete(String id) async {
    rows.remove(id);
  }
}

class _InMemoryConfigDao extends ConfigDao {
  final Map<String, String> values = {};

  @override
  Future<String?> get(String key) async => values[key];

  @override
  Future<void> set(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

Article _cachedArticle() => Article(
      id: 'cached-article',
      title: 'Cached Article',
      coverUrl: '',
      category: ArticleCategory.tech,
      difficulty: ArticleDifficulty.beginner,
      content: 'Offline content stays readable.\n\nSecond paragraph is cached too.',
      wordCount: 10,
      publishedAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  group('离线与数据一致性', () {
    test('重复 seedIfEmpty 不重复导入 20 篇且内容未变时不写库', () async {
      final articles = _InMemoryArticleDao();
      final bundle = _TestAssetBundle();
      final repository = ArticleRepository(
        dao: articles,
        progressDao: _InMemoryProgressDao(),
        bundle: bundle,
      );

      await repository.seedIfEmpty();
      expect(articles.rows, hasLength(20));
      expect(articles.insertBatches, 1);

      await repository.seedIfEmpty();
      await repository.seedIfEmpty();

      final loaded = await repository.getArticles();
      expect(loaded, hasLength(20));
      expect(loaded.map((article) => article.id).toSet(), hasLength(20));
      expect(articles.insertBatches, 1);
      expect(articles.updateBatches, 0);
    });

    test('离线时仓储只读本地缓存，不触发内容加载', () async {
      final article = _cachedArticle();
      final articles = _InMemoryArticleDao()..rows[article.id] = article;
      final progressDao = _InMemoryProgressDao()
        ..byArticle[article.id] = ReadingProgress(
          id: article.id,
          articleId: article.id,
          scrollOffset: 128,
          progressPercent: 0.42,
          updatedAt: DateTime.utc(2026, 1, 1),
        );
      final vocabularyDao = _InMemoryVocabularyDao()
        ..rows['cached-word'] = VocabularyItem(
          id: 'cached-word',
          word: 'offline',
          definition: '离线（缓存）',
          articleId: article.id,
          sourceOffset: 7,
          createdAt: DateTime.utc(2026, 1, 1),
        );
      final configDao = _InMemoryConfigDao()
        ..values[AppConstants.fontSizeKey] = '20.0'
        ..values[AppConstants.lineSpacingKey] = '1.8'
        ..values[AppConstants.themeModeKey] = ReaderTheme.dark.name;
      final bundle = _TestAssetBundle(fail: true);

      final articleRepository = ArticleRepository(
        dao: articles,
        progressDao: progressDao,
        bundle: bundle,
      );

      expect(await articleRepository.getArticles(), hasLength(1));
      expect((await articleRepository.getArticle(article.id))!.content, article.content);
      expect(await articleRepository.completedArticleIds(), isEmpty);
      expect(await ReadingProgressRepository(dao: progressDao).find(article.id),
          isNotNull);
      expect(await VocabularyRepository(vocabularyDao).getAll(), hasLength(1));
      final settings = await ReaderSettingsRepository(configDao: configDao).load();
      expect(settings.fontSize, 20);
      expect(settings.lineHeight, 1.8);
      expect(settings.theme, ReaderTheme.dark);
      expect(bundle.loadCount, 0, reason: '离线读取不应加载种子或远端内容');
    });

    test('同一词同一 sourceOffset 重复收藏幂等', () async {
      final dao = _InMemoryVocabularyDao();
      final repository = VocabularyRepository(dao);
      const articleId = 'cached-article';
      const sourceOffset = 7;
      final id = VocabularyItem.buildId(articleId, 'Offline', sourceOffset);

      Future<void> collect(String word) => repository.collect(
            VocabularyItem(
              id: id,
              word: word,
              definition: '离线（缓存）',
              articleId: articleId,
              sourceOffset: sourceOffset,
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await collect('Offline');
      await collect('offline');
      await collect('OFFLINE');

      final items = await repository.getAll();
      expect(items, hasLength(1));
      expect(items.single.id, id);
      expect(items.single.sourceOffset, sourceOffset);
    });

    test('同一文章进度重复写入只保留一行', () async {
      final dao = _InMemoryProgressDao();
      final repository = ReadingProgressRepository(dao: dao);
      final now = DateTime.utc(2026, 1, 1);
      const articleId = 'cached-article';

      await repository.save(ReadingProgress(
        id: articleId,
        articleId: articleId,
        scrollOffset: 120,
        progressPercent: 0.2,
        updatedAt: now,
      ));
      await repository.save(ReadingProgress(
        id: articleId,
        articleId: articleId,
        scrollOffset: 240,
        progressPercent: 0.4,
        updatedAt: now.add(const Duration(seconds: 1)),
      ));
      // 兼容历史 id 的重复写入：article_id UNIQUE 仍只允许一行。
      await repository.save(ReadingProgress(
        id: 'legacy-progress-id',
        articleId: articleId,
        scrollOffset: 360,
        progressPercent: 0.6,
        updatedAt: now.add(const Duration(seconds: 2)),
      ));

      expect(dao.saves, 3);
      expect(dao.byArticle, hasLength(1));
      final saved = await repository.find(articleId);
      expect(saved!.scrollOffset, 360);
      expect(saved.progressPercent, 0.6);
    });

    test('重复注册同一账号不产生第二条账号记录', () async {
      final config = _InMemoryConfigDao();
      final repository = AuthRepository(config);

      await repository.register('offline-duplicate@example.com', '123456');
      expect(
        repository.register('offline-duplicate@example.com', '123456'),
        throwsA(isA<AuthException>()),
      );

      final accounts = jsonDecode(config.values[AppConstants.mockAccountsKey]!)
          as Map<String, dynamic>;
      expect(
        accounts.keys.where((key) => key == 'offline-duplicate@example.com'),
        hasLength(1),
      );
      expect(await repository.currentUser(), isNotNull);
    });
  });
}
