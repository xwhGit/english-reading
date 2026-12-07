import 'package:sqflite/sqflite.dart';

import '../database.dart';
import '../../models/vocabulary_item.dart';

class VocabularyDao {
  final AppDatabase _db;

  VocabularyDao([AppDatabase? db]) : _db = db ?? AppDatabase();

  Future<List<VocabularyItem>> queryAll() async {
    final db = await _db.database;
    final rows = await db.query('vocabulary', orderBy: 'created_at DESC');
    return rows.map(VocabularyItem.fromJson).toList();
  }

  Future<void> insert(VocabularyItem item) async {
    final db = await _db.database;
    await db.insert(
      'vocabulary',
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('vocabulary', where: 'id = ?', whereArgs: [id]);
  }
}
