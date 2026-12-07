import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/reader_settings.dart';
import '../../../data/repositories/repository_providers.dart';

/// 阅读偏好状态：更新即生效，随后异步持久化到 app_config。
final readerSettingsProvider =
    NotifierProvider<ReaderSettingsController, ReaderSettings>(
  () => ReaderSettingsController(),
);

class ReaderSettingsController extends Notifier<ReaderSettings> {
  ReaderSettingsController([ReaderSettings? initialSettings])
      : _initialSettings = initialSettings ?? ReaderSettings.defaults;

  final ReaderSettings _initialSettings;

  @override
  ReaderSettings build() => _initialSettings;

  Future<void> setFontSize(double value) async {
    final fontSize = ReaderSettings.clampFontSize(value);
    state = state.copyWith(fontSize: fontSize);
    await ref.read(readerSettingsRepositoryProvider).saveFontSize(fontSize);
  }

  Future<void> setLineHeight(double value) async {
    final lineHeight = ReaderSettings.clampLineHeight(value);
    state = state.copyWith(lineHeight: lineHeight);
    await ref.read(readerSettingsRepositoryProvider).saveLineHeight(lineHeight);
  }

  Future<void> setTheme(ReaderTheme theme) async {
    state = state.copyWith(theme: theme);
    await ref.read(readerSettingsRepositoryProvider).saveTheme(theme);
  }

  Future<void> cycleTheme() {
    final next = switch (state.theme) {
      ReaderTheme.light => ReaderTheme.dark,
      ReaderTheme.dark => ReaderTheme.eyeCare,
      ReaderTheme.eyeCare => ReaderTheme.light,
    };
    return setTheme(next);
  }
}
