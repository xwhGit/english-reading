import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_palette.dart';

/// 列表/详情加载占位，带一次性 shimmer 扫光，保证测试可收敛。
class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? AppPalette.inkSoft : AppPalette.hairline;
    return Semantics(
      label: '文章加载中',
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => Container(
          height: 88,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppPalette.hairline, width: 1),
          ),
        ).animate().shimmer(
              duration: 1200.ms,
              color: isDark
                  ? AppPalette.paper.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.55),
            ),
      ),
    );
  }
}
