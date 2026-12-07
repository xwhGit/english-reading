import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../core/constants.dart';
import '../../../data/models/article.dart';
import '../../../data/repositories/article_repository.dart';
import '../../../data/repositories/repository_providers.dart';

enum ArticleListStatus { loading, ready, error }

class ArticleListState {
  const ArticleListState({
    this.status = ArticleListStatus.loading,
    this.articles = const [],
    this.completedIds = const {},
    this.category,
    this.difficulty,
    this.visibleCount = 0,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final ArticleListStatus status;
  final List<Article> articles;
  final Set<String> completedIds;
  final String? category;
  final String? difficulty;
  final int visibleCount;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? errorMessage;

  List<Article> get visibleArticles =>
      articles.take(visibleCount).toList(growable: false);

  bool get hasMore => visibleCount < articles.length;

  bool get showSkeleton => status == ArticleListStatus.loading;

  bool get showEmpty => status == ArticleListStatus.ready && articles.isEmpty;

  bool get showError => status == ArticleListStatus.error;
}

final articleListProvider =
    NotifierProvider<ArticleListController, ArticleListState>(
  ArticleListController.new,
);

class ArticleListController extends Notifier<ArticleListState> {
  /// 首批加载完整 20 篇种子；后续数据超过 20 篇时继续按此步长追加。
  static const int pageSize = 20;

  List<Article> _allArticles = const [];
  Set<String> _completedIds = const {};
  String? _category;
  String? _difficulty;
  int _visibleCount = 0;

  ArticleRepository get _repository => ref.read(articleRepositoryProvider);

  @override
  ArticleListState build() {
    unawaited(Future<void>.microtask(load));
    return const ArticleListState();
  }

  Future<void> load() async {
    state = _buildState(
      status: ArticleListStatus.loading,
      visibleCount: 0,
    );
    await _fetch();
  }

  Future<void> refresh() async {
    unawaited(
      ref.read(analyticsTrackerProvider).track(
            AnalyticsEvents.listRefresh,
            params: {
              AnalyticsParams.articleCount: state.articles.length,
            },
          ),
    );
    _visibleCount = pageSize;
    state = _buildState(
      status: state.status == ArticleListStatus.error
          ? ArticleListStatus.loading
          : state.status,
      visibleCount: _visibleCount,
      isRefreshing: true,
    );
    await _fetch();
  }

  Future<void> retry() => load();

  void setCategory(String? category) {
    if (_category == category) return;
    final previous = _category;
    unawaited(
      ref.read(analyticsTrackerProvider).track(
            AnalyticsEvents.categorySwitch,
            params: {
              AnalyticsParams.category: category == null
                  ? 'all'
                  : AppConstants.categoryKeys[category] ?? category,
              AnalyticsParams.previousCategory: previous == null
                  ? 'all'
                  : AppConstants.categoryKeys[previous] ?? previous,
            },
          ),
    );
    _category = category;
    _visibleCount = pageSize;
    state = _buildState(status: ArticleListStatus.ready);
  }

  void setDifficulty(String? difficulty) {
    if (_difficulty == difficulty) return;
    final previous = _difficulty;
    unawaited(
      ref.read(analyticsTrackerProvider).track(
            AnalyticsEvents.difficultySwitch,
            params: {
              AnalyticsParams.difficulty: difficulty == null
                  ? 'all'
                  : AppConstants.difficultyKeys[difficulty] ?? difficulty,
              AnalyticsParams.previousDifficulty: previous == null
                  ? 'all'
                  : AppConstants.difficultyKeys[previous] ?? previous,
            },
          ),
    );
    _difficulty = difficulty;
    _visibleCount = pageSize;
    state = _buildState(status: ArticleListStatus.ready);
  }

  void clearFilters() {
    _category = null;
    _difficulty = null;
    _visibleCount = pageSize;
    state = _buildState(status: ArticleListStatus.ready);
  }

  void loadMore() {
    if (!state.hasMore || state.isLoadingMore) return;
    _visibleCount = (_visibleCount + pageSize).clamp(0, state.articles.length);
    state = _buildState(status: ArticleListStatus.ready);
  }

  Future<void> _fetch() async {
    try {
      final results = await Future.wait([
        _repository.getArticles(),
        _repository.completedArticleIds(),
      ]);
      _allArticles = results[0] as List<Article>;
      _completedIds = results[1] as Set<String>;
      _visibleCount = pageSize;
      state = _buildState(status: ArticleListStatus.ready);
      unawaited(
        ref.read(analyticsTrackerProvider).track(
              AnalyticsEvents.articleListExposure,
              params: {
                AnalyticsParams.articleCount: state.articles.length,
                if (_category != null) AnalyticsParams.category: _category,
                if (_difficulty != null) AnalyticsParams.difficulty: _difficulty,
              },
            ),
      );
      unawaited(
        ref.read(analyticsTrackerProvider).track(
              AnalyticsEvents.offlineHit,
              params: {AnalyticsParams.source: 'list'},
            ),
      );
    } catch (_) {
      state = _buildState(
        status: ArticleListStatus.error,
        errorMessage: '加载文章失败，请下拉刷新或重试',
      );
    }
  }

  ArticleListState _buildState({
    required ArticleListStatus status,
    int? visibleCount,
    bool isRefreshing = false,
    String? errorMessage,
  }) {
    final categoryKey = _category == null ? null : AppConstants.categoryKeys[_category];
    final difficultyKey = _difficulty == null
        ? null
        : AppConstants.difficultyKeys[_difficulty];
    final filtered = _allArticles.where((article) {
      if (categoryKey != null && article.category.name != categoryKey) {
        return false;
      }
      if (difficultyKey != null && article.difficulty.name != difficultyKey) {
        return false;
      }
      return true;
    }).toList(growable: false);

    final count = visibleCount ?? _visibleCount;
    return ArticleListState(
      status: status,
      articles: filtered,
      completedIds: _completedIds,
      category: _category,
      difficulty: _difficulty,
      visibleCount: count.clamp(0, filtered.length),
      isRefreshing: isRefreshing,
      isLoadingMore: false,
      errorMessage: errorMessage,
    );
  }
}
