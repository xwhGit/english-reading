import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/features/settings/presentation/settings_page.dart';
import 'package:english_reading/main.dart' as app;
import 'package:english_reading/shared/widgets/signal_button.dart';

import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineAuthFlowTests();
}

void defineAuthFlowTests() {
  testWidgets('账号与登录全链路：错误密码、登录、注册、退出', (tester) async {
    await startApp(tester);
    expect(find.byType(LoginPage), findsOneWidget);

    // 错误密码：留在登录页并提示。
    await tester.enterText(find.byType(TextField).at(0), 'reader@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong-password');
    await tester.ensureVisible(find.byType(SignalButton));
    await tester.pumpAndSettle();
    tester.widget<SignalButton>(find.byType(SignalButton)).onPressed?.call();
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('账号或密码不正确'), findsOneWidget);

    // 正确密码：进入首页并展示用户信息。
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.ensureVisible(find.byType(SignalButton));
    await tester.pumpAndSettle();
    tester.widget<SignalButton>(find.byType(SignalButton)).onPressed?.call();
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsNothing);
    expect(find.textContaining('欢迎，reader@example.com'), findsOneWidget);

    // 退出登录：回到登录页。
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.settings),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(
        of: find.byType(SettingsPage),
        matching: find.byType(ListView),
      ),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);

    // 注册新账号：自动登录进入首页并展示新账号。
    final account = 'mobile-${DateTime.now().millisecondsSinceEpoch}@example.com';
    await tester.tap(find.text('没有账号？立即注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), account);
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.enterText(find.byType(TextField).at(2), '123456');
    await tester.ensureVisible(find.byType(SignalButton));
    await tester.pumpAndSettle();
    tester.widget<SignalButton>(find.byType(SignalButton)).onPressed?.call();
    await tester.pumpAndSettle();
    expect(find.textContaining('欢迎，$account'), findsOneWidget);

    // 重启式验证：登录态已落库，重新进入应用应直接到首页。
    await app.main(overrides: integrationTestOverrides);
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsNothing);
    expect(find.textContaining('欢迎，$account'), findsOneWidget);
  });
}
