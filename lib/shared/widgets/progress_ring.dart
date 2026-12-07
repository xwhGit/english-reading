import 'package:material_ui/material_ui.dart';

/// 阅读进度环，progress 取值 0.0 ~ 1.0。
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    this.size = 32,
    this.strokeWidth = 3,
  });

  final double progress;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        value: progress.clamp(0.0, 1.0),
        strokeWidth: strokeWidth,
        backgroundColor: color.withValues(alpha: 0.18),
        color: color,
      ),
    );
  }
}
