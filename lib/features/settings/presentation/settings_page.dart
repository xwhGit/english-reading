import 'package:flutter/foundation.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/reader_settings.dart';
import '../../auth/presentation/auth_controller.dart';
import 'reader_settings_controller.dart';

/// 设置页：账户概览 + 可即时生效的阅读偏好 + 账户操作。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('设置'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
        children: [
          _ProfileCard(username: user?.username ?? '')
              .animate()
              .fadeIn(duration: AppMotion.entrance)
              .slideY(
                begin: 0.02,
                end: 0,
                duration: AppMotion.entrance,
                curve: AppMotion.standard,
              ),
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 30, 0, 0),
            child: _SectionTitle(eyebrow: 'READING', title: '阅读偏好'),
          )
              .animate()
              .fadeIn(duration: AppMotion.entrance, delay: 60.ms)
              .slideY(
                begin: 0.02,
                end: 0,
                duration: AppMotion.entrance,
                delay: 60.ms,
                curve: AppMotion.standard,
              ),
          const SizedBox(height: 14),
          _PreferenceCard(
            settings: settings,
            onThemeChanged: (theme) => notifier.setTheme(theme),
            onFontSizeChanged: (value) => notifier.setFontSize(value),
            onLineHeightChanged: (value) => notifier.setLineHeight(value),
          )
              .animate()
              .fadeIn(duration: AppMotion.entrance, delay: 120.ms)
              .slideY(
                begin: 0.02,
                end: 0,
                duration: AppMotion.entrance,
                delay: 120.ms,
                curve: AppMotion.standard,
              ),
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 30, 0, 0),
            child: _SectionTitle(eyebrow: 'ACCOUNT', title: '账户与数据'),
          )
              .animate()
              .fadeIn(duration: AppMotion.entrance, delay: 180.ms)
              .slideY(
                begin: 0.02,
                end: 0,
                duration: AppMotion.entrance,
                delay: 180.ms,
                curve: AppMotion.standard,
              ),
          const SizedBox(height: 14),
          _AccountCard(
            onHome: () => context.go('/home'),
            onLogout: () => ref.read(authProvider.notifier).logout(),
            onAnalyticsDebug: kDebugMode
                ? () => context.go('/analytics-debug')
                : null,
          )
              .animate()
              .fadeIn(duration: AppMotion.entrance, delay: 240.ms)
              .slideY(
                begin: 0.02,
                end: 0,
                duration: AppMotion.entrance,
                delay: 240.ms,
                curve: AppMotion.standard,
              ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 168,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppPalette.ink,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            bottom: -42,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppPalette.signal.withValues(alpha: 0.16),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 26, height: 2, color: AppPalette.signal),
              const Spacer(),
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppPalette.paper.withValues(alpha: 0.1),
                    foregroundColor: AppPalette.paper,
                    child: Text(
                      username.isEmpty ? 'R' : username.substring(0, 1).toUpperCase(),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          username.isEmpty ? '读者' : username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppPalette.paper,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'LOCAL ACCOUNT · 已登录',
                          style: TextStyle(
                            color: AppPalette.paperDim,
                            fontSize: 10,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.eyebrow, required this.title});

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: AppPalette.graphite,
            fontSize: 9,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({
    required this.settings,
    required this.onThemeChanged,
    required this.onFontSizeChanged,
    required this.onLineHeightChanged,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderTheme> onThemeChanged;
  final ValueChanged<double> onFontSizeChanged;
  final ValueChanged<double> onLineHeightChanged;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardLabel(icon: Icons.palette, label: '主题模式'),
          const SizedBox(height: 12),
          SegmentedButton<ReaderTheme>(
            segments: const [
              ButtonSegment(
                value: ReaderTheme.light,
                label: Text('浅色'),
                icon: Icon(Icons.light_mode_outlined, size: 16),
              ),
              ButtonSegment(
                value: ReaderTheme.dark,
                label: Text('深色'),
                icon: Icon(Icons.dark_mode_outlined, size: 16),
              ),
              ButtonSegment(
                value: ReaderTheme.eyeCare,
                label: Text('护眼'),
                icon: Icon(Icons.visibility_outlined, size: 16),
              ),
            ],
            selected: {settings.theme},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) onThemeChanged(selection.first);
            },
          ),
          const SizedBox(height: 24),
          const _CardLabel(icon: Icons.text_fields, label: '正文字号'),
          const SizedBox(height: 6),
          Slider(
            value: settings.fontSize,
            min: ReaderSettings.minFontSize,
            max: ReaderSettings.maxFontSize,
            divisions: 10,
            label: '${settings.fontSize.round()}',
            onChanged: onFontSizeChanged,
          ),
          _PreviewLine(
            fontSize: settings.fontSize,
            lineHeight: settings.lineHeight,
          ),
          const SizedBox(height: 18),
          const _CardLabel(icon: Icons.format_line_spacing, label: '正文行距'),
          const SizedBox(height: 6),
          Slider(
            value: settings.lineHeight,
            min: ReaderSettings.minLineHeight,
            max: ReaderSettings.maxLineHeight,
            divisions: 8,
            label: settings.lineHeight.toStringAsFixed(1),
            onChanged: onLineHeightChanged,
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.onHome,
    required this.onLogout,
    this.onAnalyticsDebug,
  });

  final VoidCallback onHome;
  final VoidCallback onLogout;
  final VoidCallback? onAnalyticsDebug;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        children: [
          const _InfoRow(
            icon: Icons.storage_outlined,
            label: '数据存储',
            value: '本地 SQLite',
          ),
          const _InfoRow(
            icon: Icons.cloud_off_outlined,
            label: '同步状态',
            value: '离线可用',
          ),
          const _InfoRow(
            icon: Icons.info_outline,
            label: '版本',
            value: '1.0.0',
          ),
          const Divider(height: 1, color: AppPalette.hairline),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.arrow_back, size: 20),
            title: const Text('返回首页', style: TextStyle(fontSize: 14)),
            onTap: onHome,
          ),
          if (onAnalyticsDebug != null)
            ListTile(
              key: const ValueKey('analytics-debug-entry'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.analytics_outlined, size: 20),
              title: const Text('埋点调试', style: TextStyle(fontSize: 14)),
              onTap: onAnalyticsDebug,
            ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.logout, size: 20, color: AppPalette.error),
            title: const Text(
              '退出登录',
              style: TextStyle(fontSize: 14, color: AppPalette.error),
            ),
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppPalette.hairline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    );
  }
}

class _CardLabel extends StatelessWidget {
  const _CardLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: AppPalette.graphite),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.fontSize, required this.lineHeight});

  final double fontSize;
  final double lineHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppPalette.hairline.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'Aa 阅读预览 · 文字在空气中保持呼吸',
        style: TextStyle(
          fontSize: fontSize,
          height: lineHeight,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppPalette.graphite),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontSize: 13)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontSize: 12, color: AppPalette.graphite),
          ),
        ],
      ),
    );
  }
}
