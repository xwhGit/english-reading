import 'dart:convert';

import '../../core/constants.dart';
import '../local/daos/config_dao.dart';
import '../models/user.dart';

/// 鉴权失败的可展示原因，供注册页给出明确提示。
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// 本地 Mock 鉴权：账号校验 + Token 签发 + 持久化（SQLite app_config 表）。
class AuthRepository {
  static const Map<String, String> _mockAccounts = {
    'reader@example.com': '123456',
    'demo@example.com': '123456',
  };

  final ConfigDao _config;

  AuthRepository([ConfigDao? config]) : _config = config ?? ConfigDao();

  Future<Map<String, String>> _loadAccounts() async {
    final raw = await _config.get(AppConstants.mockAccountsKey);
    if (raw == null || raw.isEmpty) return Map<String, String>.from(_mockAccounts);
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((key, value) => MapEntry(key, value as String));
    } catch (_) {
      return Map<String, String>.from(_mockAccounts);
    }
  }

  Future<User> _createSession(String username) async {
    final user = User(
      id: 'mock-${username.hashCode}',
      username: username,
      token: 'mock-token-${DateTime.now().microsecondsSinceEpoch}',
    );
    await _config.set(AppConstants.authTokenKey, user.token);
    await _config.set(AppConstants.authUsernameKey, username);
    return user;
  }

  /// 账号密码登录，失败返回 null。
  Future<User?> login(String username, String password) async {
    final accounts = await _loadAccounts();
    final expected = accounts[username.trim()];
    if (expected == null || expected != password) return null;
    return _createSession(username.trim());
  }

  /// 注册新账号并签发 Token；账号重复或格式不合法时抛出 [AuthException]。
  Future<User> register(String username, String password) async {
    final account = username.trim();
    if (account.isEmpty) throw const AuthException('账号不能为空');
    if (password.length < 6) throw const AuthException('密码至少 6 位');

    final accounts = await _loadAccounts();
    if (accounts.containsKey(account)) throw const AuthException('账号已存在');
    accounts[account] = password;
    await _config.set(AppConstants.mockAccountsKey, jsonEncode(accounts));
    return _createSession(account);
  }

  /// 从本地恢复登录态：Token 存在即视为已登录。
  Future<User?> currentUser() async {
    final token = await _config.get(AppConstants.authTokenKey);
    if (token == null || token.isEmpty) return null;
    final username = await _config.get(AppConstants.authUsernameKey);
    final account = (username == null || username.isEmpty)
        ? _mockAccounts.keys.first
        : username;
    return User(
      id: 'mock-${account.hashCode}',
      username: account,
      token: token,
    );
  }

  Future<bool> isLoggedIn() async => await currentUser() != null;

  Future<void> logout() async {
    await _config.remove(AppConstants.authTokenKey);
    await _config.remove(AppConstants.authUsernameKey);
  }
}
