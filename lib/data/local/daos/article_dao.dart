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

  /// 原地更新已存在的种子文章，避免 DELETE + INSERT 触发 reading_progress 外键约束。
  Future<void> updateAll(List<Article> articles) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final article in articles) {
      batch.update(
        'articles',
        article.toJson(),
        where: 'id = ?',
        whereArgs: [article.id],
      );
    }
    await batch.commit(noResult: true);
  }
}
