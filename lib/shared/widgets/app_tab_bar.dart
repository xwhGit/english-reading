import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 主导航：与 go_router 的 StatefulShellRoute 分支一一对应。
///
/// 指示器用 AnimatedPositioned 跟随选中项，220ms / easeOutCubic，
/// Signal 仅出现在 24×2 的发丝条上。
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;

  static const List<String> labels = ['首页', '文章', '生词', '设置'];
  static const List<IconData> icons = [
    Icons.auto_stories,
    Icons.article,
    Icons.bookmark,
    Icons.settings,
  ];
  static const List<String> semantics = ['tab-home', 'tab-articles', 'tab-vocabulary', 'tab-settings'];
  static const double indicatorWidth = 24;
  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'app-main-tabs',
      container: true,
      child: ColoredBox(
        color: colorScheme.surface,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tabWidth = constraints.maxWidth / labels.length;
            final left = selectedIndex * tabWidth +
                (tabWidth - indicatorWidth) / 2;
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < labels.length; i++)
                        Expanded(
                          child: Semantics(
                            key: ValueKey<String>(semantics[i]),
                            label: semantics[i],
                            button: true,
                            selected: i == selectedIndex,
                            child: InkResponse(
                              onTap: () => onTap(i),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icons[i],
                                    size: 20,
                                    color: i == selectedIndex
                                        ? colorScheme.onSurface
                                        : AppPalette.graphite,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    labels[i],
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 0.6,
                                      fontWeight: i == selectedIndex
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: i == selectedIndex
                                          ? colorScheme.onSurface
                                          : AppPalette.graphite,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  AnimatedPositioned(
                    key: const Key('app-tab-indicator'),
                    duration: AppMotion.component,
                    curve: AppMotion.standard,
                    bottom: 0,
                    left: left,
                    child: const SizedBox(
                      width: indicatorWidth,
                      height: 2,
                      child: ColoredBox(color: AppPalette.signal),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
