import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_palette.dart';
import 'ink_background.dart';

/// 鉴权页面统一外壳：墨迹背景 + 品牌区 + 内容区。
class AuthShell extends StatelessWidget {
  const AuthShell({super.key, required this.child, this.onBack});

  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppPalette.ink,
      ),
      child: Scaffold(
        backgroundColor: AppPalette.ink,
        resizeToAvoidBottomInset: true,
        body: Stack(
        children: [
          const Positioned.fill(child: InkBackground()),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onBack != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: BackButton(color: AppPalette.paper, onPressed: onBack),
                      ),
                    const _BrandMark(),
                    const SizedBox(height: 24),
                    child,
                    const SizedBox(height: 20),
                    const Text(
                      'INK & PAPER · 2026',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppPalette.graphite,
                        fontSize: 11,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            border: Border.all(
              color: AppPalette.paper.withValues(alpha: 0.55),
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(Icons.menu_book, size: 30, color: AppPalette.paper),
        )
            .animate()
            .fadeIn(duration: 420.ms)
            .scale(duration: 420.ms, curve: Curves.easeOutBack),
        const SizedBox(height: 18),
        Text(
          '英语阅读学习',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppPalette.paper,
              ),
        )
            .animate()
            .fadeIn(delay: 80.ms, duration: 360.ms)
            .slideY(begin: 0.12, duration: 360.ms),
        const SizedBox(height: 8),
        const Text(
          'INK & PAPER · 沉浸式英语阅读',
          style: TextStyle(
            color: AppPalette.graphite,
            fontSize: 11,
            letterSpacing: 1.5,
          ),
        ).animate().fadeIn(delay: 160.ms, duration: 360.ms),
      ],
    );
  }
}
