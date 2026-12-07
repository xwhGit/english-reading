import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../data/local/daos/config_dao.dart';
import 'analytics_events.dart';
import 'analytics_models.dart';
import 'analytics_service.dart';
import 'session_tracker.dart';

/// 业务埋点统一入口：补全公共参数后异步入队，任何 IO 异常都不影响业务。
class AnalyticsTracker {
  AnalyticsTracker({
    AnalyticsStore? store,
    SessionTracker? session,
    ConfigDao? config,
    Uuid? uuid,
  })  : _store = store ?? AnalyticsService(),
        _session = session ?? SessionTracker(),
        _config = config ?? ConfigDao(),
        _uuid = uuid ?? const Uuid();

  final AnalyticsStore _store;
  final SessionTracker _session;
  final ConfigDao _config;
  final Uuid _uuid;

  String? _deviceId;
  String? _userId;

  static const String _deviceIdKey = 'analytics_device_id';

  String get sessionId => _session.currentId;

  String? get userId => _userId;

  Future<String> resolveDeviceId() => _resolveDeviceId();

  void setUserId(String? userId) => _userId = userId;

  Future<void> track(
    String eventName, {
    Map<String, dynamic> params = const <String, dynamic>{},
    String? eventId,
  }) async {
    try {
      final deviceId = await _resolveDeviceId();
      final common = <String, dynamic>{
        AnalyticsParams.deviceId: deviceId,
        AnalyticsParams.userId: _userId ?? 'anonymous',
        AnalyticsParams.sessionId:
            _session.currentId.isEmpty ? 'bootstrapping' : _session.currentId,
        AnalyticsParams.appVersion: AppConstants.appVersion,
        AnalyticsParams.platform: platform,
        AnalyticsParams.ts: DateTime.now().toIso8601String(),
      };
      await _store.insert(
        AnalyticsEvent(
          eventId: eventId ?? _uuid.v4(),
          eventName: eventName,
          params: <String, dynamic>{...common, ...params},
        ),
      );
    } catch (_) {
      // 埋点失败绝不阻断业务链路。
    }
  }

  Future<String> _resolveDeviceId() async {
    final cached = _deviceId;
    if (cached != null) return cached;
    var stored = await _config.get(_deviceIdKey);
    if (stored == null || stored.isEmpty) {
      stored = _uuid.v4();
      await _config.set(_deviceIdKey, stored);
    }
    _deviceId = stored;
    return stored;
  }

  static String get platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => defaultTargetPlatform.name,
    };
  }
}
