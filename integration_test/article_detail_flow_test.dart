import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/data/models/reader_settings.dart';
import 'package:english_reading/data/repositories/article_repository.dart';
import 'package:english_reading/features/article/presentation/article_detail_page.dart';
import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/features/settings/presentation/reader_settings_controller.dart';
import 'package:english_reading/main.dart' as app;
import 'package:english_reading/shared/widgets/signal_button.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('文章详情：正文加载、排版调整、主题切换与上下篇', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }

    if (find.byType(LoginPage).evaluate().isNotEmpty) {
      await tester.enterText(find.byType(TextField).at(0), 'reader@example.com');
      await tester.enterText(find.byType(TextField).at(1), '123456');
      await tester.tap(find.byType(SignalButton));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('开始阅读'));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);

    final repository = ArticleRepository();
    final articles = await repository.getArticles();
    expect(articles.isNotEmpty, isTrue);
    final current = articles.first;
    final firstParagraph = current.content.split('\n\n').first.trim();
    final nextIndex = articles.indexWhere((article) => article.id == current.id) + 1;

    await tester.tap(find.text(current.title).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    expect(find.textContaining(firstParagraph.substring(0, 24)), findsWidgets);
    await _capture(binding, 'detail-loaded');

    TextStyle bodyStyle() {
      final finder = find.ancestor(
        of: find.text(firstParagraph),
        matching: find.byType(AnimatedDefaultTextStyle),
      );
      return tester.widget<AnimatedDefaultTextStyle>(finder.first).style;
    }

    final beforeFontSize = bodyStyle().fontSize;
    final beforeLineHeight = bodyStyle().height;
    await tester.tap(find.text('A+'));
    await tester.tap(find.text('+'));
    await tester.pumpAndSettle();
    expect(bodyStyle().fontSize, closeTo(beforeFontSize! + 2, 1e-9));
    expect(bodyStyle().height, closeTo(beforeLineHeight! + 0.1, 1e-9));
    await _capture(binding, 'detail-typography');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ArticleDetailPage)),
    );
    final beforeTheme = container.read(readerSettingsProvider).theme;
    await tester.tap(find.text(_themeLabel(beforeTheme)));
    await tester.pumpAndSettle();
    expect(container.read(readerSettingsProvider).theme, isNot(beforeTheme));
    await _capture(binding, 'detail-theme');

    if (nextIndex < articles.length) {
      await tester.tap(find.text('下一篇'));
      await tester.pumpAndSettle();
      expect(find.text(articles[nextIndex].title), findsWidgets);
      await _capture(binding, 'detail-next');

      await tester.tap(find.text('上一篇'));
      await tester.pumpAndSettle();
      expect(find.text(current.title), findsWidgets);
    }
  });
}

String _themeLabel(ReaderTheme theme) {
  return switch (theme) {
    ReaderTheme.light => '浅色',
    ReaderTheme.dark => '夜间',
    ReaderTheme.eyeCare => '护眼',
  };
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
}
