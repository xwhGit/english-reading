/// 阅读排版与主题偏好，落库时主题使用枚举名（light / dark / eyeCare）。
enum ReaderTheme { light, dark, eyeCare }

class ReaderSettings {
  const ReaderSettings({
    this.fontSize = defaultFontSize,
    this.lineHeight = defaultLineHeight,
    this.theme = ReaderTheme.light,
  });

  static const double minFontSize = 14;
  static const double maxFontSize = 24;
  static const double defaultFontSize = 16;
  static const double minLineHeight = 1.2;
  static const double maxLineHeight = 2;
  static const double defaultLineHeight = 1.5;

  static const ReaderSettings defaults = ReaderSettings();

  final double fontSize;
  final double lineHeight;
  final ReaderTheme theme;

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    ReaderTheme? theme,
  }) {
    return ReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      theme: theme ?? this.theme,
    );
  }

  static double clampFontSize(double value) {
    return value.clamp(minFontSize, maxFontSize).toDouble();
  }

  static double clampLineHeight(double value) {
    return value.clamp(minLineHeight, maxLineHeight).toDouble();
  }
}
