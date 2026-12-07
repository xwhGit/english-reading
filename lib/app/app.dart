import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_lifecycle.dart';
import '../core/theme/app_theme.dart';
import '../data/models/reader_settings.dart';
import '../features/settings/presentation/reader_settings_controller.dart';
import 'router.dart';

ThemeData readerThemeData(ReaderTheme theme) {
  return switch (theme) {
    ReaderTheme.light => AppTheme.light,
    ReaderTheme.dark => AppTheme.dark,
    ReaderTheme.eyeCare => AppTheme.eyeCare,
  };
}

class EnglishReadingApp extends ConsumerWidget {
  const EnglishReadingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(readerSettingsProvider);
    final isDark = settings.theme == ReaderTheme.dark;

    return AnalyticsLifecycle(
      child: MaterialApp.router(
        title: '英语阅读学习',
        theme: readerThemeData(settings.theme),
        darkTheme: AppTheme.dark,
        themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
