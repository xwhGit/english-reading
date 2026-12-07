import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../shared/widgets/collect_button.dart';

final RegExp _englishWord = RegExp(r"[A-Za-z]+(?:['’\-][A-Za-z]+)*");

class WordMatch {
  const WordMatch({required this.word, required this.start, required this.end});

  final String word;
  final int start;
  final int end;
}

/// 以 RenderParagraph 换算出的字符位置为中心，按英文单词正则扩展词边界。
/// 落在词间空白或标点上时取距离不超过 2 个字符的相邻单词。
WordMatch? wordMatchAt(String text, int offset) {
  if (text.isEmpty) return null;
  var cursor = 0;
  WordMatch? nearest;
  var nearestDistance = 3;
  for (final match in _englishWord.allMatches(text)) {
    final candidate = WordMatch(
      word: match.group(0)!,
      start: match.start,
      end: match.end,
    );
    if (offset >= candidate.start && offset < candidate.end) {
      return candidate;
    }
    final distance = offset < candidate.start
        ? candidate.start - offset
        : offset - candidate.end;
    if (distance < nearestDistance) {
      nearest = candidate;
      nearestDistance = distance;
    }
    cursor = match.end;
  }
  return cursor == 0 ? null : nearest;
}

String? wordAtOffset(String text, int offset) => wordMatchAt(text, offset)?.word;

/// 轻量取词浮层：覆盖在正文上方，不占用滚动视图，关闭不影响阅读进度。
class WordPickOverlay {
  WordPickOverlay({
    required BuildContext context,
    required this.word,
    required this.definition,
    required this.onCollect,
  }) : _overlay = Overlay.of(context, rootOverlay: true);

  final String word;
  final String definition;
  final Future<void> Function() onCollect;
  final OverlayState _overlay;
  OverlayEntry? _entry;

  bool get isVisible => _entry != null;

  void show(Offset globalPosition) {
    hide();
    final size = MediaQuery.of(_overlay.context).size;
    const cardWidth = 288.0;
    const estimatedHeight = 176.0;
    final maxLeft = (size.width - cardWidth - 16).clamp(16.0, double.infinity);
    final maxTop =
        (size.height - estimatedHeight - 16).clamp(16.0, double.infinity);
    final left = globalPosition.dx.clamp(16.0, maxLeft).toDouble();
    final top = globalPosition.dy.clamp(16.0, maxTop).toDouble();

    _entry = OverlayEntry(
      builder: (_) => Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'word-overlay-dismiss',
              container: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: hide,
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: cardWidth,
            child: _WordPickCard(
              key: ValueKey('word-pick-$word'),
              word: word,
              definition: definition,
              onClose: hide,
              onCollect: onCollect,
            ),
          ),
        ],
      ),
    );
    _overlay.insert(_entry!);
  }

  void hide() {
    final entry = _entry;
    if (entry == null) return;
    entry.remove();
    _entry = null;
  }
}

class _WordPickCard extends StatefulWidget {
  const _WordPickCard({
    super.key,
    required this.word,
    required this.definition,
    required this.onClose,
    required this.onCollect,
  });

  final String word;
  final String definition;
  final VoidCallback onClose;
  final Future<void> Function() onCollect;

  @override
  State<_WordPickCard> createState() => _WordPickCardState();
}

class _WordPickCardState extends State<_WordPickCard> {
  bool _collected = false;

  Future<void> _collect() async {
    if (_collected) return;
    setState(() => _collected = true);
    try {
      await widget.onCollect();
    } catch (_) {
      if (mounted) setState(() => _collected = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final divider = colorScheme.brightness == Brightness.dark
        ? AppPalette.paperDim.withValues(alpha: 0.24)
        : AppPalette.hairline;

    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: divider, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: 'word-pick-${widget.word}',
                    child: Text(
                      widget.word,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton(
                    key: const ValueKey('word-picker-close'),
                    icon: const Icon(Icons.close, size: 18),
                    color: colorScheme.onSurface.withValues(alpha: 0.62),
                    onPressed: widget.onClose,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Semantics(
              label: 'definition-${widget.word}',
              container: true,
              child: Text(
                widget.definition,
                key: ValueKey('definition-${widget.word}'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: colorScheme.onSurface.withValues(alpha: 0.82),
                ),
              ),
            ),
            const SizedBox(height: 12),
            CollectButton(
              key: const ValueKey('word-collect-button'),
              label: _collected ? '已收藏' : '收藏',
              semanticLabel: _collected
                  ? 'collected-${widget.word}'
                  : 'collect-${widget.word}',
              collected: _collected,
              onPressed: _collect,
            ),
          ],
        ),
      ),
    );
  }
}
