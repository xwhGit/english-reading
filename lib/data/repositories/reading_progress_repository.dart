import '../local/daos/progress_dao.dart';
import '../models/reading_progress.dart';

/// 阅读进度仓储：详情页只通过该仓储读取/写入 reading_progress。
class ReadingProgressRepository {
  ReadingProgressRepository({ProgressDao? dao}) : _dao = dao ?? ProgressDao();

  final ProgressDao _dao;

  Future<ReadingProgress?> find(String articleId) =>
      _dao.findByArticle(articleId);

  Future<void> save(ReadingProgress progress) => _dao.save(progress);
}
