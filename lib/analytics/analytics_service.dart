import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../data/local/database.dart';
import 'analytics_models.dart';

/// 事件存储抽象：SQLite 实现与测试用内存实现共用同一接口。
abstract class AnalyticsStore {
  Future<void> insert(AnalyticsEvent event);

  /// 取出可上报事件：未上报且不在退避期。
  Future<List<AnalyticsEvent>> pending({int limit = 20});

  Future<List<AnalyticsEvent>> recent({int limit = 50});

  Future<void> markReported(List<String> ids, {required DateTime at});

  Future<void> markFailed(
    List<String> ids, {
    required int retryCount,
    required DateTime nextRetryAt,
  });

  Future<AnalyticsCounts> counts();

  /// 按事件名批量读取，供分析查询使用。
  Future<List<AnalyticsEvent>> queryByNames(
    List<String> names, {
    int limit = 200,
  });

  Future<void> clearReported();

  Future<void> clearAll();
}

/// 埋点事件队列表：离线落库、批量上报、event_id 幂等去重。
class AnalyticsService implements AnalyticsStore {
  AnalyticsService({AppDatabase? db, Uuid? uuid})
      : _db = db ?? AppDatabase(),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  /// 兼容既有调用：直接用事件名与参数入队，自动生成 event_id。
  Future<void> track(
    String eventName, {
    Map<String, dynamic> params = const {},
    String? eventId,
  }) async {
    await insert(
      AnalyticsEvent(
        eventId: eventId ?? _uuid.v4(),
        eventName: eventName,
        params: params,
      ),
    );
  }

  @override
  Future<void> insert(AnalyticsEvent event) async {
    final db = await _db.database;
    await db.insert(
      'event_queue',
      {
        'event_id': event.eventId,
        'event_name': event.eventName,
        'payload': event.payload,
        'created_at': event.createdAt.toIso8601String(),
        'retry_count': event.retryCount,
        'next_retry_at': event.nextRetryAt?.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<List<AnalyticsEvent>> pending({int limit = 20}) async {
    final rows = await _rawPending(limit);
    return rows.map(AnalyticsEvent.fromRow).toList(growable: false);
  }

  /// 保留旧签名，供既有集成测试直接读取原始行。
  Future<List<Map<String, dynamic>>> pendingEvents({int limit = 20}) =>
      _rawPending(limit);

  Future<List<Map<String, dynamic>>> _rawPending(int limit) async {
    final db = await _db.database;
    return db.query(
      'event_queue',
      where: 'reported_at IS NULL AND (next_retry_at IS NULL OR next_retry_at <= ?)',
      whereArgs: [DateTime.now().toIso8601String()],
      orderBy: 'created_at ASC',
      limit: limit,
    );
  }

  @override
  Future<List<AnalyticsEvent>> recent({int limit = 50}) async {
    final db = await _db.database;
    final rows = await db.query(
      'event_queue',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(AnalyticsEvent.fromRow).toList(growable: false);
  }

  @override
  Future<void> markReported(List<String> ids, {required DateTime at}) async {
    if (ids.isEmpty) return;
    final db = await _db.database;
    await db.update(
      'event_queue',
      {'reported_at': at.toIso8601String()},
      where: 'event_id IN (${_placeholders(ids.length)})',
      whereArgs: ids,
    );
  }

  @override
  Future<void> markFailed(
    List<String> ids, {
    required int retryCount,
    required DateTime nextRetryAt,
  }) async {
    if (ids.isEmpty) return;
    final db = await _db.database;
    await db.update(
      'event_queue',
      {
        'retry_count': retryCount,
        'next_retry_at': nextRetryAt.toIso8601String(),
      },
      where: 'event_id IN (${_placeholders(ids.length)})',
      whereArgs: ids,
    );
  }

  @override
  Future<AnalyticsCounts> counts() async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN reported_at IS NULL THEN 1 ELSE 0 END), 0) AS pending,
        COALESCE(SUM(CASE WHEN reported_at IS NULL AND next_retry_at IS NOT NULL
          AND next_retry_at > ? THEN 1 ELSE 0 END), 0) AS backoff,
        COALESCE(SUM(CASE WHEN reported_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS reported,
        COUNT(*) AS total
      FROM event_queue
      ''',
      [now],
    );
    final row = rows.first;
    return AnalyticsCounts(
      pending: (row['pending'] as int?) ?? 0,
      backoff: (row['backoff'] as int?) ?? 0,
      reported: (row['reported'] as int?) ?? 0,
      total: (row['total'] as int?) ?? 0,
    );
  }

  @override
  Future<void> clearReported() async {
    final db = await _db.database;
    await db.delete('event_queue', where: 'reported_at IS NOT NULL');
  }

  @override
  Future<void> clearAll() async {
    final db = await _db.database;
    await db.delete('event_queue');
  }

  String _placeholders(int count) => List.filled(count, '?').join(',');

  /// 供调试面板读取的一次性快照，避免直接暴露原始 payload 字符串。
  @override
  Future<List<AnalyticsEvent>> queryByNames(
    List<String> names, {
    int limit = 200,
  }) async {
    if (names.isEmpty) return const [];
    final db = await _db.database;
    final rows = await db.query(
      'event_queue',
      where: 'event_name IN (${_placeholders(names.length)})',
      whereArgs: names,
      orderBy: 'created_at ASC',
      limit: limit,
    );
    return rows.map(AnalyticsEvent.fromRow).toList(growable: false);
  }
}

/// 供分析查询使用的事件名集合。
const analyticsSummaryNames = <String>[
  'article_open',
  'article_finish',
  'read_duration',
];
