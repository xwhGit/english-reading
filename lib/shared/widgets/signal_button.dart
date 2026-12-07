import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 纸白主按钮：点击后播放底色脉冲 + 底部 Signal 条展开，见 design.md 5.2。
/// 不使用几何变换，避免影响点击命中测试。
class SignalButton extends StatefulWidget {
  const SignalButton({
    super.key,
    required this.label,
    this.loading = false,
    this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  State<SignalButton> createState() => _SignalButtonState();
}

class _SignalButtonState extends State<SignalButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.micro + AppMotion.micro,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePressed() {
    if (widget.loading) return;
    _controller.forward(from: 0);
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final pulse = t < 0.5 ? t * 2 : (1 - t) * 2;
        final background = Color.lerp(
          AppPalette.paper,
          AppPalette.signal,
          pulse * 0.35,
        ) ?? AppPalette.paper;

        return SizedBox(
          width: double.infinity,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.loading
                      ? AppPalette.paper.withValues(alpha: 0.35)
                      : background,
                  foregroundColor: AppPalette.ink,
                  disabledForegroundColor: AppPalette.ink.withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: widget.loading ? null : _handlePressed,
                child: widget.loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppPalette.ink,
                        ),
                      )
                    : Text(widget.label),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: FractionallySizedBox(
                  alignment: Alignment.center,
                  widthFactor: pulse,
                  child: Container(color: AppPalette.signal),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
