import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics_events.dart';
import 'analytics_providers.dart';

/// 路由曝光观察器：每次 push 记录 page_view。
class AnalyticsRouteObserver extends NavigatorObserver {
  AnalyticsRouteObserver(this._track);

  final void Function(String route, String? previousRoute) _track;
  String? _previous;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name ?? 'unknown';
    _track(name, _previous);
    _previous = name;
  }
}

final analyticsRouteObserverProvider = Provider<AnalyticsRouteObserver>((ref) {
  return AnalyticsRouteObserver((route, previous) {
    unawaited(
      ref.read(analyticsTrackerProvider).track(
            AnalyticsEvents.pageView,
            params: {
              AnalyticsParams.route: route,
              AnalyticsParams.previousRoute: previous ?? '',
            },
          ),
    );
  });
});

/// 挂载在 MaterialApp 外层：冷启动/回前台补报、会话切分与 app_open。
class AnalyticsLifecycle extends ConsumerStatefulWidget {
  const AnalyticsLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AnalyticsLifecycle> createState() => _AnalyticsLifecycleState();
}

class _AnalyticsLifecycleState extends ConsumerState<AnalyticsLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (ref.read(analyticsSessionProvider).start()) {
      unawaited(
        ref.read(analyticsTrackerProvider).track(
              AnalyticsEvents.appOpen,
              params: {AnalyticsParams.reason: 'cold_start'},
            ),
      );
    }
    unawaited(_flush());
  }

  Future<void> _flush() => ref.read(analyticsUploaderProvider).flush();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        ref.read(analyticsSessionProvider).paused();
      case AppLifecycleState.resumed:
        if (ref.read(analyticsSessionProvider).resumed()) {
          unawaited(
            ref.read(analyticsTrackerProvider).track(
                  AnalyticsEvents.appOpen,
                  params: {AnalyticsParams.reason: 'resume'},
                ),
          );
        }
        unawaited(_flush());
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
