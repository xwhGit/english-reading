import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 阅读完成后的自绘庆祝反馈：600ms 一次性播放，无图片、无循环动画。
///
/// [trigger] 递增时播放一次；播放结束后组件收缩为 0 尺寸，不参与命中测试，
/// 因此不会阻塞滚动、进度写入或长按取词。
class CompletionCelebration extends StatefulWidget {
  const CompletionCelebration({super.key, required this.trigger});

  final int trigger;

  @override
  State<CompletionCelebration> createState() => _CompletionCelebrationState();
}

class _CompletionCelebrationState extends State<CompletionCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.celebrate,
    );
    _scale = Tween<double>(begin: 0.55, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: AppMotion.emphasis),
    );
    _fade = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 65),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1, end: 0),
        weight: 35,
      ),
    ]).animate(_controller);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant CompletionCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger > oldWidget.trigger && widget.trigger > 0) {
      setState(() => _visible = true);
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Semantics(
      label: 'completion-celebration',
      container: true,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(72),
                painter: _CelebrationPainter(progress: _controller.value),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CelebrationPainter extends CustomPainter {
  const _CelebrationPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = AppPalette.signal
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    final radius = 18.0 + 6.0 * progress;
    canvas.drawCircle(center, radius, paint);
    canvas.drawLine(
      center + const Offset(-8, 0),
      center + const Offset(-1, 7),
      paint,
    );
    canvas.drawLine(
      center + const Offset(-1, 7),
      center + const Offset(10, -8),
      paint,
    );

    for (var i = 0; i < 4; i++) {
      final angle = -0.75 + i * 0.5;
      final dx = radius + 8 + 8 * progress;
      canvas.drawLine(
        center + Offset(dx * 0.9, -dx * 0.42 + angle * 2),
        center + Offset(dx * 1.05, -dx * 0.52 + angle * 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
