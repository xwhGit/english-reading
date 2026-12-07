import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/vocabulary_item.dart';
import '../../../shared/widgets/signal_button.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import 'vocabulary_controller.dart';

/// 生词本：查看、删除词条目，并跳回原文出处。
class VocabularyPage extends ConsumerWidget {
  const VocabularyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vocabularyProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: AppPalette.paper,
      appBar: AppBar(
        backgroundColor: AppPalette.paper,
        surfaceTintColor: Colors.transparent,
        title: const Text('生词本'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: switch (state.status) {
        VocabularyStatus.loading => const SkeletonLoader(itemCount: 4),
        VocabularyStatus.error => _StatusPanel(
            key: const ValueKey('vocabulary-error'),
            message: state.errorMessage ?? '生词本加载失败',
            onRetry: () => ref.read(vocabularyProvider.notifier).load(),
          ),
        VocabularyStatus.ready => state.items.isEmpty
            ? Semantics(
                key: const ValueKey('vocabulary-empty'),
                label: 'vocabulary-empty',
                container: true,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      '还没有收藏的生词\n阅读中长按单词即可收藏',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: AppPalette.graphite),
                    ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const Divider(
                  height: 1,
                  color: AppPalette.hairline,
                ),
                itemBuilder: (context, index) {
                  final item = state.items[index];
                  return _VocabularyTile(
                    key: ValueKey('vocabulary-item-${item.word}'),
                    item: item,
                    articleTitle:
                        state.articleTitles[item.articleId] ?? item.articleId,
                    colorScheme: colorScheme,
                    onTap: () {
                      unawaited(
                        ref.read(analyticsTrackerProvider).track(
                              AnalyticsEvents.wordJumpSource,
                              params: {
                                AnalyticsParams.word: item.word,
                                AnalyticsParams.articleId: item.articleId,
                                AnalyticsParams.sourceOffset: item.sourceOffset,
                              },
                            ),
                      );
                      unawaited(
                        ref.read(analyticsTrackerProvider).track(
                              AnalyticsEvents.articleOpen,
                              params: {
                                AnalyticsParams.articleId: item.articleId,
                                AnalyticsParams.source: 'vocabulary',
                              },
                            ),
                      );
                      context.go(
                        '/articles/${item.articleId}?sourceOffset=${item.sourceOffset}',
                      );
                    },
                    onDelete: () => ref
                        .read(vocabularyProvider.notifier)
                        .remove(item.id),
                  ).animate().fadeIn(
                        duration: AppMotion.entrance,
                        delay: (index * 60).ms,
                      ).slideY(
                        begin: 0.02,
                        end: 0,
                        duration: AppMotion.entrance,
                        delay: (index * 60).ms,
                        curve: AppMotion.standard,
                      );
                },
              ),
      },
    );
  }
}

class _VocabularyTile extends StatefulWidget {
  const _VocabularyTile({
    super.key,
    required this.item,
    required this.articleTitle,
    required this.colorScheme,
    required this.onTap,
    required this.onDelete,
  });

  final VocabularyItem item;
  final String articleTitle;
  final ColorScheme colorScheme;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  State<_VocabularyTile> createState() => _VocabularyTileState();
}

class _VocabularyTileState extends State<_VocabularyTile> {
  bool _removing = false;

  Future<void> _handleDelete() async {
    if (_removing) return;
    setState(() => _removing = true);
    await Future<void>.delayed(AppMotion.component);
    if (!mounted) return;
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final articleTitle = widget.articleTitle;
    final colorScheme = widget.colorScheme;
    final savedAt = DateFormat('yyyy-MM-dd HH:mm').format(item.createdAt.toLocal());
    return AnimatedSlide(
      offset: _removing ? const Offset(1, 0) : Offset.zero,
      duration: AppMotion.component,
      curve: Curves.easeInCubic,
      child: AnimatedOpacity(
        opacity: _removing ? 0 : 1,
        duration: AppMotion.component,
        child: Semantics(
      label: 'vocabulary-item-${item.word}',
      container: true,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppPalette.hairline, width: 1),
                ),
                child: Center(
                  child: Text(
                    item.word.isEmpty ? '?' : item.word[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.word,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.definition,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '来源：$articleTitle · $savedAt',
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.4,
                        color: AppPalette.graphite,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                label: 'delete-word-${item.word}',
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    key: ValueKey('delete-word-${item.word}'),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: colorScheme.onSurface.withValues(alpha: 0.62),
                    tooltip: '删除生词',
                    onPressed: _handleDelete,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'vocabulary-error',
      container: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppPalette.graphite),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AppPalette.ink),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 200,
                child: SignalButton(label: '重试', onPressed: onRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
