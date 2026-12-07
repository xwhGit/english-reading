import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/local/database.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/data/repositories/reading_progress_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/article/presentation/article_list_page.dart';
import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/main.dart' as app;
import 'package:english_reading/shared/widgets/signal_button.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阅读进度：恢复、上下篇独立、完成态与累计时长', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    if (find.byType(LoginPage).evaluate().isNotEmpty) {
      await tester.enterText(find.byType(TextField).at(0), 'reader@example.com');
      await tester.enterText(find.byType(TextField).at(1), '123456');
      await tester.tap(find.byType(SignalButton));
      await tester.pumpAndSettle();
    }

    final db = await AppDatabase().database;
    await db.delete('reading_progress');
    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);

    final articles = await ArticleRepository().getArticles();
    expect(articles.length, greaterThanOrEqualTo(2));
    final first = articles[0];
    final second = articles[1];
    final progressRepository = ReadingProgressRepository();

    await tester.tap(find.text(first.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);

    final firstList = _detailList(tester);
    firstList.controller!.jumpTo(300);
    await tester.pumpAndSettle();
    await _waitForegroundSeconds(tester, seconds: 2);
    final firstSaved = await progressRepository.find(first.id);
    expect(firstSaved, isNotNull);
    expect(firstSaved!.scrollOffset, greaterThan(0));
    await _capture(binding, 'progress-scrolled');

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListPage), findsOneWidget);

    await tester.tap(find.text(first.title).first);
    await tester.pumpAndSettle();
    final restored = _detailList(tester).controller!.offset;
    expect(restored, closeTo(firstSaved.scrollOffset, 24));
    await _capture(binding, 'progress-restored');

    await tester.tap(find.text('下一篇'));
    await tester.pumpAndSettle();
    expect(find.text(second.title), findsWidgets);
    final secondList = _detailList(tester);
    expect(secondList.controller!.offset, 0);

    secondList.controller!.jumpTo(120);
    await tester.pumpAndSettle();
    final secondSaved = await progressRepository.find(second.id);
    expect(secondSaved, isNotNull);
    expect(secondSaved!.scrollOffset, greaterThan(0));
    await _capture(binding, 'progress-independent');

    await tester.tap(find.text('上一篇'));
    await tester.pumpAndSettle();
    expect(
      _detailList(tester).controller!.offset,
      closeTo(firstSaved.scrollOffset, 24),
    );

    final bottomList = _detailList(tester);
    bottomList.controller!.jumpTo(bottomList.controller!.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final completed = await progressRepository.find(first.id);
    expect(completed!.isCompleted, isTrue);
    expect(find.text('已读'), findsOneWidget);
    await _capture(binding, 'progress-completed');

    final beforeSeconds = completed.totalReadSeconds;
    await _waitForegroundSeconds(tester, seconds: 2);
    final afterSeconds = (await progressRepository.find(first.id))!.totalReadSeconds;
    expect(afterSeconds, greaterThan(beforeSeconds));
    await _capture(binding, 'progress-duration');
  });
}

ListView _detailList(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(ArticleDetailPage),
    matching: find.byType(ListView),
  );
  return tester.widget<ListView>(finder.first);
}

Future<void> _waitForegroundSeconds(WidgetTester tester, {required int seconds}) async {
  await tester.runAsync(
    () => Future<void>.delayed(Duration(seconds: seconds)),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(
  IntegrationTestWidgetsFlutterBinding binding,
  String name,
) async {
  final bytes = await binding.takeScreenshot(name);
  var directory = Directory('${Directory.current.path}/temp/screenshots');
  if (!directory.path.startsWith('/Users/')) {
    directory = Directory('${Directory.systemTemp.path}/screenshots');
  }
  if (!directory.existsSync()) {
    directory.createSync(recursive: true);
  }
  final path = '${directory.path}/$name.png';
  await File(path).writeAsBytes(bytes, flush: true);
  debugPrint('SCREENSHOT_PATH $name $path');
  await Future<void>.delayed(const Duration(milliseconds: 1200));
}
