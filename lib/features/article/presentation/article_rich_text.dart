import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/dictionary/mock_dictionary.dart';
import 'article_paragraphs.dart';
import 'word_pick_overlay.dart';

const int _maxDictionaryWordsPerArticle = 10;

final Map<String, List<String>> _dictionaryWordsCache = {};

/// 每篇文章最多取前 10 个有内置释义的单词，按首次出现顺序去重。
///
/// 结果只用于「单击展示解释」的轻量入口；长按取词仍覆盖正文所有英文单词。
List<String> dictionaryWordsForArticle(String content) {
  final cached = _dictionaryWordsCache[content];
  if (cached != null) return cached;

  final words = <String>{};
  final result = <String>[];
  for (final match in wordMatchAll(content)) {
    final key = match.word.toLowerCase();
    if (words.contains(key)) continue;
    words.add(key);
    if (MockDictionary.lookup(match.word).source != DictionarySource.builtIn) {
      continue;
    }
    result.add(key);
    if (result.length >= _maxDictionaryWordsPerArticle) break;
  }
  final immutable = List<String>.unmodifiable(result);
  _dictionaryWordsCache[content] = immutable;
  return immutable;
}

/// 供测试与富文本内部复用的英文单词遍历。
Iterable<WordMatch> wordMatchAll(String text) sync* {
  final pattern = RegExp(r"[A-Za-z]+(?:['’\-][A-Za-z]+)*");
  for (final match in pattern.allMatches(text)) {
    yield WordMatch(
      word: match.group(0)!,
      start: match.start,
      end: match.end,
    );
  }
}

/// 段落富文本：有内置释义的词加虚线下划线，已收藏的词高亮，
/// 从生词本跳回的词额外做一次呼吸式激活高亮。
///
/// 单击与长按共用同一个 [GestureDetector]：Flutter 手势竞技场会让长按胜出，
/// 因此长按取词不会误触发单击解释。
class ArticleRichParagraph extends StatelessWidget {
  const ArticleRichParagraph({
    super.key,
    required this.paragraph,
    required this.paragraphKey,
    required this.style,
    this.dictionaryWords = const {},
    this.collectedOffsets = const {},
    this.activeOffset,
    this.activePulse = 1,
    this.onWordTap,
    this.onWordLongPress,
  });

  final ArticleParagraph paragraph;
  final GlobalKey paragraphKey;
  final TextStyle style;
  final Set<String> dictionaryWords;
  final Set<int> collectedOffsets;
  final int? activeOffset;
  final double activePulse;
  final void Function(WordMatch match, int sourceOffset, Offset position)?
      onWordTap;
  final void Function(WordMatch match, int sourceOffset, Offset position)?
      onWordLongPress;

  WordMatch? _matchAt(Offset globalPosition) {
    final renderObject = paragraphKey.currentContext?.findRenderObject();
    if (renderObject is! RenderParagraph) return null;
    final local = renderObject.globalToLocal(globalPosition);
    final position = renderObject.getPositionForOffset(local);
    return wordMatchAt(paragraph.text, position.offset);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final underlineColor = isDark ? AppPalette.paperDim : AppPalette.graphite;
    final collectedColor = isDark
        ? AppPalette.signal.withValues(alpha: 0.22)
        : AppPalette.signal.withValues(alpha: 0.16);
    final activeAlpha = 0.30 + 0.30 * (1 - activePulse.clamp(0.0, 1.0));
    final activeColor = AppPalette.signal.withValues(alpha: activeAlpha);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final match = _matchAt(details.globalPosition);
        if (match == null) return;
        if (!dictionaryWords.contains(match.word.toLowerCase())) return;
        onWordTap?.call(
          match,
          paragraph.start + match.start,
          details.globalPosition,
        );
      },
      onLongPressStart: (details) {
        final match = _matchAt(details.globalPosition);
        if (match == null) return;
        onWordLongPress?.call(
          match,
          paragraph.start + match.start,
          details.globalPosition,
        );
      },
      child: AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        style: style,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text.rich(
            key: paragraphKey,
            _buildSpan(
              underlineColor: underlineColor,
              collectedColor: collectedColor,
              activeColor: activeColor,
            ),
          ),
        ),
      ),
    );
  }

  TextSpan _buildSpan({
    required Color underlineColor,
    required Color collectedColor,
    required Color activeColor,
  }) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in wordMatchAll(paragraph.text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: paragraph.text.substring(cursor, match.start)));
      }
      final sourceOffset = paragraph.start + match.start;
      final isDictionary = dictionaryWords.contains(match.word.toLowerCase());
      final isCollected = collectedOffsets.contains(sourceOffset);
      final isActive = activeOffset == sourceOffset;
      final background = isActive
          ? (Paint()..color = activeColor)
          : isCollected
              ? (Paint()..color = collectedColor)
              : null;
      spans.add(
        TextSpan(
          text: match.word,
          style: TextStyle(
            decoration: isDictionary || isActive
                ? TextDecoration.underline
                : null,
            decorationStyle:
                isActive ? TextDecorationStyle.solid : TextDecorationStyle.dotted,
            decorationColor: underlineColor,
            decorationThickness: isActive ? 2 : 1,
            background: background,
            fontWeight: isActive ? FontWeight.w700 : null,
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < paragraph.text.length) {
      spans.add(TextSpan(text: paragraph.text.substring(cursor)));
    }
    return TextSpan(text: '', style: style, children: spans);
  }
}
