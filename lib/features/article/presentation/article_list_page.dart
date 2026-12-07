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
import '../../../data/repositories/repository_providers.dart';
import '../../../shared/widgets/signal_button.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import 'article_list_controller.dart';

/// 文章列表：分类/难度叠加筛选、下拉刷新、分批加载与骨架屏。
class ArticleListPage extends ConsumerStatefulWidget {
  const ArticleListPage({super.key});

  @override
  ConsumerState<ArticleListPage> createState() => _ArticleListPageState();
}

class _ArticleListPageState extends ConsumerState<ArticleListPage> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 0 || position.extentAfter > 160) return;
    ref.read(articleListProvider.notifier).loadMore();
  }

  Future<void> _refresh() => ref.read(articleListProvider.notifier).refresh();

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(articleListProvider);
    final notifier = ref.read(articleListProvider.notifier);

    return Scaffold(
      backgroundColor: AppPalette.paper,
      appBar: AppBar(
        backgroundColor: AppPalette.paper,
        foregroundColor: AppPalette.ink,
        surfaceTintColor: Colors.transparent,
        title: const Text('文章列表'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilterRow(
            label: '分类',
            options: const ['全部', ...AppConstants.categories],
            selected: state.category ?? '全部',
            onSelected: (value) =>
                notifier.setCategory(value == '全部' ? null : value),
          ),
          _FilterRow(
            label: '难度',
            options: const ['全部难度', ...AppConstants.difficulties],
            selected: state.difficulty ?? '全部难度',
            onSelected: (value) =>
                notifier.setDifficulty(value == '全部难度' ? null : value),
          ),
          const Divider(height: 1, color: AppPalette.hairline),
          Expanded(
            child: RefreshIndicator(
              color: AppPalette.signal,
              backgroundColor: AppPalette.paper,
              onRefresh: _refresh,
              child: _ArticleListBody(state: state, controller: _scrollController),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: AppPalette.graphite,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: options.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final option = options[index];
                final isSelected = option == selected;
                return ChoiceChip(
                  key: ValueKey('$label-chip-$option'),
                  showCheckmark: false,
                  label: Text(option),
                  selected: isSelected,
                  onSelected: (_) => onSelected(option),
                  backgroundColor: AppPalette.paper,
                  selectedColor: AppPalette.paper,
                  side: BorderSide(
                    color: isSelected ? AppPalette.signal : AppPalette.hairline,
                    width: isSelected ? 2 : 1,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? AppPalette.ink : AppPalette.graphite,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                    side: BorderSide(
                      color: isSelected ? AppPalette.signal : AppPalette.hairline,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleListBody extends ConsumerWidget {
  const _ArticleListBody({required this.state, required this.controller});

  final ArticleListState state;
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedIds =
        ref.watch(completedArticleIdsProvider).value ?? state.completedIds;
    if (state.showSkeleton) {
      return const SkeletonLoader(itemCount: 6);
    }
    if (state.showError) {
      return _StatusPanel(
        icon: Icons.error_outline,
        title: state.errorMessage ?? '加载文章失败',
        actionLabel: '重试',
        onAction: () => ref.read(articleListProvider.notifier).retry(),
      );
    }
    if (state.showEmpty) {
      return _StatusPanel(
        icon: Icons.filter_alt_off_outlined,
        title: '没有符合条件的文章',
        actionLabel: '重置筛选',
        onAction: () => ref.read(articleListProvider.notifier).clearFilters(),
      );
    }

    final notifier = ref.read(articleListProvider.notifier);
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      itemCount: state.visibleArticles.length + 1,
      itemBuilder: (context, index) {
        if (index == state.visibleArticles.length) {
          return _ListFooter(
            state: state,
            onLoadMore: notifier.loadMore,
          );
        }
        final article = state.visibleArticles[index];
        return _ArticleCard(
          article: article,
          index: index,
          isCompleted: completedIds.contains(article.id),
          onTap: () {
            unawaited(
              ref.read(analyticsTrackerProvider).track(
                    AnalyticsEvents.articleOpen,
                    params: {
                      AnalyticsParams.articleId: article.id,
                      AnalyticsParams.source: 'list',
                    },
                  ),
            );
            context.go('/articles/${article.id}');
          },
        );
      },
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.index,
    required this.isCompleted,
    required this.onTap,
  });

  final Article article;
  final int index;
  final bool isCompleted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final category = AppConstants.categories[article.category.index];
    final difficulty = AppConstants.difficulties[article.difficulty.index];

    return Semantics(
      label: 'article-card-${article.id}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppPalette.paper,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppPalette.hairline, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'article-cover-${article.id}',
                child: Container(
                  width: 56,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppPalette.ink,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}'.padLeft(2, '0'),
                      style: const TextStyle(
                        color: AppPalette.paper,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'article-title-${article.id}',
                      child: Text(
                        article.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$category · $difficulty · ${article.wordCount} words',
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.2,
                        color: AppPalette.graphite,
                      ),
                    ),
                    if (isCompleted) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: AppPalette.hairline,
                            width: 1,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 6,
                              height: 6,
                              child: ColoredBox(color: AppPalette.signal),
                            ),
                            SizedBox(width: 6),
                            Text(
                              '已读',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppPalette.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ).animate().fadeIn(
            duration: AppMotion.entrance,
            curve: AppMotion.standard,
            delay: (index % ArticleListController.pageSize * 60).ms,
          ).slideY(
            begin: 0.04,
            end: 0,
            duration: AppMotion.entrance,
            curve: AppMotion.standard,
          ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.state, required this.onLoadMore});

  final ArticleListState state;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (!state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            '已全部加载 · 共 ${state.articles.length} 篇',
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: AppPalette.graphite,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: TextButton(
          onPressed: onLoadMore,
          child: Text(
            '上滑或点击加载更多 · 已显示 ${state.visibleCount}/${state.articles.length}',
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 0.5,
              color: AppPalette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppPalette.graphite),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 200,
            child: SignalButton(label: actionLabel, onPressed: onAction),
          ),
        ],
      ),
    );
  }
}
