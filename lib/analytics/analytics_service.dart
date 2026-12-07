import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../data/local/database.dart';

/// 埋点服务：事件先入本地队列表，再由上报器批量发送，UI 不阻塞。
class AnalyticsService {
  final AppDatabase _db;
  final Uuid _uuid;

  AnalyticsService({AppDatabase? db, Uuid? uuid})
      : _db = db ?? AppDatabase(),
        _uuid = uuid ?? const Uuid();

  /// [eventId] 用于失败重试 / 补报时保持同一事件身份，配合主键去重避免重复落库。
  Future<void> track(
    String eventName, {
    Map<String, dynamic> params = const {},
    String? eventId,
  }) async {
    final db = await _db.database;
    await db.insert(
      'event_queue',
      {
        'event_id': eventId ?? _uuid.v4(),
        'event_name': eventName,
        'payload': jsonEncode({
          'event': eventName,
          'params': params,
          'ts': DateTime.now().toIso8601String(),
        }),
        'created_at': DateTime.now().toIso8601String(),
        'retry_count': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// 返回待上报事件，由上层批量上报器消费并删除。
  Future<List<Map<String, dynamic>>> pendingEvents() async {
    final db = await _db.database;
    return db.query(
      'event_queue',
      where: 'reported_at IS NULL',
      orderBy: 'created_at ASC',
    );
  }

  Future<int> clearReported() async {
    final db = await _db.database;
    return db.delete('event_queue', where: 'reported_at IS NOT NULL');
  }
}
