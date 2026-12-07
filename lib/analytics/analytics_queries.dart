import 'analytics_events.dart';
import 'analytics_service.dart';

class DailyRead {
  const DailyRead({required this.day, required this.seconds});

  final String day;
  final int seconds;
}

class AnalyticsSummary {
  const AnalyticsSummary({
    required this.dailyReads,
    required this.openedArticles,
    required this.finishedArticles,
  });

  final List<DailyRead> dailyReads;
  final int openedArticles;
  final int finishedArticles;

  double get finishRate =>
      openedArticles == 0 ? 0 : finishedArticles / openedArticles;
}

/// 本地分析查询：与 ANALYTICS.md 中的 SQL 口径一致。
class AnalyticsQueries {
  const AnalyticsQueries(this._store);

  final AnalyticsStore _store;

  Future<AnalyticsSummary> load() async {
    final events = await _store.queryByNames(
      const [
        AnalyticsEvents.readDuration,
        AnalyticsEvents.articleOpen,
        AnalyticsEvents.articleFinish,
      ],
      limit: 500,
    );
    final daily = <String, int>{};
    final opened = <String>{};
    final finished = <String>{};
    for (final event in events) {
      switch (event.eventName) {
        case AnalyticsEvents.readDuration:
          final day = event.createdAt.toIso8601String().substring(0, 10);
          final seconds = event.params[AnalyticsParams.seconds];
          if (seconds is num) {
            daily[day] = (daily[day] ?? 0) + seconds.round();
          }
        case AnalyticsEvents.articleOpen:
          final id = event.params[AnalyticsParams.articleId];
          if (id is String) opened.add(id);
        case AnalyticsEvents.articleFinish:
          final id = event.params[AnalyticsParams.articleId];
          if (id is String) finished.add(id);
      }
    }
    final days = daily.keys.toList()..sort();
    return AnalyticsSummary(
      dailyReads: [
        for (final day in days) DailyRead(day: day, seconds: daily[day]!),
      ],
      openedArticles: opened.length,
      finishedArticles: finished.length,
    );
  }
}
