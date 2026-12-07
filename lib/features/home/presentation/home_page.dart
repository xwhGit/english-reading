import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/article.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/signal_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../article/presentation/article_list_controller.dart';
import '../../vocabulary/presentation/vocabulary_controller.dart';

/// 首页：账户概览 + 今日推荐 + 快速入口，动效均为一次性入场。
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const List<String> _routes = [
    '/home',
    '/articles',
    '/vocabulary',
    '/settings',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final articlesState = ref.watch(articleListProvider);
    final vocabularyState = ref.watch(vocabularyProvider);
    final username = user?.username ?? '';

    final articles = articlesState.articles;
    final unread = articles
        .where((article) => !articlesState.completedIds.contains(article.id))
        .toList(growable: false);
    final picks = (unread.isEmpty ? articles : unread).take(3).toList(growable: false);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            tooltip: '打开侧边栏',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '设置',
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      drawer: AppDrawer(
        username: username,
        articleCount: articles.length,
        completedCount: articlesState.completedIds.length,
        vocabularyCount: vocabularyState.items.length,
        selectedIndex: 0,
        onNavigate: (index) => context.go(_routes[index]),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _HeroCard(
                username: username,
                onStart: () => context.go('/articles'),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _StatsRow(
                total: articles.length,
                completed: articlesState.completedIds.length,
                vocabulary: vocabularyState.status == VocabularyStatus.loading
                    ? null
                    : vocabularyState.items.length,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _SectionHeader(
                eyebrow: 'CURATED FOR YOU',
                title: '今日推荐',
                action: '查看全部',
                onAction: () => context.go('/articles'),
              ),
            ),
          ),
          if (articlesState.status == ArticleListStatus.loading)
            const SliverToBoxAdapter(child: _PicksSkeleton())
          else if (picks.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _EmptyPicks(onAction: () => context.go('/articles')),
              ),
            )
          else
            SliverToBoxAdapter(
              child: SizedBox(
                height: 168,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  itemCount: picks.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => _RecommendationCard(
                    article: picks[index],
                    index: index,
                    onTap: () {
                      unawaited(
                        ref.read(analyticsTrackerProvider).track(
                              AnalyticsEvents.articleOpen,
                              params: {
                                AnalyticsParams.articleId: picks[index].id,
                                AnalyticsParams.source: 'home',
                              },
                            ),
                      );
                      context.go('/articles/${picks[index].id}');
                    },
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
            sliver: SliverToBoxAdapter(
              child: const _SectionHeader(
                eyebrow: 'SHORTCUTS',
                title: '快速入口',
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.article,
                      label: '文章',
                      hint: '分类筛选',
                      onTap: () => context.go('/articles'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.bookmark,
                      label: '生词',
                      hint: '随时复习',
                      onTap: () => context.go('/vocabulary'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.tune,
                      label: '偏好',
                      hint: '主题排版',
                      onTap: () => context.go('/settings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 36),
            sliver: SliverToBoxAdapter(child: _ClosingNote()),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.username, required this.onStart});

  final String username;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 232,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppPalette.ink,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -52,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppPalette.signal.withValues(alpha: 0.16),
                ),
              ),
            ).animate().scale(
                  begin: const Offset(0.8, 0.8),
                  duration: AppMotion.entrance,
                  curve: AppMotion.standard,
                ),
          ),
          Positioned(
            right: 36,
            top: 26,
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppPalette.signal.withValues(alpha: 0.3),
                ),
              ),
            ).animate().fadeIn(
                  delay: 120.ms,
                  duration: AppMotion.entrance,
                ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 22, height: 2, color: AppPalette.signal),
                  const SizedBox(width: 10),
                  const Text(
                    'INK & PAPER / DAILY BRIEF',
                    style: TextStyle(
                      color: AppPalette.paperDim,
                      fontSize: 10,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                '欢迎，${username.isEmpty ? '读者' : username}',
                style: const TextStyle(
                  color: AppPalette.paper,
                  fontSize: 13,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '今天，从一篇短文开始。',
                style: TextStyle(
                  color: AppPalette.paper,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 176,
                child: SignalButton(label: '开始阅读', onPressed: onStart),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: AppMotion.entrance).slideY(
          begin: 0.06,
          duration: AppMotion.entrance,
          curve: AppMotion.standard,
        );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.total, required this.completed, required this.vocabulary});

  final int total;
  final int completed;
  final int? vocabulary;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final items = <String, String>{
      '文章': '$total',
      '已读': '$completed',
      '生词': vocabulary == null ? '—' : '$vocabulary',
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border.all(color: AppPalette.hairline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          for (final entry in items.entries) ...[
            Expanded(
              child: Column(
                children: [
                  Text(
                    entry.value,
                    style: TextStyle(
                      color: onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    entry.key,
                    style: const TextStyle(
                      color: AppPalette.graphite,
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            if (entry.key != '生词')
              Container(width: 1, height: 30, color: AppPalette.hairline),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 100.ms, duration: AppMotion.component);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.eyebrow, required this.title, this.action, this.onAction});

  final String eyebrow;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 32),
            ),
            child: Text('$action  →'),
          ),
      ],
    ).animate().fadeIn(delay: 160.ms, duration: AppMotion.component);
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.article,
    required this.index,
    required this.onTap,
  });

  final Article article;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final minutes = (article.wordCount / 180).ceil().clamp(1, 99);
    return SizedBox(
      width: 218,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 152,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: AppPalette.hairline),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _categoryLabel(article.category),
                      style: const TextStyle(
                        color: AppPalette.graphite,
                        fontSize: 10,
                        letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$minutes MIN',
                      style: const TextStyle(
                        color: AppPalette.graphite,
                        fontSize: 10,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  article.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_difficultyLabel(article.difficulty)} · ${article.wordCount} words',
                  style: const TextStyle(
                    color: AppPalette.graphite,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 12),
                Container(width: 28, height: 2, color: AppPalette.signal),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(
          delay: (220 + index * 70).ms,
          duration: AppMotion.entrance,
        ).slideY(
          begin: 0.06,
          delay: (220 + index * 70).ms,
          duration: AppMotion.entrance,
          curve: AppMotion.standard,
        );
  }
}

class _PicksSkeleton extends StatelessWidget {
  const _PicksSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) => Container(
          width: 218,
          height: 152,
          decoration: BoxDecoration(
            color: AppPalette.hairline.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}

class _EmptyPicks extends StatelessWidget {
  const _EmptyPicks({required this.onAction});

  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: AppPalette.hairline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('推荐列表还没准备好', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          TextButton(onPressed: onAction, child: const Text('去文章列表看看  →')),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 92,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: AppPalette.hairline),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface),
              const Spacer(),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(hint, style: const TextStyle(color: AppPalette.graphite, fontSize: 10)),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(delay: 380.ms, duration: AppMotion.component);
  }
}

class _ClosingNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppPalette.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 3, height: 40, color: AppPalette.signal),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '阅读不是速度，是留白。',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  '本地数据随取随读，飞行模式下也能继续。',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.6,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 480.ms, duration: AppMotion.entrance);
  }
}

String _categoryLabel(ArticleCategory category) => switch (category) {
      ArticleCategory.tech => '科技',
      ArticleCategory.business => '商业',
      ArticleCategory.culture => '文化',
      ArticleCategory.daily => '日常',
    };

String _difficultyLabel(ArticleDifficulty difficulty) => switch (difficulty) {
      ArticleDifficulty.beginner => '入门',
      ArticleDifficulty.elementary => '初级',
      ArticleDifficulty.intermediate => '中级',
      ArticleDifficulty.advanced => '高级',
    };
