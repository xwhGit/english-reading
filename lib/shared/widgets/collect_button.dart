import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 收藏按钮：一次有限时长的弹跳反馈，pumpAndSettle 可收敛。
/// Signal 仅作为小面积描边与 3px 底部色块使用。
class CollectButton extends StatefulWidget {
  const CollectButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    this.collected = false,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback onPressed;
  final bool collected;

  @override
  State<CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<CollectButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.component,
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.12), weight: 45),
    TweenSequenceItem(tween: Tween(begin: 1.12, end: 1), weight: 55),
  ]).animate(CurvedAnimation(parent: _controller, curve: AppMotion.standard));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final active = widget.collected;

    return Semantics(
      label: widget.semanticLabel,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) => Transform.scale(
          scale: _scale.value,
          alignment: Alignment.centerLeft,
          child: child,
        ),
        child: SizedBox(
          width: 120,
          height: 48,
          child: OutlinedButton(
            onPressed: () {
              _controller.forward(from: 0);
              widget.onPressed();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.onSurface,
              side: BorderSide(
                color: active ? AppPalette.signal : colorScheme.onSurface,
                width: active ? 2 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                if (active)
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: ColoredBox(color: AppPalette.signal),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
