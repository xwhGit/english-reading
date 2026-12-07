import '../local/daos/vocabulary_dao.dart';
import '../models/vocabulary_item.dart';

class VocabularyRepository {
  final VocabularyDao _dao;

  VocabularyRepository([VocabularyDao? dao]) : _dao = dao ?? VocabularyDao();

  Future<List<VocabularyItem>> getAll() => _dao.queryAll();

  Future<void> collect(VocabularyItem item) => _dao.insert(item);

  Future<void> remove(String id) => _dao.delete(id);
}
