import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local/daos/config_dao.dart';
import 'analytics_models.dart';
import 'analytics_queries.dart';
import 'analytics_service.dart';
import 'analytics_tracker.dart';
import 'event_uploader.dart';
import 'session_tracker.dart';

class AnalyticsDebugSnapshot {
  const AnalyticsDebugSnapshot({
    required this.counts,
    required this.recent,
    required this.logs,
    required this.sessionId,
    required this.deviceId,
    required this.userId,
    required this.online,
    required this.forceFailure,
    required this.platform,
    required this.summary,
  });

  final AnalyticsCounts counts;
  final List<AnalyticsEvent> recent;
  final List<UploadLogEntry> logs;
  final String sessionId;
  final String deviceId;
  final String? userId;
  final bool online;
  final bool forceFailure;
  final String platform;
  final AnalyticsSummary summary;
}

final analyticsStoreProvider = Provider<AnalyticsStore>((ref) {
  return AnalyticsService();
});

final analyticsSessionProvider = Provider<SessionTracker>((ref) {
  final tracker = SessionTracker();
  ref.onDispose(tracker.dispose);
  return tracker;
});

final mockEventUploaderProvider = Provider<MockEventUploader>((ref) {
  final uploader = MockEventUploader();
  ref.onDispose(uploader.dispose);
  return uploader;
});

final eventUploaderProvider = Provider<EventUploader>((ref) {
  return ref.watch(mockEventUploaderProvider);
});

/// 退避基数；测试可 override 为 Duration.zero。
final analyticsBackoffBaseProvider = Provider<Duration>((_) {
  return const Duration(seconds: 5);
});

final analyticsUploaderProvider = Provider<AnalyticsUploader>((ref) {
  final uploader = AnalyticsUploader(
    store: ref.watch(analyticsStoreProvider),
    uploader: ref.watch(eventUploaderProvider),
    backoffBase: ref.watch(analyticsBackoffBaseProvider),
  );
  ref.onDispose(uploader.dispose);
  return uploader;
});

final analyticsTrackerProvider = Provider<AnalyticsTracker>((ref) {
  return AnalyticsTracker(
    store: ref.watch(analyticsStoreProvider),
    session: ref.watch(analyticsSessionProvider),
    config: ConfigDao(),
  );
});

final analyticsDebugProvider = FutureProvider<AnalyticsDebugSnapshot>((ref) async {
  final store = ref.watch(analyticsStoreProvider);
  final mock = ref.watch(mockEventUploaderProvider);
  final tracker = ref.watch(analyticsTrackerProvider);
  final session = ref.watch(analyticsSessionProvider);

  final counts = await store.counts();
  final recent = await store.recent(limit: 20);
  final summary = await AnalyticsQueries(store).load();
  final deviceId = await tracker.resolveDeviceId();

  return AnalyticsDebugSnapshot(
    counts: counts,
    recent: recent,
    logs: mock.logs.value,
    sessionId: session.currentId,
    deviceId: deviceId,
    userId: tracker.userId,
    online: mock.online.value,
    forceFailure: mock.forceFailure.value,
    platform: AnalyticsTracker.platform,
    summary: summary,
  );
});
