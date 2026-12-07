import 'dart:convert';

import 'package:flutter/services.dart';

import '../local/daos/article_dao.dart';
import '../local/daos/progress_dao.dart';
import '../models/article.dart';

/// 文章仓储：本地 SQLite 为唯一数据源，后续可叠加远端 Mock Server 并在此做合并。
class ArticleRepository {
  static const String seedAssetPath = 'assets/data/seed_articles.json';

  final ArticleDao _dao;
  final ProgressDao _progressDao;
  final AssetBundle _bundle;

  ArticleRepository({
    ArticleDao? dao,
    ProgressDao? progressDao,
    AssetBundle? bundle,
  })  : _dao = dao ?? ArticleDao(),
        _progressDao = progressDao ?? ProgressDao(),
        _bundle = bundle ?? rootBundle;

  Future<List<Article>> getArticles({String? category, String? difficulty}) {
    return _dao.queryAll(category: category, difficulty: difficulty);
  }

  Future<Article?> getArticle(String id) => _dao.findById(id);

  /// 首次启动导入内置种子；旧库缺篇时补齐，内容变化时才原地更新。
  /// 使用 UPDATE 而非 REPLACE，避免影响已存在的阅读进度外键。
  /// 内容未变化时不写库，避免每次启动都全量 UPDATE 20 篇正文。
  Future<void> seedIfEmpty() async {
    final seeds = await loadSeedArticles();
    final existing = await _dao.queryAll();
    if (existing.isEmpty) {
      await _dao.insertAll(seeds);
      return;
    }

    final fingerprints = {
      for (final article in existing) article.id: _fingerprint(article),
    };
    final missing = <Article>[];
    final stale = <Article>[];
    for (final seed in seeds) {
      final fingerprint = _fingerprint(seed);
      final previous = fingerprints[seed.id];
      if (previous == null) {
        missing.add(seed);
      } else if (previous != fingerprint) {
        stale.add(seed);
      }
    }
    if (missing.isNotEmpty) await _dao.insertAll(missing);
    if (stale.isNotEmpty) await _dao.updateAll(stale);
  }

  String _fingerprint(Article article) => [
        article.title,
        article.coverUrl,
        article.category.name,
        article.difficulty.name,
        article.content,
        article.wordCount,
        article.publishedAt.toIso8601String(),
      ].join('\u001f');

  Future<List<Article>> loadSeedArticles() async {
    final raw = await _bundle.loadString(seedAssetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// 列表完成态标识：只读进度表，不把数据访问写进页面。
  Future<Set<String>> completedArticleIds() => _progressDao.completedIds();
}
