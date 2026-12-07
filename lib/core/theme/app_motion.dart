import 'package:material_ui/material_ui.dart';

/// 动效时长与曲线基线，见 design.md 第 3 节。
class AppMotion {
  const AppMotion._();

  static const Duration micro = Duration(milliseconds: 120);
  static const Duration component = Duration(milliseconds: 220);
  static const Duration entrance = Duration(milliseconds: 360);
  static const Duration exit = Duration(milliseconds: 280);
  static const Duration celebrate = Duration(milliseconds: 600);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasis = Curves.easeOutBack;
}
