import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../analytics/analytics_events.dart';
import '../../../analytics/analytics_providers.dart';
import '../../../analytics/analytics_tracker.dart';
import '../../../core/constants.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/dictionary/mock_dictionary.dart';
import '../../../data/models/article.dart';
import '../../../data/models/reader_settings.dart';
import '../../../data/models/reading_progress.dart';
import '../../../data/models/vocabulary_item.dart';
import '../../../data/repositories/repository_providers.dart';
import '../../../shared/widgets/completion_celebration.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/signal_button.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../settings/presentation/reader_settings_controller.dart';
import '../../vocabulary/presentation/vocabulary_controller.dart';
import 'article_detail_controller.dart';
import 'article_paragraphs.dart';
import 'article_rich_text.dart';
import 'word_pick_overlay.dart';

/// 文章详情：真实正文、排版/主题设置、相邻文章切换与有限入场动效。
class ArticleDetailPage extends ConsumerStatefulWidget {
  const ArticleDetailPage({
    super.key,
    required this.articleId,
    this.sourceOffset,
  });

  final String articleId;

  /// 生词本跳回原文时传入的正文字符偏移；优先于 reading_progress 的恢复位置。
  final int? sourceOffset;

  @override
  ConsumerState<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends ConsumerState<ArticleDetailPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _positionThrottle = Duration(milliseconds: 250);
  static const double _completionSlack = 24;

  final _scrollController = ScrollController();
  late final AnimationController _entryController;
  late final CurvedAnimation _entryAnimation;
  double _progress = 0;
  int _lastKnownOffset = 0;
  String? _animatedArticleId;
  String? _restoredArticleId;
  String? _layoutSignature;
  double? _pendingLayoutPercent;
  Timer? _positionTimer;
  Timer? _readingTimer;
  String? _timedArticleId;
  ArticleDetailController? _progressNotifier;
  _PendingPosition? _pendingPosition;
  bool _programmaticScroll = false;
  int? _pendingSourceOffset;
  bool _suppressProgressSave = false;
  WordPickOverlay? _wordOverlay;
  final List<GlobalKey> _paragraphKeys = [];
  late final AnimationController _wordHighlightController;
  int? _activeOffset;
  int _celebrationTrigger = 0;
  String? _completionArticleId;
  bool? _lastCompletion;
  bool _celebrationScheduled = false;
  bool _finishTracked = false;
  int _pendingReadSeconds = 0;
  int _articleReadSeconds = 0;
  double _reportedDepth = 0;
  late final AnalyticsTracker _analyticsTracker;

  @override
  void initState() {
    super.initState();
    _analyticsTracker = ref.read(analyticsTrackerProvider);
    WidgetsBinding.instance.addObserver(this);
    _entryController = AnimationController(
      vsync: this,
      duration: AppMotion.entrance,
    );
    _entryAnimation = CurvedAnimation(
      parent: _entryController,
      curve: AppMotion.standard,
    );
    _wordHighlightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _scrollController.addListener(_onScroll);
    _pendingSourceOffset = widget.sourceOffset;
    _progressNotifier =
        ref.read(articleDetailProvider(widget.articleId).notifier);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _startReadingTimer(widget.articleId);
    }
  }

  @override
  void didUpdateWidget(covariant ArticleDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.articleId == widget.articleId) {
      if (widget.sourceOffset != oldWidget.sourceOffset) {
        _pendingSourceOffset = widget.sourceOffset;
        _restoredArticleId = null;
        _activeOffset = null;
        _wordHighlightController.reset();
        _wordOverlay?.hide();
        _wordOverlay = null;
      }
      return;
    }

    final oldNotifier = _progressNotifier;
    _flushPosition(notifier: oldNotifier, force: true);
    _flushPendingReadEvent();
    _stopReadingTimer();
    _wordOverlay?.hide();
    _wordOverlay = null;

    _progressNotifier =
        ref.read(articleDetailProvider(widget.articleId).notifier);
    _positionTimer?.cancel();
    _positionTimer = null;
    _pendingPosition = null;
    _progress = 0;
    _lastKnownOffset = 0;
    _animatedArticleId = null;
    _restoredArticleId = null;
    _pendingLayoutPercent = null;
    _pendingSourceOffset = widget.sourceOffset;
    _suppressProgressSave = false;
    _celebrationTrigger = 0;
    _completionArticleId = null;
    _lastCompletion = null;
    _celebrationScheduled = false;
    _finishTracked = false;
    _articleReadSeconds = 0;
    _reportedDepth = 0;
    _activeOffset = null;
    _wordHighlightController.reset();
    _entryController.reset();
    _jumpTo(0);
    _startReadingTimer(widget.articleId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _startReadingTimer(widget.articleId);
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _stopReadingTimer();
        _flushPosition(force: true);
        _flushPendingReadEvent();
    }
  }

  AnalyticsTracker get _tracker => _analyticsTracker;

  void _flushPendingReadEvent() {
    if (_pendingReadSeconds <= 0) return;
    final seconds = _pendingReadSeconds;
    _pendingReadSeconds = 0;
    unawaited(
      _tracker.track(
        AnalyticsEvents.readDuration,
        params: {
          AnalyticsParams.articleId: widget.articleId,
          AnalyticsParams.seconds: seconds,
          AnalyticsParams.progressPercent: _progress,
        },
      ),
    );
  }

  void _onScroll() {
    if (_programmaticScroll || !_scrollController.hasClients) return;
    if (_suppressProgressSave) return;
    _wordOverlay?.hide();
    _wordOverlay = null;
    final position = _scrollController.position;
    final max = position.maxScrollExtent;
    final offset = _scrollController.offset;
    final next = max <= 0
        ? 0.0
        : (offset / max).clamp(0.0, 1.0).toDouble();
    final nearBottom = max > 0 && max - offset <= _completionSlack;
    final moved = (next - _progress).abs() > 0.005;
    final completionChanged = nearBottom && _pendingPosition?.isCompleted != true;
    if (!moved && !completionChanged) return;

    if (moved) setState(() => _progress = next);
    final depthBucket = (next * 10).floor().clamp(0, 10);
    if (depthBucket > _reportedDepth) {
      _reportedDepth = depthBucket.toDouble();
      unawaited(
        _tracker.track(
          AnalyticsEvents.scrollDepth,
          params: {
            AnalyticsParams.articleId: widget.articleId,
            AnalyticsParams.depthPercent: depthBucket * 10,
          },
        ),
      );
    }
    _lastKnownOffset = offset.round();
    _pendingPosition = _PendingPosition(
      progress: next,
      offset: offset.round(),
      isCompleted: nearBottom || next >= 0.995 || (_pendingPosition?.isCompleted ?? false),
    );
    if (nearBottom) {
      _flushPosition();
      return;
    }
    if (_positionTimer?.isActive ?? false) return;
    _positionTimer = Timer(_positionThrottle, () {
      _positionTimer = null;
      _flushPosition();
    });
  }

  void _flushPosition({
    ArticleDetailController? notifier,
    bool force = false,
  }) {
    if (_suppressProgressSave) return;
    _positionTimer?.cancel();
    _positionTimer = null;
    final pending = _pendingPosition;
    _pendingPosition = null;
    if (pending == null && !force && _progress <= 0) return;

    final target = notifier ?? _progressNotifier;
    if (target == null) return;
    final progress = pending?.progress ?? _progress;
    final offset = pending?.offset ??
        (_scrollController.hasClients
            ? _scrollController.offset.round()
            : _lastKnownOffset);
    _lastKnownOffset = offset;
    final completed = pending?.isCompleted ??
        _progress >= 0.995 ||
        (_scrollController.hasClients &&
            _scrollController.position.maxScrollExtent > 0 &&
            _scrollController.position.extentAfter <= _completionSlack);
    unawaited(
      target.saveProgress(
        progressPercent: progress,
        scrollOffset: offset,
        isCompleted: completed,
      ),
    );
  }

  void _startReadingTimer(String articleId) {
    if (!mounted) return;
    if (_readingTimer != null && _timedArticleId == articleId) return;
    _readingTimer?.cancel();
    _timedArticleId = articleId;
    _readingTimer = Timer.periodic(
      ref.read(readingTickIntervalProvider),
      (_) => _flushReadingDuration(),
    );
  }

  void _stopReadingTimer() {
    _readingTimer?.cancel();
    _readingTimer = null;
    _timedArticleId = null;
  }

  /// 前台按 [readingTickIntervalProvider] 的间隔落库；切后台 / dispose 仅停止计时。
  void _flushReadingDuration() {
    final target = _progressNotifier;
    if (target == null) return;
    unawaited(target.saveProgress(additionalSeconds: 1));
    _pendingReadSeconds += 1;
    _articleReadSeconds += 1;
    if (_pendingReadSeconds >= 30) _flushPendingReadEvent();
  }

  void _jumpTo(double offset) {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final upper = max > 0 ? max : 0.0;
    final target = offset.isFinite ? offset.clamp(0.0, upper) : 0.0;
    _programmaticScroll = true;
    _scrollController.jumpTo(target);
    _lastKnownOffset = target.round();
    _programmaticScroll = false;
  }

  void _prepareRestore(ArticleDetailState state) {
    if (state.status != ArticleDetailStatus.ready || state.article == null) {
      return;
    }
    if (_restoredArticleId == widget.articleId) return;

    final articleId = widget.articleId;
    final article = state.article!;
    final sourceOffset = _pendingSourceOffset;
    final record = state.progress;
    _restoredArticleId = articleId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sourceOffset != null) {
        _restoreFromSourceOffset(articleId, article, sourceOffset, 0);
      } else {
        _restorePosition(articleId, record, 0);
      }
    });
  }

  /// 显式 sourceOffset 优先于阅读进度：先按段落比例粗定位，首帧布局后按段落 RenderBox 精调。
  void _restoreFromSourceOffset(
    String articleId,
    Article article,
    int sourceOffset,
    int attempt,
  ) {
    if (!mounted || widget.articleId != articleId) return;
    if (!_scrollController.hasClients) {
      _retrySourceRestore(articleId, article, sourceOffset, attempt);
      return;
    }

    final paragraphs = splitArticleParagraphs(article.content);
    if (paragraphs.isEmpty) {
      _suppressProgressSave = false;
      return;
    }
    final index = paragraphIndexForOffset(paragraphs, sourceOffset);
    final max = _scrollController.position.maxScrollExtent;
    if (max <= 0 && attempt < 8) {
      _retrySourceRestore(articleId, article, sourceOffset, attempt + 1);
      return;
    }

    _positionTimer?.cancel();
    _positionTimer = null;
    _pendingPosition = null;
    _suppressProgressSave = true;
    final ratio = (index + 0.5) / paragraphs.length;
    final approximate = (ratio * max).clamp(0.0, max < 0 ? 0.0 : max).toDouble();
    _jumpTo(approximate);
    if ((_progress - ratio).abs() > 0.0001) {
      setState(() => _progress = max > 0 ? approximate / max : 0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fineTuneSourceOffset(articleId, article, paragraphs, index, attempt);
    });
  }

  void _fineTuneSourceOffset(
    String articleId,
    Article article,
    List<ArticleParagraph> paragraphs,
    int index,
    int attempt,
  ) {
    if (!mounted || widget.articleId != articleId) {
      _suppressProgressSave = false;
      return;
    }
    final context = index < _paragraphKeys.length
        ? _paragraphKeys[index].currentContext
        : null;
    final paragraphBox = context?.findRenderObject() as RenderBox?;
    final viewport = context == null
        ? null
        : Scrollable.of(context).context.findRenderObject() as RenderBox?;
    if (paragraphBox != null && viewport != null) {
      final delta = paragraphBox.localToGlobal(Offset.zero, ancestor: viewport).dy;
      _jumpTo(_scrollController.offset + delta - 8);
      if (_pendingSourceOffset != null) _activateWord(_pendingSourceOffset!);
      _suppressProgressSave = false;
      return;
    }
    if (attempt >= 8) {
      _suppressProgressSave = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restoreFromSourceOffset(
        articleId,
        article,
        paragraphs[index].start,
        attempt + 1,
      );
    });
  }

  void _retrySourceRestore(
    String articleId,
    Article article,
    int sourceOffset,
    int attempt,
  ) {
    if (attempt >= 8) {
      _suppressProgressSave = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restoreFromSourceOffset(articleId, article, sourceOffset, attempt + 1);
    });
  }

  void _restorePosition(String articleId, ReadingProgress? record, int attempt) {
    if (!mounted || widget.articleId != articleId) return;
    if (!_scrollController.hasClients) {
      _retryRestore(articleId, record, attempt);
      return;
    }

    final max = _scrollController.position.maxScrollExtent;
    final percent = (record?.progressPercent ?? 0).clamp(0.0, 1.0).toDouble();
    final savedOffset = record?.scrollOffset ?? 0;
    final target = savedOffset > 0 ? savedOffset.toDouble() : percent * max;
    if (target > max + 1 && attempt < 8) {
      _jumpTo(max);
      _retryRestore(articleId, record, attempt + 1);
      return;
    }

    _jumpTo(target);
    final settled = max > 0
        ? (target / max).clamp(0.0, 1.0).toDouble()
        : percent;
    if ((settled - _progress).abs() > 0.0001) {
      setState(() => _progress = settled);
    }
  }

  void _retryRestore(String articleId, ReadingProgress? record, int attempt) {
    if (attempt >= 8) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restorePosition(articleId, record, attempt + 1);
    });
  }

  void _trackLayoutSignature(String signature) {
    final previous = _layoutSignature;
    _layoutSignature = signature;
    if (previous == null || previous == signature) return;
    if (_restoredArticleId != widget.articleId) return;

    final articleId = widget.articleId;
    _pendingLayoutPercent = _progress;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.articleId != articleId) return;
      final percent = _pendingLayoutPercent;
      _pendingLayoutPercent = null;
      if (percent == null) return;
      final max = _scrollController.hasClients
          ? _scrollController.position.maxScrollExtent
          : 0;
      _jumpTo(percent * max);
    });
  }

  void _playEntranceOnce(ArticleDetailState state) {
    if (state.status != ArticleDetailStatus.ready || state.article == null) {
      return;
    }
    if (_animatedArticleId == widget.articleId) return;

    final articleId = widget.articleId;
    _animatedArticleId = articleId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.articleId != articleId) return;
      _entryController.forward(from: 0);
    });
  }

  void _ensureParagraphKeys(int count) {
    while (_paragraphKeys.length < count) {
      _paragraphKeys.add(GlobalKey());
    }
    if (_paragraphKeys.length > count) {
      _paragraphKeys.length = count;
    }
  }

  void _activateWord(int sourceOffset) {
    if (!mounted) return;
    setState(() => _activeOffset = sourceOffset);
    _wordHighlightController.forward(from: 0);
  }

  void _handleWordTap(
    WordMatch match,
    int sourceOffset,
    Offset globalPosition,
  ) {
    unawaited(
      _tracker.track(
        AnalyticsEvents.wordExplain,
        params: {
          AnalyticsParams.word: match.word,
          AnalyticsParams.articleId: widget.articleId,
          AnalyticsParams.sourceOffset: sourceOffset,
        },
      ),
    );
    _showWordOverlay(match, sourceOffset, globalPosition);
  }

  void _handleWordLongPress(
    WordMatch match,
    int sourceOffset,
    Offset globalPosition,
  ) {
    _showWordOverlay(match, sourceOffset, globalPosition);
  }

  void _showWordOverlay(
    WordMatch match,
    int sourceOffset,
    Offset globalPosition,
  ) {
    final definition = MockDictionary.lookup(match.word).storedDefinition;
    unawaited(
      _tracker.track(
        AnalyticsEvents.wordLookup,
        params: {
          AnalyticsParams.word: match.word,
          AnalyticsParams.articleId: widget.articleId,
          AnalyticsParams.sourceOffset: sourceOffset,
        },
      ),
    );
    _wordOverlay?.hide();
    _wordOverlay = WordPickOverlay(
      context: context,
      word: match.word,
      definition: definition,
      onCollect: () async {
        final item = VocabularyItem(
          id: VocabularyItem.buildId(widget.articleId, match.word, sourceOffset),
          word: match.word,
          definition: definition,
          articleId: widget.articleId,
          sourceOffset: sourceOffset,
          createdAt: DateTime.now(),
        );
        await ref.read(vocabularyRepositoryProvider).collect(item);
        unawaited(
          _tracker.track(
            AnalyticsEvents.wordCollect,
            params: {
              AnalyticsParams.word: match.word,
              AnalyticsParams.articleId: widget.articleId,
              AnalyticsParams.sourceOffset: sourceOffset,
              AnalyticsParams.definitionSource: 'mock_dictionary',
            },
          ),
        );
        if (mounted) ref.invalidate(vocabularyProvider);
      },
    );
    _wordOverlay!.show(globalPosition);
  }

  Future<void> _shareArticle(Article article) async {
    await Clipboard.setData(
      ClipboardData(
        text: '${article.title}\n英语阅读学习 · 文章 ${article.id}',
      ),
    );
    unawaited(
      _tracker.track(
        AnalyticsEvents.share,
        params: {
          AnalyticsParams.articleId: article.id,
          AnalyticsParams.channel: 'clipboard',
        },
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制文章标题与链接')),
    );
  }

  /// isCompleted 首次由 false 变 true 时安排一次庆祝；已进入的已读文章不补播。
  void _observeCompletion(ArticleDetailState detail) {
    if (detail.status != ArticleDetailStatus.ready) return;
    final completed = detail.progress?.isCompleted ?? false;
    if (_completionArticleId != widget.articleId) {
      _completionArticleId = widget.articleId;
      _lastCompletion = completed;
      return;
    }
    if (completed && _lastCompletion == false && !_celebrationScheduled) {
      _celebrationScheduled = true;
      if (!_finishTracked) {
        _finishTracked = true;
        unawaited(
          _tracker.track(
            AnalyticsEvents.articleFinish,
            params: {
              AnalyticsParams.articleId: widget.articleId,
              AnalyticsParams.readSeconds: _articleReadSeconds,
            },
          ),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _celebrationTrigger++);
      });
    }
    _lastCompletion = completed;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider);
    final detail = ref.watch(articleDetailProvider(widget.articleId));
    if (detail.article != null) {
      _ensureParagraphKeys(
        splitArticleParagraphs(detail.article!.content).length,
      );
    }
    _trackLayoutSignature('${settings.fontSize}:${settings.lineHeight}');
    _playEntranceOnce(detail);
    _prepareRestore(detail);
    _observeCompletion(detail);

    final colorScheme = Theme.of(context).colorScheme;
    final divider = colorScheme.brightness == Brightness.dark
        ? AppPalette.paperDim.withValues(alpha: 0.24)
        : AppPalette.hairline;
    final dictionaryWords = detail.article == null
        ? const <String>{}
        : dictionaryWordsForArticle(detail.article!.content).toSet();
    final collectedOffsets = ref
        .watch(vocabularyProvider)
        .items
        .where((item) => item.articleId == widget.articleId)
        .map((item) => item.sourceOffset)
        .toSet();

    return Stack(
      children: [
        Scaffold(
      appBar: AppBar(
        title: Hero(
          tag: 'article-title-${widget.articleId}',
          child: Text(
            detail.article?.title ?? '文章 ${widget.articleId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/articles'),
        ),
        actions: [
          IconButton(
            key: const ValueKey('article-share-button'),
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享文章',
            onPressed: detail.article == null
                ? null
                : () => unawaited(_shareArticle(detail.article!)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: ProgressRing(progress: _progress)),
          ),
        ],
      ),
      body: Column(
        children: [
          _ReadingToolbar(
            settings: settings,
            divider: divider,
            onFontSize: (delta) => unawaited(
              ref
                  .read(readerSettingsProvider.notifier)
                  .setFontSize(settings.fontSize + delta),
            ),
            onLineHeight: (delta) => unawaited(
              ref
                  .read(readerSettingsProvider.notifier)
                  .setLineHeight(settings.lineHeight + delta),
            ),
            onThemeCycle: () => unawaited(
              ref.read(readerSettingsProvider.notifier).cycleTheme(),
            ),
          ),
          Expanded(
            child: _ArticleBody(
              controller: _scrollController,
              entryAnimation: _entryAnimation,
              detail: detail,
              settings: settings,
              divider: divider,
              paragraphKeys: _paragraphKeys,
              dictionaryWords: dictionaryWords,
              collectedOffsets: collectedOffsets,
              activeOffset: _activeOffset,
              activePulse: _wordHighlightController.value,
              onWordTap: _handleWordTap,
              onWordLongPress: _handleWordLongPress,
              onRetry: () => unawaited(
                ref.read(articleDetailProvider(widget.articleId).notifier).retry(),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _ArticleNavigation(
        detail: detail,
        progress: _progress,
        isCompleted: detail.progress?.isCompleted ?? false,
        divider: divider,
        onPrevious: detail.previousArticle == null
            ? null
            : () {
                final previous = detail.previousArticle!;
                unawaited(
                  _tracker.track(
                    AnalyticsEvents.articleOpen,
                    params: {
                      AnalyticsParams.articleId: previous.id,
                      AnalyticsParams.source: 'list',
                    },
                  ),
                );
                context.go('/articles/${previous.id}');
              },
        onNext: detail.nextArticle == null
            ? null
            : () {
                final next = detail.nextArticle!;
                unawaited(
                  _tracker.track(
                    AnalyticsEvents.articleOpen,
                    params: {
                      AnalyticsParams.articleId: next.id,
                      AnalyticsParams.source: 'list',
                    },
                  ),
                );
                context.go('/articles/${next.id}');
              },
      ),
        ),
        Positioned(
          top: 112,
          right: 24,
          child: CompletionCelebration(trigger: _celebrationTrigger),
        ),
      ],
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wordOverlay?.hide();
    _wordOverlay = null;
    _flushPosition(force: true);
    _flushPendingReadEvent();
    _stopReadingTimer();
    _positionTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _wordHighlightController.dispose();
    _entryController.dispose();
    super.dispose();
  }
}

class _PendingPosition {
  const _PendingPosition({
    required this.progress,
    required this.offset,
    required this.isCompleted,
  });

  final double progress;
  final int offset;
  final bool isCompleted;
}

class _ReadingToolbar extends StatelessWidget {
  const _ReadingToolbar({
    required this.settings,
    required this.divider,
    required this.onFontSize,
    required this.onLineHeight,
    required this.onThemeCycle,
  });

  final ReaderSettings settings;
  final Color divider;
  final ValueChanged<double> onFontSize;
  final ValueChanged<double> onLineHeight;
  final VoidCallback onThemeCycle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final themeLabel = switch (settings.theme) {
      ReaderTheme.light => '浅色',
      ReaderTheme.dark => '夜间',
      ReaderTheme.eyeCare => '护眼',
    };

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: divider, width: 1)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Row(
                children: [
                  _TypographyStepper(
                    caption: '字号',
                    value: '${settings.fontSize.round()}',
                    decreaseLabel: 'A−',
                    increaseLabel: 'A+',
                    decreaseSemantic: 'font-size-decrease',
                    increaseSemantic: 'font-size-increase',
                    canDecrease: settings.fontSize > ReaderSettings.minFontSize,
                    canIncrease: settings.fontSize < ReaderSettings.maxFontSize,
                    onDecrease: () => onFontSize(-2),
                    onIncrease: () => onFontSize(2),
                    divider: divider,
                    colorScheme: colorScheme,
                  ),
                  const SizedBox(width: 8),
                  _TypographyStepper(
                    caption: '行距',
                    value: settings.lineHeight.toStringAsFixed(1),
                    decreaseLabel: '−',
                    increaseLabel: '+',
                    decreaseSemantic: 'line-height-decrease',
                    increaseSemantic: 'line-height-increase',
                    canDecrease: settings.lineHeight > ReaderSettings.minLineHeight,
                    canIncrease: settings.lineHeight < ReaderSettings.maxLineHeight,
                    onDecrease: () => onLineHeight(-0.1),
                    onIncrease: () => onLineHeight(0.1),
                    divider: divider,
                    colorScheme: colorScheme,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _ToolButton(
              label: themeLabel,
              semanticLabel: 'theme-toggle',
              colorScheme: colorScheme,
              active: settings.theme != ReaderTheme.light,
              onPressed: onThemeCycle,
            ),
          ],
        ),
      ),
    );
  }
}

class _TypographyStepper extends StatelessWidget {
  const _TypographyStepper({
    required this.caption,
    required this.value,
    required this.decreaseLabel,
    required this.increaseLabel,
    required this.decreaseSemantic,
    required this.increaseSemantic,
    required this.canDecrease,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
    required this.divider,
    required this.colorScheme,
  });

  final String caption;
  final String value;
  final String decreaseLabel;
  final String increaseLabel;
  final String decreaseSemantic;
  final String increaseSemantic;
  final bool canDecrease;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final Color divider;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          caption,
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.2,
            color: colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 48,
          decoration: BoxDecoration(
            border: Border.all(color: divider, width: 1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepperButton(
                label: decreaseLabel,
                semanticLabel: decreaseSemantic,
                colorScheme: colorScheme,
                enabled: canDecrease,
                onPressed: onDecrease,
              ),
              Container(width: 1, height: 24, color: divider),
              SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              Container(width: 1, height: 24, color: divider),
              _StepperButton(
                label: increaseLabel,
                semanticLabel: increaseSemantic,
                colorScheme: colorScheme,
                enabled: canIncrease,
                onPressed: onIncrease,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.label,
    required this.semanticLabel,
    required this.colorScheme,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final String semanticLabel;
  final ColorScheme colorScheme;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: 48,
        height: 48,
        child: TextButton(
          onPressed: enabled ? onPressed : null,
          style: TextButton.styleFrom(
            foregroundColor: colorScheme.onSurface,
            disabledForegroundColor:
                colorScheme.onSurface.withValues(alpha: 0.3),
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.semanticLabel,
    required this.colorScheme,
    this.active = false,
    this.onPressed,
  });

  final String label;
  final String semanticLabel;
  final ColorScheme colorScheme;
  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: 48,
        height: 48,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: colorScheme.onSurface,
            disabledForegroundColor:
                colorScheme.onSurface.withValues(alpha: 0.3),
            side: BorderSide(
              color: active ? AppPalette.signal : colorScheme.onSurface.withValues(alpha: 0.24),
              width: active ? 2 : 1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            padding: EdgeInsets.zero,
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _ArticleBody extends StatelessWidget {
  const _ArticleBody({
    required this.controller,
    required this.entryAnimation,
    required this.detail,
    required this.settings,
    required this.divider,
    required this.paragraphKeys,
    required this.dictionaryWords,
    required this.collectedOffsets,
    this.activeOffset,
    this.activePulse = 1,
    required this.onWordTap,
    required this.onWordLongPress,
    required this.onRetry,
  });

  final ScrollController controller;
  final Animation<double> entryAnimation;
  final ArticleDetailState detail;
  final ReaderSettings settings;
  final Color divider;
  final List<GlobalKey> paragraphKeys;
  final Set<String> dictionaryWords;
  final Set<int> collectedOffsets;
  final int? activeOffset;
  final double activePulse;
  final void Function(WordMatch, int, Offset) onWordTap;
  final void Function(WordMatch, int, Offset) onWordLongPress;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (detail.isLoading) {
      return const SkeletonLoader(itemCount: 5);
    }
    if (detail.isError) {
      return _StatusPanel(
        label: 'detail-error',
        message: detail.errorMessage ?? '正文加载失败',
        actionLabel: '重试',
        onAction: onRetry,
      );
    }

    final article = detail.article;
    if (article == null) {
      return const _StatusPanel(
        label: 'detail-missing',
        message: '文章不存在或已下架',
      );
    }

    final paragraphs = splitArticleParagraphs(article.content);
    if (paragraphs.isEmpty) {
      return const _StatusPanel(
        label: 'empty-article',
        message: '这篇文章暂无正文',
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    return FadeTransition(
      opacity: entryAnimation,
      child: SlideTransition(
        position: entryAnimation.drive(
          Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero),
        ),
        child: ListView.builder(
          controller: controller,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          itemCount: paragraphs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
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
                            article.title.isEmpty ? 'INK' : article.title.substring(0, 1),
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
                          Text(
                            article.title,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${AppConstants.categories[article.category.index]} · '
                            '${AppConstants.difficulties[article.difficulty.index]} · '
                            '${article.wordCount} words',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.2,
                              color: colorScheme.onSurface.withValues(alpha: 0.62),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            final paragraphIndex = index - 1;
            return ArticleRichParagraph(
              paragraph: paragraphs[paragraphIndex],
              paragraphKey: paragraphIndex < paragraphKeys.length
                  ? paragraphKeys[paragraphIndex]
                  : GlobalKey(),
              style: TextStyle(
                fontSize: settings.fontSize,
                height: settings.lineHeight,
                letterSpacing: 0.2,
                color: colorScheme.onSurface,
              ),
              dictionaryWords: dictionaryWords,
              collectedOffsets: collectedOffsets,
              activeOffset: activeOffset,
              activePulse: activePulse,
              onWordTap: onWordTap,
              onWordLongPress: onWordLongPress,
            );
          },
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.label,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                SizedBox(
                  width: 200,
                  child: SignalButton(label: actionLabel!, onPressed: onAction),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ArticleNavigation extends StatelessWidget {
  const _ArticleNavigation({
    required this.detail,
    required this.progress,
    required this.isCompleted,
    required this.divider,
    required this.onPrevious,
    required this.onNext,
  });

  final ArticleDetailState detail;
  final double progress;
  final bool isCompleted;
  final Color divider;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BottomAppBar(
      color: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            Semantics(
              label: 'previous-article',
              child: TextButton.icon(
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left),
                label: const Text('上一篇'),
              ),
            ),
            Expanded(
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '阅读进度 ${(progress * 100).round()}%',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.2,
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                    if (isCompleted) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 6,
                        height: 6,
                        child: ColoredBox(color: AppPalette.signal),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        '已读',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Semantics(
              label: 'next-article',
              child: TextButton.icon(
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right),
                label: const Text('下一篇'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
