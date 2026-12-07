import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 全局侧边栏：墨色账户区 + 阅读数据 + 分组导航，Signal 仅用于选中态发丝条。
class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.username,
    required this.articleCount,
    required this.completedCount,
    required this.vocabularyCount,
    required this.selectedIndex,
    required this.onNavigate,
  });

  final String username;
  final int articleCount;
  final int completedCount;
  final int vocabularyCount;
  final int selectedIndex;
  final ValueChanged<int> onNavigate;

  static const List<String> labels = ['首页', '文章列表', '生词本', '设置'];
  static const List<IconData> icons = [
    Icons.auto_stories,
    Icons.article,
    Icons.bookmark,
    Icons.settings,
  ];
  static const List<String> sections = ['阅读', '偏好'];

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.84,
      backgroundColor: surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            _stats(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
                children: [
                  _sectionLabel(context, '阅读'),
                  for (var i = 0; i < 3; i++) _navTile(context, i),
                  const SizedBox(height: 12),
                  _sectionLabel(context, '偏好'),
                  _navTile(context, 3),
                  const SizedBox(height: 24),
                  _quoteCard(context),
                ],
              ),
            ),
            _footer(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      height: 184,
      color: AppPalette.ink,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            bottom: -48,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppPalette.signal.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppPalette.signal.withValues(alpha: 0.38),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 2,
                color: AppPalette.signal,
              ).animate().scaleX(
                    begin: 0,
                    duration: AppMotion.component,
                    curve: AppMotion.standard,
                  ),
              const SizedBox(height: 20),
              CircleAvatar(
                radius: 23,
                backgroundColor: AppPalette.paper.withValues(alpha: 0.1),
                foregroundColor: AppPalette.paper,
                child: Text(
                  username.isEmpty ? 'R' : username.substring(0, 1).toUpperCase(),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              Text(
                username.isEmpty ? '读者' : username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppPalette.paper,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'INK & PAPER · LOCAL READER',
                style: TextStyle(
                  color: AppPalette.paperDim,
                  fontSize: 10,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: AppMotion.entrance).slideX(
          begin: -0.04,
          duration: AppMotion.entrance,
          curve: AppMotion.standard,
        );
  }

  Widget _stats(BuildContext context) {
    final values = <String, String>{
      '文章': '$articleCount',
      '已读': '$completedCount',
      '生词': '$vocabularyCount',
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppPalette.hairline, width: 1)),
      ),
      child: Row(
        children: [
          for (final entry in values.entries) ...[
            Expanded(
              child: Column(
                children: [
                  Text(
                    entry.value,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppPalette.graphite,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            if (entry.key != '生词')
              Container(width: 1, height: 28, color: AppPalette.hairline),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 80.ms, duration: AppMotion.component);
  }

  Widget _sectionLabel(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppPalette.graphite,
          letterSpacing: 1.6,
        ),
      ),
    );
  }

  Widget _navTile(BuildContext context, int index) {
    final selected = selectedIndex == index;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: 'drawer-${labels[index]}',
      child: AnimatedContainer(
        duration: AppMotion.component,
        curve: AppMotion.standard,
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: selected
              ? AppPalette.hairline.withValues(alpha: 0.45)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            selected: selected,
            selectedColor: onSurface,
            textColor: onSurface,
            iconColor: selected ? onSurface : AppPalette.graphite,
            leading: Icon(icons[index], size: 20),
            title: Text(
              labels[index],
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            trailing: selected
                ? Container(width: 3, height: 22, color: AppPalette.signal)
                : null,
            onTap: () => onNavigate(index),
          ),
        ),
      ),
    ).animate().fadeIn(
          delay: (120 + index * 40).ms,
          duration: AppMotion.component,
        );
  }

  Widget _quoteCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: AppPalette.hairline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '“',
            style: TextStyle(
              color: AppPalette.signal,
              fontSize: 28,
              height: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Small steps, every day.\nRead a little, become a little.',
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 12),
          Container(width: 24, height: 1, color: AppPalette.signal),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms, duration: AppMotion.entrance);
  }

  Widget _footer(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
      child: Text(
        'v1.0 · 本地离线可用',
        style: TextStyle(
          fontSize: 10,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
