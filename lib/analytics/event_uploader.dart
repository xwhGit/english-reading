import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'analytics_models.dart';
import 'analytics_service.dart';

/// 上报通道抽象：默认 Mock，可替换为真实 HTTP 实现。
abstract class EventUploader {
  Future<UploadOutcome> upload(List<AnalyticsEvent> events);
}

/// 本地模拟上报：不产生真实网络请求，支持手动切换离线与强制失败。
class MockEventUploader implements EventUploader {
  MockEventUploader({
    bool online = true,
    bool forceFailure = false,
    this.latency = Duration.zero,
    double failureRate = 0,
  })  : online = ValueNotifier<bool>(online),
        forceFailure = ValueNotifier<bool>(forceFailure),
        failureRate = ValueNotifier<double>(failureRate);

  final ValueNotifier<bool> online;
  final ValueNotifier<bool> forceFailure;
  final ValueNotifier<double> failureRate;
  final Duration latency;
  final Random _random = Random();

  final ValueNotifier<List<UploadLogEntry>> logs =
      ValueNotifier<List<UploadLogEntry>>(const []);

  void setOnline(bool value) => online.value = value;

  void setForceFailure(bool value) => forceFailure.value = value;

  @override
  Future<UploadOutcome> upload(List<AnalyticsEvent> events) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final names = events.map((event) => event.eventName).toList(growable: false);
    final randomFailure = failureRate.value > 0 &&
        _random.nextDouble() < failureRate.value;
    final success = online.value && !forceFailure.value && !randomFailure;
    final outcome = UploadOutcome(
      success: success,
      message: success
          ? 'mock accepted ${events.length} events'
          : online.value
              ? 'mock rejected by injected failure'
              : 'offline, events kept in queue',
      at: DateTime.now(),
      count: events.length,
    );
    debugPrint(
      'ANALYTICS_UPLOAD ${success ? 'success' : 'failed'} '
      'count=${events.length} names=$names',
    );
    logs.value = <UploadLogEntry>[
      UploadLogEntry(outcome: outcome, eventNames: names),
      ...logs.value,
    ].take(20).toList(growable: false);
    return outcome;
  }

  void dispose() {
    online.dispose();
    forceFailure.dispose();
    failureRate.dispose();
    logs.dispose();
  }
}

/// 批量上报编排：取待上报事件 → 调用通道 → 标记成功或写入退避时间。
class AnalyticsUploader {
  AnalyticsUploader({
    required this.store,
    required this.uploader,
    Duration? backoffBase,
  }) : _backoffBase = backoffBase ?? const Duration(seconds: 5);

  static const int batchSize = 20;
  static const Duration maxBackoff = Duration(minutes: 5);

  final AnalyticsStore store;
  final EventUploader uploader;
  final Duration _backoffBase;

  final ValueNotifier<bool> isFlushing = ValueNotifier<bool>(false);

  bool get isOnline => uploader is MockEventUploader
      ? (uploader as MockEventUploader).online.value
      : true;

  Future<UploadOutcome?> flush() async {
    if (isFlushing.value) return null;
    isFlushing.value = true;
    try {
      final events = await store.pending(limit: batchSize);
      if (events.isEmpty) return null;
      final outcome = await uploader.upload(events);
      final ids = events.map((event) => event.eventId).toList(growable: false);
      if (outcome.success) {
        await store.markReported(ids, at: outcome.at);
      } else {
        final nextRetry = events.fold<int>(
          0,
          (previous, event) => max(previous, event.retryCount + 1),
        );
        await store.markFailed(
          ids,
          retryCount: nextRetry,
          nextRetryAt: DateTime.now().add(_backoffFor(nextRetry)),
        );
      }
      return outcome;
    } catch (_) {
      return null;
    } finally {
      isFlushing.value = false;
    }
  }

  Duration _backoffFor(int retryCount) {
    final factor = 1 << min(retryCount, 5);
    final delay = _backoffBase * factor;
    return delay > maxBackoff ? maxBackoff : delay;
  }

  void dispose() => isFlushing.dispose();
}
