import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/core/constants.dart';
import 'package:english_reading/data/local/daos/config_dao.dart';
import 'package:english_reading/data/local/database.dart';
import 'package:english_reading/features/article/presentation/article_detail_controller.dart';
import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/main.dart' as app;
import 'package:english_reading/shared/widgets/signal_button.dart';

/// 默认不截图；需要排查 UI 时加 `--dart-define=INTEGRATION_SCREENSHOTS=true`。
bool get screenshotsEnabled =>
    bool.fromEnvironment('INTEGRATION_SCREENSHOTS', defaultValue: false);

/// 阅读时长落库间隔从生产的 1 秒缩短到 100 毫秒，
/// 这样进度用例不必为了累计时长等真实的两秒。
final List<Object> integrationTestOverrides = [
  readingTickIntervalProvider.overrideWithValue(const Duration(milliseconds: 100)),
];

Future<void> resetIntegrationState() async {
  final db = await AppDatabase().database;
  await db.delete('reading_progress');
  await db.delete('vocabulary');
  final config = ConfigDao();
  for (final key in <String>[
    AppConstants.authTokenKey,
    AppConstants.authUsernameKey,
    AppConstants.mockAccountsKey,
    AppConstants.themeModeKey,
    AppConstants.fontSizeKey,
    AppConstants.lineSpacingKey,
  ]) {
    await config.remove(key);
  }
}

Future<void> startApp(WidgetTester tester) async {
  await resetIntegrationState();
  await app.main(overrides: integrationTestOverrides);
  await tester.pumpAndSettle();
}

Future<void> signInIfNeeded(WidgetTester tester) async {
  if (find.byType(LoginPage).evaluate().isEmpty) return;
  await tester.enterText(find.byType(TextField).at(0), 'reader@example.com');
  await tester.enterText(find.byType(TextField).at(1), '123456');
  await tester.tap(find.byType(SignalButton));
  await tester.pumpAndSettle();
}

/// 条件轮询替代固定 sleep：条件满足即返回，避免无谓等待。
/// 条件中可做真实数据库读取，runAsync 让原生平台回调有机会完成。
Future<void> waitUntil(
  WidgetTester tester,
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  String description = 'condition',
}) async {
  final stopwatch = Stopwatch()..start();
  while (true) {
    if (await tester.runAsync(condition) ?? false) return;
    if (stopwatch.elapsed >= timeout) {
      throw TestFailure(
        '等待 $description 超时（${stopwatch.elapsed.inMilliseconds}ms）',
      );
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> capture(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  if (!screenshotsEnabled) return;
  final bytes = await binding.takeScreenshot(name);
  final directory = Directory(
    '${Directory.systemTemp.path}/english-reading-screenshots',
  );
  if (!directory.existsSync()) {
    directory.createSync(recursive: true);
  }
  final path = '${directory.path}/$name.png';
  await File(path).writeAsBytes(bytes);
  debugPrint('SCREENSHOT_PATH $name $path');
}

/// 截图直接落到仓库 temp/screenshots，文件名带平台前缀，便于评测交付。
Future<void> capturePlatform(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  final prefix = Platform.isAndroid ? 'android' : 'ios';
  final bytes = await binding.takeScreenshot(name);
  // 集成测试结束后设备侧应用数据会被回收，截图通过日志回传宿主脚本落盘。
  debugPrint('SCREENSHOT_PATH $prefix-$name (in-memory)');
  debugPrintSynchronously(
    'SCREENSHOT_B64|$prefix-$name|${base64.encode(bytes)}',
  );
}

/// 计算正文中某个单词的屏幕中心，用于模拟真实长按。
Offset centerOfWord(WidgetTester tester, Finder paragraphFinder, String word) {
  final RenderParagraph paragraph =
      tester.renderObject<RenderParagraph>(paragraphFinder);
  final text = paragraph.text.toPlainText();
  final start = text.indexOf(word);
  if (start < 0) {
    throw TestFailure('正文段落中找不到单词：$word');
  }
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + word.length),
  );
  if (boxes.isEmpty) {
    throw TestFailure('无法计算单词屏幕位置：$word');
  }
  final box = boxes.first;
  return paragraph.localToGlobal(
    Offset((box.left + box.right) / 2, (box.top + box.bottom) / 2),
  );
}
