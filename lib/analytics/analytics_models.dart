import 'dart:convert';

/// 事件队列中的一条记录；params 为 payload 内展平后的业务参数。
class AnalyticsEvent {
  AnalyticsEvent({
    required this.eventId,
    required this.eventName,
    Map<String, dynamic>? params,
    DateTime? createdAt,
    this.retryCount = 0,
    this.reportedAt,
    this.nextRetryAt,
  })  : params = params ?? const <String, dynamic>{},
        createdAt = createdAt ?? DateTime.now();

  final String eventId;
  final String eventName;
  final Map<String, dynamic> params;
  final DateTime createdAt;
  final int retryCount;
  final DateTime? reportedAt;
  final DateTime? nextRetryAt;

  bool get isReported => reportedAt != null;

  bool get isBackoff =>
      reportedAt == null &&
      nextRetryAt != null &&
      nextRetryAt!.isAfter(DateTime.now());

  AnalyticsEvent copyWith({
    Map<String, dynamic>? params,
    int? retryCount,
    DateTime? reportedAt,
    DateTime? nextRetryAt,
  }) {
    return AnalyticsEvent(
      eventId: eventId,
      eventName: eventName,
      params: params ?? this.params,
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
      reportedAt: reportedAt ?? this.reportedAt,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
    );
  }

  String get payload => jsonEncode(<String, dynamic>{
        'event': eventName,
        'params': params,
        'ts': createdAt.toIso8601String(),
      });

  factory AnalyticsEvent.fromRow(Map<String, dynamic> row) {
    Map<String, dynamic> body = const <String, dynamic>{};
    final raw = row['payload'];
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (_) {
        // 损坏的 payload 不影响其他事件读取。
      }
    }
    final rawParams = body['params'];
    final rawTs = body['ts'];
    return AnalyticsEvent(
      eventId: '${row['event_id']}',
      eventName: '${row['event_name']}',
      params: rawParams is Map
          ? Map<String, dynamic>.from(rawParams)
          : const <String, dynamic>{},
      createdAt: rawTs is String
          ? DateTime.tryParse(rawTs) ?? DateTime.now()
          : DateTime.now(),
      retryCount: (row['retry_count'] as int?) ?? 0,
      reportedAt: _parseDate(row['reported_at']),
      nextRetryAt: _parseDate(row['next_retry_at']),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}

class AnalyticsCounts {
  const AnalyticsCounts({
    required this.pending,
    required this.backoff,
    required this.reported,
    required this.total,
  });

  final int pending;
  final int backoff;
  final int reported;
  final int total;
}

class UploadOutcome {
  const UploadOutcome({
    required this.success,
    required this.message,
    required this.at,
    this.count = 0,
  });

  final bool success;
  final String message;
  final DateTime at;
  final int count;
}

class UploadLogEntry {
  const UploadLogEntry({
    required this.outcome,
    required this.eventNames,
  });

  final UploadOutcome outcome;
  final List<String> eventNames;
}
