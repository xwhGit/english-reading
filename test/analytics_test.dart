import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/analytics/analytics_events.dart';
import 'package:english_reading/analytics/analytics_models.dart';
import 'package:english_reading/analytics/analytics_providers.dart';
import 'package:english_reading/analytics/analytics_queries.dart';
import 'package:english_reading/analytics/analytics_service.dart';
import 'package:english_reading/analytics/analytics_tracker.dart';
import 'package:english_reading/analytics/event_uploader.dart';
import 'package:english_reading/analytics/session_tracker.dart';
import 'package:english_reading/data/local/daos/config_dao.dart';
import 'package:english_reading/features/debug/presentation/analytics_debug_page.dart';

class FakeConfigDao extends ConfigDao {
  FakeConfigDao() : super();

  final Map<String, String> values = {};

  @override
  Future<String?> get(String key) async => values[key];

  @override
  Future<void> set(String key, String value) async => values[key] = value;
}

class FakeAnalyticsStore implements AnalyticsStore {
  final Map<String, AnalyticsEvent> records = {};

  List<AnalyticsEvent> get events => records.values.toList(growable: false);

  @override
  Future<void> insert(AnalyticsEvent event) async {
    records.putIfAbsent(event.eventId, () => event);
  }

  @override
  Future<List<AnalyticsEvent>> pending({int limit = 20}) async {
    final now = DateTime.now();
    return events
        .where(
          (event) =>
              event.reportedAt == null &&
              (event.nextRetryAt == null || !event.nextRetryAt!.isAfter(now)),
        )
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<AnalyticsEvent>> recent({int limit = 50}) async {
    final sorted = events.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(limit).toList(growable: false);
  }

  @override
  Future<void> markReported(List<String> ids, {required DateTime at}) async {
    for (final id in ids) {
      final event = records[id];
      if (event != null) records[id] = event.copyWith(reportedAt: at);
    }
  }

  @override
  Future<void> markFailed(
    List<String> ids, {
    required int retryCount,
    required DateTime nextRetryAt,
  }) async {
    for (final id in ids) {
      final event = records[id];
      if (event != null) {
        records[id] = event.copyWith(
          retryCount: retryCount,
          nextRetryAt: nextRetryAt,
        );
      }
    }
  }

  @override
  Future<AnalyticsCounts> counts() async {
    final now = DateTime.now();
    return AnalyticsCounts(
      pending: events.where((event) => event.reportedAt == null).length,
      backoff: events
          .where(
            (event) =>
                event.reportedAt == null &&
                event.nextRetryAt != null &&
                event.nextRetryAt!.isAfter(now),
          )
          .length,
      reported: events.where((event) => event.reportedAt != null).length,
      total: events.length,
    );
  }

  @override
  Future<List<AnalyticsEvent>> queryByNames(
    List<String> names, {
    int limit = 200,
  }) async {
    return events.where((e) => names.contains(e.eventName)).take(limit).toList();
  }

  @override
  Future<void> clearReported() async {
    records.removeWhere((_, event) => event.reportedAt != null);
  }

  @override
  Future<void> clearAll() async {
    records.clear();
  }
}

AnalyticsEvent _event(
  String name, {
  String id = 'evt-1',
  Map<String, dynamic> params = const {},
  DateTime? createdAt,
}) {
  return AnalyticsEvent(
    eventId: id,
    eventName: name,
    params: params,
    createdAt: createdAt ?? DateTime.now(),
  );
}

void main() {
  group('DATA-01 事件模型', () {
    test('track 自动补全公共参数且不覆盖业务参数', () async {
      final store = FakeAnalyticsStore();
      final config = FakeConfigDao();
      final session = SessionTracker()..start();
      final tracker = AnalyticsTracker(
        store: store,
        session: session,
        config: config,
      );
      tracker.setUserId('reader@example.com');

      await tracker.track(
        AnalyticsEvents.articleOpen,
        params: {
          AnalyticsParams.articleId: 'seed-1',
          AnalyticsParams.source: 'list',
        },
      );

      final event = store.events.single;
      expect(event.eventName, 'article_open');
      for (final key in [
        AnalyticsParams.deviceId,
        AnalyticsParams.userId,
        AnalyticsParams.sessionId,
        AnalyticsParams.appVersion,
        AnalyticsParams.platform,
        AnalyticsParams.ts,
      ]) {
        expect(event.params.containsKey(key), isTrue, reason: '缺少 $key');
      }
      expect(event.params[AnalyticsParams.userId], 'reader@example.com');
      expect(event.params[AnalyticsParams.sessionId], session.currentId);
      expect(event.params[AnalyticsParams.articleId], 'seed-1');
      expect(await config.get('analytics_device_id'), isNotNull);
    });

    test('同一 event_id 重复写入只保留一条', () async {
      final store = FakeAnalyticsStore();
      final tracker = AnalyticsTracker(
        store: store,
        session: SessionTracker()..start(),
        config: FakeConfigDao(),
      );
      await tracker.track(AnalyticsEvents.wordCollect, eventId: 'fixed-id');
      await tracker.track(AnalyticsEvents.wordCollect, eventId: 'fixed-id');
      expect(store.events, hasLength(1));
    });
  });

  group('DATA-02 上报策略', () {
    test('批量上报成功后事件标记 reported', () async {
      final store = FakeAnalyticsStore();
      await store.insert(_event(AnalyticsEvents.appOpen, id: 'a'));
      await store.insert(_event(AnalyticsEvents.pageView, id: 'b'));
      final uploader = AnalyticsUploader(
        store: store,
        uploader: MockEventUploader(),
      );

      final outcome = await uploader.flush();

      expect(outcome?.success, isTrue);
      expect((await store.counts()).reported, 2);
      expect((await store.pending()), isEmpty);
    });

    test('离线失败写入退避，时间到达后补报成功', () async {
      final store = FakeAnalyticsStore();
      await store.insert(_event(AnalyticsEvents.wordCollect, id: 'c'));
      final mock = MockEventUploader(online: false);
      final uploader = AnalyticsUploader(
        store: store,
        uploader: mock,
        backoffBase: const Duration(milliseconds: 20),
      );

      final failed = await uploader.flush();
      expect(failed?.success, isFalse);
      var counts = await store.counts();
      expect(counts.backoff, 1);
      expect(store.events.single.retryCount, 1);
      expect(await store.pending(), isEmpty);

      mock.setOnline(true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final retried = await uploader.flush();
      expect(retried?.success, isTrue);
      counts = await store.counts();
      expect(counts.reported, 1);
      expect(counts.backoff, 0);
    });
  });

  group('DATA-03 会话与口径', () {
    test('后台超过阈值回前台切出新会话', () async {
      final session = SessionTracker(
        timeout: const Duration(milliseconds: 30),
      );
      session.start();
      final first = session.currentId;

      session.paused();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(session.resumed(), isFalse);
      expect(session.currentId, first);

      session.paused();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(session.resumed(), isTrue);
      expect(session.currentId, isNot(first));
    });

    test('分析查询按天聚合阅读时长并统计打开→读完漏斗', () async {
      final store = FakeAnalyticsStore();
      await store.insert(
        _event(
          AnalyticsEvents.readDuration,
          id: 'r1',
          params: {AnalyticsParams.seconds: 30},
          createdAt: DateTime(2026, 12, 7, 9),
        ),
      );
      await store.insert(
        _event(
          AnalyticsEvents.readDuration,
          id: 'r2',
          params: {AnalyticsParams.seconds: 60},
          createdAt: DateTime(2026, 12, 7, 10),
        ),
      );
      await store.insert(
        _event(
          AnalyticsEvents.articleOpen,
          id: 'o1',
          params: {AnalyticsParams.articleId: 'seed-1'},
        ),
      );
      await store.insert(
        _event(
          AnalyticsEvents.articleOpen,
          id: 'o2',
          params: {AnalyticsParams.articleId: 'seed-2'},
        ),
      );
      await store.insert(
        _event(
          AnalyticsEvents.articleFinish,
          id: 'f1',
          params: {AnalyticsParams.articleId: 'seed-1'},
        ),
      );

      final summary = await AnalyticsQueries(store).load();
      expect(summary.dailyReads.single.seconds, 90);
      expect(summary.openedArticles, 2);
      expect(summary.finishedArticles, 1);
      expect(summary.finishRate, 0.5);
    });
  });

  testWidgets('DATA-04 调试面板可查看队列并手动补报', (tester) async {
    final store = FakeAnalyticsStore();
    await store.insert(_event(AnalyticsEvents.appOpen, id: 'debug-1'));
    final mock = MockEventUploader();
    final tracker = AnalyticsTracker(
      store: store,
      session: SessionTracker()..start(),
      config: FakeConfigDao(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          analyticsStoreProvider.overrideWithValue(store),
          mockEventUploaderProvider.overrideWithValue(mock),
          analyticsTrackerProvider.overrideWithValue(tracker),
        ],
        child: const MaterialApp(home: AnalyticsDebugPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('埋点调试'), findsWidgets);
    expect(find.text('待上报'), findsWidgets);

    await tester.tap(find.widgetWithText(OutlinedButton, '手动补报'));
    await tester.pumpAndSettle();

    expect(
      store.events.firstWhere((e) => e.eventName == 'app_open').reportedAt,
      isNotNull,
    );
    await tester.scrollUntilVisible(find.text('app_open'), 100);
    expect(find.text('app_open'), findsOneWidget);
  });

  testWidgets('DATA-05 调试面板可模拟离线并写入测试事件', (tester) async {
    final store = FakeAnalyticsStore();
    final mock = MockEventUploader();
    final tracker = AnalyticsTracker(
      store: store,
      session: SessionTracker()..start(),
      config: FakeConfigDao(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          analyticsStoreProvider.overrideWithValue(store),
          mockEventUploaderProvider.overrideWithValue(mock),
          analyticsTrackerProvider.overrideWithValue(tracker),
        ],
        child: const MaterialApp(home: AnalyticsDebugPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '写入测试事件'));
    await tester.pumpAndSettle();

    expect(
      store.events.map((event) => event.eventName),
      contains(AnalyticsEvents.analyticsDebugAction),
    );
    expect(kDebugMode, isTrue);
  });
}
