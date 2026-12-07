import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 阅读进度环，progress 取值 0.0 ~ 1.0。
/// 使用有限时长从当前显示值插值到新值，pumpAndSettle 可收敛。
class ProgressRing extends StatefulWidget {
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
  State<ProgressRing> createState() => _ProgressRingState();
}

class _ProgressRingState extends State<ProgressRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  late final CurvedAnimation _curve;
  double _displayed = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.component,
    );
    _curve = CurvedAnimation(parent: _controller, curve: AppMotion.standard);
    _animation = Tween<double>(begin: 0, end: _target).animate(_curve);
    _controller.addListener(_updateDisplayed);
    _controller.forward();
  }

  double get _target => widget.progress.clamp(0.0, 1.0).toDouble();

  void _updateDisplayed() {
    if (!mounted) return;
    setState(() => _displayed = _animation.value);
  }

  @override
  void didUpdateWidget(covariant ProgressRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress == widget.progress) return;
    _animation = Tween<double>(begin: _displayed, end: _target).animate(_curve);
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.removeListener(_updateDisplayed);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.14);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: CircularProgressIndicator(
        value: _displayed.clamp(0.0, 1.0),
        strokeWidth: widget.strokeWidth,
        backgroundColor: muted,
        color: AppPalette.signal,
      ),
    );
  }
}
