import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../../models/article.dart';

class ArticleDao {
  final AppDatabase _db;

  ArticleDao([AppDatabase? db]) : _db = db ?? AppDatabase();

  Future<List<Article>> queryAll({String? category, String? difficulty}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <Object?>[];
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    if (difficulty != null) {
      where.add('difficulty = ?');
      args.add(difficulty);
    }
    final rows = await db.query(
      'articles',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'published_at DESC',
    );
    return rows.map(Article.fromJson).toList();
  }

  Future<Article?> findById(String id) async {
    final db = await _db.database;
    final rows = await db.query('articles', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Article.fromJson(rows.first);
  }

  Future<void> insertAll(List<Article> articles) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final article in articles) {
      batch.insert(
        'articles',
        article.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}
