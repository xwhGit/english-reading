import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/constants.dart';
import 'schema.dart';

/// 本地 SQLite 单例。所有 DAO 通过 [database] 获取连接。
class AppDatabase {
  static final AppDatabase _instance = AppDatabase._internal();

  factory AppDatabase() => _instance;

  AppDatabase._internal();

  Database? _database;

  Future<Database> get database async {
    _database ??= await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, AppConstants.databaseName),
      version: AppConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        for (final sql in DatabaseSchema.createStatements) {
          await db.execute(sql);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // 版本迁移脚本按版本顺序追加，保证从任意旧版本升级结果一致。
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE event_queue ADD COLUMN next_retry_at TEXT',
          );
          await db.execute(DatabaseSchema.indexEventQueueRetry);
        }
      },
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
