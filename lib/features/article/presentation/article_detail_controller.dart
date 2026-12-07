import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../data/models/article.dart';
import '../../../data/models/reading_progress.dart';
import '../../../data/repositories/repository_providers.dart';

/// 前台阅读时长的落库间隔。集成测试可覆盖为更短间隔，避免真实秒级等待。
final readingTickIntervalProvider = Provider<Duration>(
  (_) => const Duration(seconds: 1),
);

enum ArticleDetailStatus { loading, ready, error }

class ArticleDetailState {
  const ArticleDetailState({
    this.status = ArticleDetailStatus.loading,
    this.article,
    this.previousArticle,
    this.nextArticle,
    this.progress,
    this.errorMessage,
  });

  final ArticleDetailStatus status;
  final Article? article;
  final Article? previousArticle;
  final Article? nextArticle;
  final ReadingProgress? progress;
  final String? errorMessage;

  bool get isLoading => status == ArticleDetailStatus.loading;
  bool get isError => status == ArticleDetailStatus.error;

  ArticleDetailState copyWith({
    ArticleDetailStatus? status,
    Article? article,
    Article? previousArticle,
    Article? nextArticle,
    ReadingProgress? progress,
    String? errorMessage,
  }) {
    return ArticleDetailState(
      status: status ?? this.status,
      article: article ?? this.article,
      previousArticle: previousArticle ?? this.previousArticle,
      nextArticle: nextArticle ?? this.nextArticle,
      progress: progress ?? this.progress,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// 详情数据状态：正文、相邻文章与进度写入都经 Controller 访问仓储。
/// 每个 articleId 拥有独立 Notifier，避免上/下篇共用同一份进度。
final articleDetailProvider = NotifierProvider.family<
    ArticleDetailController, ArticleDetailState, String>(
  (articleId) => ArticleDetailController(articleId),
);

class ArticleDetailController extends Notifier<ArticleDetailState> {
  ArticleDetailController(this.articleId);

  final String articleId;
  Future<void> _writeQueue = Future.value();

  @override
  ArticleDetailState build() {
    unawaited(_fetch());
    return const ArticleDetailState();
  }

  Future<void> retry() async {
    state = const ArticleDetailState();
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final repository = ref.read(articleRepositoryProvider);
      final article = await repository.getArticle(articleId);
      if (article == null) {
        final progress = await ref
            .read(readingProgressRepositoryProvider)
            .find(articleId);
        state = ArticleDetailState(
          status: ArticleDetailStatus.ready,
          progress: progress,
        );
        return;
      }

      final results = await Future.wait<dynamic>([
        repository.getArticles(),
        ref.read(readingProgressRepositoryProvider).find(articleId),
      ]);
      final articles = results[0] as List<Article>;
      final index = articles.indexWhere((item) => item.id == articleId);
      state = ArticleDetailState(
        status: ArticleDetailStatus.ready,
        article: article,
        previousArticle: index > 0 ? articles[index - 1] : null,
        nextArticle: index >= 0 && index + 1 < articles.length
            ? articles[index + 1]
            : null,
        progress: results[1] as ReadingProgress?,
      );
      unawaited(
        ref.read(analyticsTrackerProvider).track(
              AnalyticsEvents.offlineHit,
              params: {
                AnalyticsParams.source: 'detail',
                AnalyticsParams.articleId: articleId,
              },
            ),
      );
    } catch (error) {
      state = ArticleDetailState(
        status: ArticleDetailStatus.error,
        errorMessage: error.toString(),
      );
    }
  }

  /// 串行写入并在每次落库前重读最新值，避免滚动节流与计时 flush 互相覆盖。
  /// 仓储层使用 ConflictAlgorithm.replace，重复写入不会产生重复行。
  Future<void> saveProgress({
    double? progressPercent,
    int? scrollOffset,
    bool? isCompleted,
    int additionalSeconds = 0,
  }) {
    Future<void> persist() => _persist(
          progressPercent: progressPercent,
          scrollOffset: scrollOffset,
          isCompleted: isCompleted,
          additionalSeconds: additionalSeconds,
        );
    final task = _writeQueue.then(
      (_) => persist(),
      onError: (Object _) => persist(),
    );
    _writeQueue = task.catchError((Object _) {});
    return task;
  }

  Future<void> _persist({
    double? progressPercent,
    int? scrollOffset,
    bool? isCompleted,
    required int additionalSeconds,
  }) async {
    final now = DateTime.now();
    final repository = ref.read(readingProgressRepositoryProvider);
    final latest = await repository.find(articleId);
    final base = latest ??
        ReadingProgress(
          id: articleId,
          articleId: articleId,
          updatedAt: now,
        );
    final next = base.copyWith(
      progressPercent: progressPercent?.clamp(0.0, 1.0).toDouble(),
      scrollOffset: scrollOffset,
      isCompleted: isCompleted == true ? true : null,
      totalReadSeconds: additionalSeconds > 0
          ? base.totalReadSeconds + additionalSeconds
          : null,
      updatedAt: now,
    );
    await repository.save(next);
    if (ref.mounted) {
      state = state.copyWith(progress: next);
    }
    if (next.isCompleted) {
      ref.invalidate(completedArticleIdsProvider);
    }
  }
}
