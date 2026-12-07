import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../data/models/vocabulary_item.dart';
import '../../../data/repositories/repository_providers.dart';

enum VocabularyStatus { loading, ready, error }

class VocabularyState {
  const VocabularyState({
    this.status = VocabularyStatus.loading,
    this.items = const [],
    this.articleTitles = const {},
    this.errorMessage,
  });

  final VocabularyStatus status;
  final List<VocabularyItem> items;
  final Map<String, String> articleTitles;
  final String? errorMessage;

  bool get isLoading => status == VocabularyStatus.loading;
  bool get isError => status == VocabularyStatus.error;
  bool get isEmpty => status == VocabularyStatus.ready && items.isEmpty;

  VocabularyState copyWith({
    VocabularyStatus? status,
    List<VocabularyItem>? items,
    Map<String, String>? articleTitles,
    String? errorMessage,
  }) {
    return VocabularyState(
      status: status ?? this.status,
      items: items ?? this.items,
      articleTitles: articleTitles ?? this.articleTitles,
      errorMessage: errorMessage,
    );
  }
}

/// 生词本状态：真实数据来自 VocabularyRepository，文章标题由 ArticleRepository 补充。
final vocabularyProvider =
    NotifierProvider<VocabularyController, VocabularyState>(
  VocabularyController.new,
);

class VocabularyController extends Notifier<VocabularyState> {
  @override
  VocabularyState build() {
    unawaited(load());
    return const VocabularyState();
  }

  Future<void> load() async {
    final vocabularyRepository = ref.read(vocabularyRepositoryProvider);
    final articleRepository = ref.read(articleRepositoryProvider);
    try {
      final results = await Future.wait<dynamic>([
        vocabularyRepository.getAll(),
        articleRepository.getArticles(),
      ]);
      if (!ref.mounted) return;
      final items = results[0] as List<VocabularyItem>;
      final articles = results[1] as List<dynamic>;
      state = VocabularyState(
        status: VocabularyStatus.ready,
        items: items,
        articleTitles: {
          for (final article in articles) article.id as String: article.title as String,
        },
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = VocabularyState(
        status: VocabularyStatus.error,
        errorMessage: error.toString(),
      );
    }
  }

  /// 先即时移除再落库；失败时回滚，保证删除反馈不等待原生 IO。
  Future<void> remove(String id) async {
    final previous = state;
    final target = previous.items.where((item) => item.id == id).firstOrNull;
    if (target == null) return;
    state = previous.copyWith(
      status: VocabularyStatus.ready,
      items: previous.items.where((item) => item.id != id).toList(),
    );
    try {
      await ref.read(vocabularyRepositoryProvider).remove(id);
      unawaited(
        ref.read(analyticsTrackerProvider).track(
              AnalyticsEvents.wordDelete,
              params: {
                AnalyticsParams.word: target.word,
                AnalyticsParams.articleId: target.articleId,
              },
            ),
      );
      if (ref.mounted) await load();
    } catch (error) {
      if (ref.mounted) {
        state = previous.copyWith(
          status: VocabularyStatus.error,
          errorMessage: error.toString(),
        );
      }
    }
  }
}
