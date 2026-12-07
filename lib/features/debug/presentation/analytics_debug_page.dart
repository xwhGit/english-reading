import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_models.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../core/theme/app_palette.dart';

/// 本地埋点调试面板：查看队列、模拟离线/失败、手动补报并展示分析查询结果。
class AnalyticsDebugPage extends ConsumerWidget {
  const AnalyticsDebugPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(analyticsDebugProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('埋点调试'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/settings'),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('读取埋点数据失败：$error')),
        data: (snapshot) => _DebugContent(snapshot: snapshot),
      ),
    );
  }
}

class _DebugContent extends ConsumerWidget {
  const _DebugContent({required this.snapshot});

  final AnalyticsDebugSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mock = ref.read(mockEventUploaderProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        _CountsRow(counts: snapshot.counts),
        const SizedBox(height: 20),
        _Section(
          title: '上下文',
          children: [
            _InfoRow(label: 'device_id', value: snapshot.deviceId),
            _InfoRow(label: 'session_id', value: snapshot.sessionId),
            _InfoRow(label: 'user_id', value: snapshot.userId ?? 'anonymous'),
            _InfoRow(label: 'platform', value: snapshot.platform),
          ],
        ),
        const SizedBox(height: 20),
        _Section(
          title: '上报控制',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('模拟离线'),
              subtitle: const Text('开启后上报失败，事件保留在队列并进入退避'),
              value: !snapshot.online,
              onChanged: (value) => unawaited(
                _act(ref, 'toggle_offline', () async {
                  mock.setOnline(!value);
                }),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('注入上报失败'),
              subtitle: const Text('保持在线但拒绝上报，用于验证 retry_count'),
              value: snapshot.forceFailure,
              onChanged: (value) => unawaited(
                _act(ref, 'toggle_failure', () async {
                  mock.setForceFailure(value);
                }),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => unawaited(
                      _act(ref, 'flush', () => ref.read(analyticsUploaderProvider).flush()),
                    ),
                    child: const Text('手动补报'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => unawaited(
                      _act(ref, 'emit_test', () => ref.read(analyticsTrackerProvider).track(
                            AnalyticsEvents.analyticsDebugAction,
                            params: {AnalyticsParams.action: 'test_event'},
                          )),
                    ),
                    child: const Text('写入测试事件'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => unawaited(
                _act(ref, 'clear_reported', () => ref.read(analyticsStoreProvider).clearReported()),
              ),
              child: const Text('清空已上报'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _Section(
          title: '分析查询',
          children: [
            _InfoRow(
              label: '近 7 日阅读时长',
              value: snapshot.summary.dailyReads.isEmpty
                  ? '无数据'
                  : snapshot.summary.dailyReads
                      .map((item) => '${item.day} ${item.seconds}s')
                      .join(' · '),
            ),
            _InfoRow(
              label: '打开 → 读完',
              value: '${snapshot.summary.openedArticles} → '
                  '${snapshot.summary.finishedArticles} '
                  '(${(snapshot.summary.finishRate * 100).toStringAsFixed(0)}%)',
            ),
          ],
        ),
        const SizedBox(height: 20),
        _Section(
          title: '最近事件',
          children: snapshot.recent.take(10).map(_buildEventTile).toList(),
        ),
        const SizedBox(height: 20),
        _Section(
          title: '最近上报结果',
          children: snapshot.logs.take(5).map(_buildLogTile).toList(),
        ),
      ],
    );
  }

  Future<void> _act(
    WidgetRef ref,
    String action,
    Future<void> Function() run,
  ) async {
    await run();
    await ref.read(analyticsTrackerProvider).track(
          AnalyticsEvents.analyticsDebugAction,
          params: {AnalyticsParams.action: action},
        );
    ref.invalidate(analyticsDebugProvider);
  }

  Widget _buildEventTile(AnalyticsEvent event) {
    final params = event.params.entries
        .where((entry) => entry.key != AnalyticsParams.ts)
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' · ');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(event.eventName, style: const TextStyle(fontSize: 13)),
      subtitle: Text(
        '${event.createdAt.toIso8601String().substring(11, 19)}  $params',
        style: const TextStyle(fontSize: 11, color: AppPalette.graphite),
      ),
      trailing: Text(
        event.isReported ? '已上报' : event.isBackoff ? '退避中' : '待上报',
        style: const TextStyle(fontSize: 11, color: AppPalette.graphite),
      ),
    );
  }

  Widget _buildLogTile(UploadLogEntry log) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        '${log.outcome.success ? '成功' : '失败'} · ${log.outcome.count} 条',
        style: const TextStyle(fontSize: 13),
      ),
      subtitle: Text(
        '${log.outcome.at.toIso8601String().substring(11, 19)}  '
        '${log.outcome.message}',
        style: const TextStyle(fontSize: 11, color: AppPalette.graphite),
      ),
    );
  }
}

class _CountsRow extends StatelessWidget {
  const _CountsRow({required this.counts});

  final AnalyticsCounts counts;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _CountCell(label: '待上报', value: counts.pending),
        _CountCell(label: '退避中', value: counts.backoff),
        _CountCell(label: '已上报', value: counts.reported),
      ],
    );
  }
}

class _CountCell extends StatelessWidget {
  const _CountCell({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: AppPalette.hairline),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppPalette.graphite,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: AppPalette.graphite,
          ),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1, color: AppPalette.hairline),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppPalette.graphite),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
