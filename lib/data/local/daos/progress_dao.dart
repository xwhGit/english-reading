import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../../models/reading_progress.dart';

class ProgressDao {
  final AppDatabase _db;

  ProgressDao([AppDatabase? db]) : _db = db ?? AppDatabase();

  Future<ReadingProgress?> findByArticle(String articleId) async {
    final db = await _db.database;
    final rows = await db.query(
      'reading_progress',
      where: 'article_id = ?',
      whereArgs: [articleId],
    );
    if (rows.isEmpty) return null;
    return ReadingProgress.fromJson(rows.first);
  }

  /// 使用 upsert 保证进度写入幂等，进程被杀后重进不丢位置。
  Future<void> save(ReadingProgress progress) async {
    final db = await _db.database;
    await db.insert(
      'reading_progress',
      progress.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ReadingProgress>> recentlyRead({int limit = 20}) async {
    final db = await _db.database;
    final rows = await db.query(
      'reading_progress',
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    return rows.map(ReadingProgress.fromJson).toList();
  }

  /// 列表完成态标识所需的最小查询，避免读取完整进度模型。
  Future<Set<String>> completedIds() async {
    final db = await _db.database;
    final rows = await db.query(
      'reading_progress',
      columns: ['article_id'],
      where: 'is_completed = 1',
    );
    return rows.map((row) => row['article_id'] as String).toSet();
  }
}
