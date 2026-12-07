import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// 会话切分：切后台超过阈值后回前台生成新 session_id。
class SessionTracker {
  SessionTracker({Uuid? uuid, Duration? timeout})
      : _uuid = uuid ?? const Uuid(),
        _timeout = timeout ?? const Duration(seconds: 30),
        sessionId = ValueNotifier<String>('');

  final Uuid _uuid;
  final Duration _timeout;
  DateTime? _backgroundAt;

  final ValueNotifier<String> sessionId;

  String get currentId => sessionId.value;

  /// 冷启动建立首个会话；重复调用安全。
  bool start() {
    if (sessionId.value.isNotEmpty) return false;
    _renew();
    return true;
  }

  void paused() => _backgroundAt = DateTime.now();

  /// 返回 true 表示后台停留超过阈值，已切出新会话。
  bool resumed() {
    final backgroundAt = _backgroundAt;
    _backgroundAt = null;
    if (backgroundAt == null) return false;
    if (DateTime.now().difference(backgroundAt) <= _timeout) return false;
    _renew();
    return true;
  }

  void _renew() => sessionId.value = _uuid.v4();

  void dispose() => sessionId.dispose();
}
