import 'package:sqflite/sqflite.dart';

import '../database.dart';

/// 轻量 KV 存储 DAO，替代独立原生插件，统一走 SQLite。
class ConfigDao {
  final AppDatabase _db;

  ConfigDao([AppDatabase? db]) : _db = db ?? AppDatabase();

  Future<String?> get(String key) async {
    final db = await _db.database;
    final rows = await db.query(
      'app_config',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> set(String key, String value) async {
    final db = await _db.database;
    await db.insert(
      'app_config',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String key) async {
    final db = await _db.database;
    await db.delete('app_config', where: 'key = ?', whereArgs: [key]);
  }
}
