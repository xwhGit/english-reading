import '../local/daos/article_dao.dart';
import '../models/article.dart';

/// 文章仓储：当前仅本地数据源，后续可叠加远端 Mock Server 并在此做合并。
class ArticleRepository {
  final ArticleDao _dao;

  ArticleRepository([ArticleDao? dao]) : _dao = dao ?? ArticleDao();

  Future<List<Article>> getArticles({String? category, String? difficulty}) {
    return _dao.queryAll(category: category, difficulty: difficulty);
  }

  Future<Article?> getArticle(String id) => _dao.findById(id);

  Future<void> seedIfEmpty(List<Article> seeds) async {
    final existing = await _dao.queryAll();
    if (existing.isEmpty) {
      await _dao.insertAll(seeds);
    }
  }
}
