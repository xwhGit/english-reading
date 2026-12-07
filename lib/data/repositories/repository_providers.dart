import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'article_repository.dart';
import 'reader_settings_repository.dart';
import 'reading_progress_repository.dart';
import 'vocabulary_repository.dart';

final articleRepositoryProvider = Provider<ArticleRepository>((ref) {
  return ArticleRepository();
});

final readerSettingsRepositoryProvider = Provider<ReaderSettingsRepository>((ref) {
  return ReaderSettingsRepository();
});

final readingProgressRepositoryProvider = Provider<ReadingProgressRepository>((ref) {
  return ReadingProgressRepository();
});

final vocabularyRepositoryProvider = Provider<VocabularyRepository>((ref) {
  return VocabularyRepository();
});

/// 列表完成态的派生数据源；完成进度落库后由详情控制器 invalidate 刷新。
final completedArticleIdsProvider = FutureProvider<Set<String>>((ref) async {
  return ref.read(articleRepositoryProvider).completedArticleIds();
});
