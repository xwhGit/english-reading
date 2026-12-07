import 'package:material_ui/material_ui.dart';

class AppTheme {
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
      );

  /// 护眼主题：暖色低对比背景，适合夜间长时间阅读。
  static ThemeData get eyeCare => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5E6C8),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.amber,
          surface: const Color(0xFFF5E6C8),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFF3E2F1C)),
          bodyMedium: TextStyle(color: Color(0xFF3E2F1C)),
        ),
      );
}
