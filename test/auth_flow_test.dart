import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:english_reading/app/app.dart';
import 'package:english_reading/data/local/daos/config_dao.dart';
import 'package:english_reading/data/models/user.dart';
import 'package:english_reading/data/repositories/auth_repository.dart';
import 'package:english_reading/features/auth/presentation/auth_controller.dart';
import 'package:english_reading/features/auth/presentation/login_page.dart';
import 'package:english_reading/features/settings/presentation/settings_page.dart';

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(ConfigDao());

  final Map<String, String> _accounts = {
    'reader@example.com': '123456',
    'demo@example.com': '123456',
  };
  User? _current;

  @override
  Future<User?> login(String username, String password) async {
    if (_accounts[username] != password) return null;
    _current = User(id: 'fake-$username', username: username, token: 'fake-token');
    return _current;
  }

  @override
  Future<User> register(String username, String password) async {
    if (username.isEmpty) throw const AuthException('账号不能为空');
    if (password.length < 6) throw const AuthException('密码至少 6 位');
    if (_accounts.containsKey(username)) throw const AuthException('账号已存在');
    _accounts[username] = password;
    _current = User(id: 'fake-$username', username: username, token: 'fake-token');
    return _current!;
  }

  @override
  Future<User?> currentUser() async => _current;

  @override
  Future<void> logout() async => _current = null;
}

Widget buildApp(AuthRepository repository) {
  return ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
    child: const EnglishReadingApp(),
  );
}

void main() {
  testWidgets('错误密码停留在登录页并给出提示', (tester) async {
    await tester.pumpWidget(buildApp(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'reader@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong-password');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('账号或密码不正确'), findsOneWidget);
  });

  testWidgets('正确账号密码登录后进入首页并展示用户信息', (tester) async {
    await tester.pumpWidget(buildApp(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsNothing);
    expect(find.textContaining('欢迎，reader@example.com'), findsOneWidget);
  });

  testWidgets('注册成功后自动登录并进入首页', (tester) async {
    await tester.pumpWidget(buildApp(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('没有账号？立即注册'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'new@example.com');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.enterText(find.byType(TextField).at(2), '123456');
    await tester.ensureVisible(find.text('注册并登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('注册并登录'));
    await tester.pumpAndSettle();

    expect(find.textContaining('欢迎，new@example.com'), findsOneWidget);
  });

  testWidgets('重复账号注册给出明确提示', (tester) async {
    await tester.pumpWidget(buildApp(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('没有账号？立即注册'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'demo@example.com');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.enterText(find.byType(TextField).at(2), '123456');
    await tester.ensureVisible(find.text('注册并登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('注册并登录'));
    await tester.pumpAndSettle();

    expect(find.text('账号已存在'), findsOneWidget);
  });

  testWidgets('退出登录后回到登录页', (tester) async {
    await tester.pumpWidget(buildApp(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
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
  });
}
