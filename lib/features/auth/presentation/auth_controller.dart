import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/user.dart';
import '../../../data/repositories/auth_repository.dart';

enum AuthStatus { authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final User? user;

  const AuthState({required this.status, this.user});

  bool get isAuthenticated => status == AuthStatus.authenticated;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository());

/// 启动时由 main() 注入已恢复的本地会话，避免路由闪一下登录页。
final initialUserProvider = Provider<User?>((ref) => null);

/// 供 GoRouter.refreshListenable 使用：登录态变化时刷新路由重定向。
final authRevisionProvider = Provider<ValueNotifier<int>>((ref) {
  final notifier = ValueNotifier<int>(0);
  ref.onDispose(notifier.dispose);
  return notifier;
});

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final user = ref.watch(initialUserProvider);
    return AuthState(
      status: user == null ? AuthStatus.unauthenticated : AuthStatus.authenticated,
      user: user,
    );
  }

  Future<User?> login(String username, String password) async {
    final user = await _repository.login(username, password);
    if (user != null) _setAuthenticated(user);
    return user;
  }

  Future<User> register(String username, String password) async {
    final user = await _repository.register(username, password);
    _setAuthenticated(user);
    return user;
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
    _bumpRevision();
  }

  void _setAuthenticated(User user) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
    _bumpRevision();
  }

  void _bumpRevision() => ref.read(authRevisionProvider).value++;
}
