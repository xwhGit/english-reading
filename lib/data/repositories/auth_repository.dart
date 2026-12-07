import '../../core/constants.dart';
import '../local/daos/config_dao.dart';
import '../models/user.dart';

/// 本地 Mock 鉴权：预置账号校验 + Token 持久化（SQLite app_config 表）。
class AuthRepository {
  static const Map<String, String> _mockAccounts = {
    'reader@example.com': '123456',
    'demo@example.com': '123456',
  };

  final ConfigDao _config;

  AuthRepository([ConfigDao? config]) : _config = config ?? ConfigDao();

  Future<User?> login(String username, String password) async {
    final expected = _mockAccounts[username];
    if (expected == null || expected != password) return null;

    final user = User(
      id: 'mock-${username.hashCode}',
      username: username,
      token: 'mock-token-${DateTime.now().millisecondsSinceEpoch}',
    );
    await _config.set(AppConstants.authTokenKey, user.token);
    return user;
  }

  Future<bool> isLoggedIn() async {
    final token = await _config.get(AppConstants.authTokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    await _config.remove(AppConstants.authTokenKey);
  }
}
