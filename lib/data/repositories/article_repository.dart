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

  /// 首次启动导入内置种子；旧库缺篇时补齐，并原地刷新 canonical 内容。
  /// 使用 UPDATE 而非 REPLACE，避免影响已存在的阅读进度外键。
  Future<void> seedIfEmpty() async {
    final seeds = await loadSeedArticles();
    final existing = await _dao.queryAll();
    if (existing.isEmpty) {
      await _dao.insertAll(seeds);
      return;
    }

    final existingIds = existing.map((article) => article.id).toSet();
    final missing = seeds.where((article) => !existingIds.contains(article.id));
    if (missing.isNotEmpty) {
      await _dao.insertAll(missing.toList());
    }
    await _dao.updateAll(seeds);
  }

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
