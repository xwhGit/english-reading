import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/article_rich_text.dart';

const String _sentence =
    'The apprentice watched a loom move in a quiet room.';

Widget _host({
  required GlobalKey key,
  required Set<String> dictionaryWords,
  Set<int> collectedOffsets = const {},
  int? activeOffset,
  double activePulse = 1,
  void Function(dynamic, int, Offset)? onWordTap,
  void Function(dynamic, int, Offset)? onWordLongPress,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: ArticleRichParagraph(
          paragraph: ArticleParagraph(start: 0, text: _sentence),
          paragraphKey: key,
          style: const TextStyle(fontSize: 18),
          dictionaryWords: dictionaryWords,
          collectedOffsets: collectedOffsets,
          activeOffset: activeOffset,
          activePulse: activePulse,
          onWordTap: onWordTap == null
              ? null
              : (match, offset, position) => onWordTap(match, offset, position),
          onWordLongPress: onWordLongPress == null
              ? null
              : (match, offset, position) =>
                  onWordLongPress(match, offset, position),
        ),
      ),
    ),
  );
}

Offset _wordCenter(WidgetTester tester, String word) {
  final render = tester.renderObject<RenderParagraph>(find.text(_sentence));
  final start = _sentence.indexOf(word);
  final boxes = render.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + word.length),
  );
  return render.localToGlobal(
    Offset((boxes.first.left + boxes.first.right) / 2,
        (boxes.first.top + boxes.first.bottom) / 2),
  );
}

Iterable<TextSpan> _allSpans(InlineSpan span) sync* {
  if (span is! TextSpan) return;
  yield span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _allSpans(child);
  }
}

TextSpan _spanFor(WidgetTester tester, String word) {
  final root = tester.widget<RichText>(find.byType(RichText)).text;
  return _allSpans(root).firstWhere((span) => span.text == word);
}

void main() {
  group('文章词表与富文本', () {
    test('每篇最多选出 10 个内置释义词且按首次出现去重', () {
      final words = List<String>.generate(
        30,
        (index) => index.isEven ? 'loom' : 'unlistedword$index',
      ).join(' ');
      final result = dictionaryWordsForArticle(words);
      expect(result, ['loom']);
      expect(result.length, lessThanOrEqualTo(10));

      final many = List<String>.generate(
        40,
        (index) => 'word$index',
      ).join(' ');
      expect(dictionaryWordsForArticle(many).length, 0);
    });

    testWidgets('内置释义词加虚线下划线，收藏词有高亮背景', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _host(
          key: key,
          dictionaryWords: {'apprentice'},
          collectedOffsets: {_sentence.indexOf('loom')},
        ),
      );

      final apprentice = _spanFor(tester, 'apprentice');
      expect(apprentice.style?.decoration, TextDecoration.underline);
      expect(apprentice.style?.decorationStyle, TextDecorationStyle.dotted);
      expect(apprentice.style?.background, isNull);

      final loom = _spanFor(tester, 'loom');
      expect(loom.style?.background, isNotNull);
      expect(
        loom.style!.background!.color.a,
        greaterThan(0),
      );
    });

    testWidgets('激活词比普通收藏词更亮，脉冲结束后回落到稳定高亮', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _host(
          key: key,
          dictionaryWords: {'apprentice'},
          collectedOffsets: {
            _sentence.indexOf('apprentice'),
            _sentence.indexOf('loom'),
          },
          activeOffset: _sentence.indexOf('apprentice'),
          activePulse: 0,
        ),
      );
      final activeStart = _spanFor(tester, 'apprentice').style!.background!.color.a;
      final collected = _spanFor(tester, 'loom').style!.background!.color.a;
      expect(activeStart, greaterThan(collected));

      await tester.pumpWidget(
        _host(
          key: key,
          dictionaryWords: {'apprentice'},
          collectedOffsets: {
            _sentence.indexOf('apprentice'),
            _sentence.indexOf('loom'),
          },
          activeOffset: _sentence.indexOf('apprentice'),
          activePulse: 1,
        ),
      );
      final activeEnd = _spanFor(tester, 'apprentice').style!.background!.color.a;
      expect(activeEnd, lessThan(activeStart));
      expect(activeEnd, greaterThan(collected));
    });

    testWidgets('单击有释义的词只触发解释，长按只触发取词', (tester) async {
      final key = GlobalKey();
      var taps = 0;
      var longPresses = 0;
      await tester.pumpWidget(
        _host(
          key: key,
          dictionaryWords: {'apprentice'},
          onWordTap: (_, _, _) => taps++,
          onWordLongPress: (_, _, _) => longPresses++,
        ),
      );
      final center = _wordCenter(tester, 'apprentice');

      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(longPresses, 0);

      await tester.longPressAt(center);
      await tester.pumpAndSettle();
      expect(longPresses, 1);
      expect(taps, 1);
    });

    testWidgets('单击非释义词不触发解释，长按仍可取词', (tester) async {
      final key = GlobalKey();
      var taps = 0;
      var longPresses = 0;
      await tester.pumpWidget(
        _host(
          key: key,
          dictionaryWords: {'apprentice'},
          onWordTap: (_, _, _) => taps++,
          onWordLongPress: (_, _, _) => longPresses++,
        ),
      );
      final center = _wordCenter(tester, 'quiet');

      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(taps, 0);

      await tester.longPressAt(center);
      await tester.pumpAndSettle();
      expect(longPresses, 1);
    });
  });
}
