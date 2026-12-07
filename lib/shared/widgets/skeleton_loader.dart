import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// 列表/详情加载占位，带 shimmer 扫光效果。
class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => Container(
        height: 88,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
      ).animate(onPlay: (controller) => controller.repeat()).shimmer(
            duration: 1200.ms,
            color: Colors.white.withValues(alpha: 0.35),
          ),
    );
  }
}
