import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/data/repositories/vocabulary_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_paragraphs.dart';
import 'package:english_reading/features/article/presentation/word_pick_overlay.dart';
import 'package:english_reading/features/vocabulary/presentation/vocabulary_page.dart';

import 'support/harness.dart';

bool _ignoreFrameTiming = false;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineAnimationFlowTests();
}

void defineAnimationFlowTests() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('动效交互：Tab 滑动、Hero 转场与右滑返回', (tester) async {
    await startApp(tester);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    await tester.tap(find.byKey(const ValueKey<String>('tab-articles')));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);
    await capturePlatform(binding, tester, 'motion-tab-articles');

    await tester.tap(find.byKey(const ValueKey<String>('tab-vocabulary')));
    await tester.pumpAndSettle();
    expect(find.byType(VocabularyPage), findsOneWidget);
    await capturePlatform(binding, tester, 'tab-indicator');

    await tester.tap(find.byKey(const ValueKey<String>('tab-articles')));
    await tester.pumpAndSettle();
    final articles = await ArticleRepository().getArticles();
    expect(articles.isNotEmpty, isTrue);
    final article = articles.first;

    await capturePlatform(binding, tester, 'motion-shared-element-before');
    await _measureFrames('转场', tester, () async {
      await tester.tap(find.text(article.title).first);
      await tester.pump(const Duration(milliseconds: 120));
      await _captureWithoutTiming(binding, tester, 'motion-shared-element-mid');
      await tester.pumpAndSettle();
    });
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    await capturePlatform(binding, tester, 'motion-shared-element-after');

    await _measureFrames('滚动与手势返回', tester, () async {
      await tester.drag(_detailListFinder(tester), const Offset(0, -240));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(8, 400));
      await gesture.moveBy(const Offset(300, 0));
      await tester.pump();
      await _captureWithoutTiming(binding, tester, 'gesture-back');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    expect(find.byType(ArticleDetailPage), findsNothing);
    expect(find.text(article.title).first, findsOneWidget);
    final backProgress = await tester.runAsync(
      () => ReadingProgressRepository().find(article.id),
    );
    expect(backProgress?.scrollOffset, greaterThan(0));
  });

  testWidgets('动效反馈：长按取词、完成庆祝与数据无回归', (tester) async {
    await startApp(tester);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    await signInIfNeeded(tester);

    await tester.tap(find.byKey(const ValueKey<String>('tab-articles')));
    await tester.pumpAndSettle();
    final articles = await ArticleRepository().getArticles();
    final article = articles.first;
    await tester.tap(find.text(article.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);

    final paragraphs = splitArticleParagraphs(article.content);
    final paragraph = paragraphs.first;
    final rawWord = RegExp(r'[A-Za-z]{4,}').firstMatch(paragraph.text)!.group(0)!;
    final word = wordMatchAt(paragraph.text, paragraph.text.indexOf(rawWord))!.word;
    final paragraphFinder = find.text(paragraph.text).first;

    await tester.longPressAt(centerOfWord(tester, paragraphFinder, word));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('word-pick-$word')), findsOneWidget);
    await capturePlatform(binding, tester, 'motion-long-press');

    await tester.tap(find.byKey(const ValueKey<String>('word-collect-button')));
    await tester.pumpAndSettle();
    await waitUntil(
      tester,
      () async => (await VocabularyRepository().getAll()).length == 1,
      description: '生词落库',
    );
    await capturePlatform(binding, tester, 'motion-collect-feedback');

    await _measureFrames('庆祝', tester, () async {
      final list = _detailList(tester);
      list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
      var appeared = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (find.bySemanticsLabel('completion-celebration').evaluate().isNotEmpty) {
          appeared = true;
          break;
        }
      }
      expect(appeared, isTrue);
      await _captureWithoutTiming(binding, tester, 'celebration');
      await tester.pumpAndSettle();
      await _captureWithoutTiming(binding, tester, 'motion-celebration-end');
    });

    final progress = await tester.runAsync(
      () => ReadingProgressRepository().find(article.id),
    );
    final words = await tester.runAsync(() => VocabularyRepository().getAll());
    expect(progress?.isCompleted, isTrue);
    expect(words, hasLength(1));
  });
}

Future<void> _measureFrames(
  String scene,
  WidgetTester tester,
  Future<void> Function() action,
) async {
  final samples = <FrameTiming>[];
  void record(List<FrameTiming> timings) {
    if (!_ignoreFrameTiming) samples.addAll(timings);
  }
  WidgetsBinding.instance.addTimingsCallback(record);
  try {
    await action();
  } finally {
    WidgetsBinding.instance.removeTimingsCallback(record);
    _ignoreFrameTiming = false;
  }

  if (samples.isEmpty) {
    debugPrint('FRAME_TIMING|$scene|samples=0|note=no-timing-samples');
    return;
  }
  final builds = samples
      .map((timing) => timing.buildDuration.inMicroseconds / 1000)
      .toList()
     ..sort();
  final rasters = samples
      .map((timing) => timing.rasterDuration.inMicroseconds / 1000)
      .toList()
      ..sort();
  final total = samples
      .map(
        (timing) =>
            (timing.buildDuration.inMicroseconds +
                    timing.rasterDuration.inMicroseconds) /
            1000,
      )
      .toList()
      ..sort();
  final average = total.reduce((a, b) => a + b) / total.length;
  final p95Index =
      (total.length * 0.95).ceil().clamp(0, total.length - 1).toInt();
  debugPrint(
    'FRAME_TIMING|$scene'
    '|samples=${total.length}'
    '|avg_total_ms=${average.toStringAsFixed(2)}'
    '|p95_total_ms=${total[p95Index].toStringAsFixed(2)}'
    '|avg_build_ms=${(builds.reduce((a, b) => a + b) / builds.length).toStringAsFixed(2)}'
    '|avg_raster_ms=${(rasters.reduce((a, b) => a + b) / rasters.length).toStringAsFixed(2)}'
    '|implied_fps=${(1000 / average).toStringAsFixed(1)}',
  );
}

Future<void> _captureWithoutTiming(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  _ignoreFrameTiming = true;
  try {
    await capturePlatform(binding, tester, name);
  } finally {
    _ignoreFrameTiming = false;
  }
}

Finder _detailListFinder(WidgetTester tester) {
  return find.descendant(
    of: find.byType(ArticleDetailPage),
    matching: find.byType(ListView),
  );
}

ListView _detailList(WidgetTester tester) {
  return tester.widget<ListView>(_detailListFinder(tester).first);
}
