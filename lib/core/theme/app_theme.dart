import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

class AppTheme {
  static const TextTheme _textTheme = TextTheme(
    displayLarge: TextStyle(
      fontSize: 40,
      height: 1.1,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    ),
    titleLarge: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
    ),
  );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: AppPalette.ink,
          onPrimary: AppPalette.paper,
          secondary: AppPalette.signal,
          onSecondary: AppPalette.ink,
          surface: AppPalette.paper,
          onSurface: AppPalette.ink,
          error: AppPalette.error,
        ),
        scaffoldBackgroundColor: AppPalette.paper,
        textTheme: _textTheme,
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.dark(
          primary: AppPalette.paper,
          onPrimary: AppPalette.ink,
          secondary: AppPalette.signal,
          onSecondary: AppPalette.ink,
          surface: AppPalette.inkSoft,
          onSurface: AppPalette.paper,
          error: AppPalette.error,
        ),
        scaffoldBackgroundColor: AppPalette.ink,
        textTheme: _textTheme,
      );

  /// 护眼主题：低对比暖灰纸面，保持黑白基调。
  static ThemeData get eyeCare => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppPalette.eyeCareSurface,
        colorScheme: const ColorScheme.light(
          primary: AppPalette.eyeCareInk,
          onPrimary: AppPalette.paper,
          secondary: AppPalette.signal,
          onSecondary: AppPalette.ink,
          surface: AppPalette.eyeCareSurface,
          onSurface: AppPalette.eyeCareInk,
          error: AppPalette.error,
        ),
        textTheme: _textTheme,
      );
}
