import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_palette.dart';

/// 登录/注册背景：发丝斜线 + 径向墨迹光晕，一次性入场后静止。
class InkBackground extends StatefulWidget {
  const InkBackground({super.key});

  @override
  State<InkBackground> createState() => _InkBackgroundState();
}

class _InkBackgroundState extends State<InkBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _InkPainter(_controller.value),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = AppPalette.ink);

    final eased = Curves.easeOutCubic.transform(value);
    final gradient = RadialGradient(
      center: const Alignment(-0.15, -0.7),
      radius: 0.85 + 0.25 * eased,
      colors: [
        AppPalette.paper.withValues(alpha: 0.11 * eased),
        AppPalette.paper.withValues(alpha: 0.02 * eased),
        Colors.transparent,
      ],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));

    final linePaint = Paint()
      ..color = AppPalette.paper.withValues(alpha: 0.045 * eased)
      ..strokeWidth = 1;
    const step = 30.0;
    final shift = 26 * (1 - eased);
    for (double x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x + shift, 0),
        Offset(x + shift + size.height, size.height),
        linePaint,
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(18, 18, size.width - 36, size.height - 36),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = AppPalette.paper.withValues(alpha: 0.07 * eased),
    );
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) =>
      oldDelegate.value != value;
}
