import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';

/// 共享元素转场与手势返回的页面过渡集合。
class PageTransitions {
  static const Duration duration = Duration(milliseconds: 320);
  static const double gestureBackCompletionThreshold = 0.45;
  static const double gestureBackMinFlingVelocity = 600;
  static const double gestureBackEdgeWidth = 48;

  /// 列表卡片 -> 详情使用 Hero 共享元素，由两端相同 tag 触发。
  static Widget sharedElement(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: AppMotion.standard),
      child: child,
    );
  }

  /// iOS 风格右滑返回：手势跟手、中途取消可回弹。
  static Widget gestureBack(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: AppMotion.standard)),
      child: child,
    );
  }
}

/// 详情页使用的页面：进入时有限滑动淡入，退出时支持右滑跟手返回。
///
/// 正常返回由 [onGestureBack] 决定（go_router 场景下走 `go('/articles')`），
/// 未传入时用 Navigator.pop，便于独立组件测试。
class GestureBackPage<T> extends Page<T> {
  const GestureBackPage({
    required this.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    this.onGestureBack,
    this.maintainState = true,
  });

  final Widget child;
  final VoidCallback? onGestureBack;
  final bool maintainState;

  @override
  Route<T> createRoute(BuildContext context) => _GestureBackPageRoute<T>(page: this);
}

class _GestureBackPageRoute<T> extends PageRoute<T> {
  _GestureBackPageRoute({required GestureBackPage<T> page})
    : super(settings: page);

  /// 从 settings 动态读取，go_router 更新同一路由的 articleId 时页面内容会同步刷新。
  GestureBackPage<T> get page => settings as GestureBackPage<T>;

  AnimationController? get gestureController => controller;

  @override
  Duration get transitionDuration => AppMotion.exit;

  @override
  bool get opaque => true;

  @override
  bool get maintainState => page.maintainState;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: page.child,
    );
  }

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _GestureBackTransition<T>(
      route: this,
      animation: animation,
      onGestureBack: page.onGestureBack,
      child: child,
    );
  }
}

/// 把路由动画与右滑手势接到同一个 SlideTransition 上。
///
/// 手势期间使用线性插值跟手，松手后按 [AppMotion.component] 回弹或按
/// [AppMotion.exit] 完成返回；两条路径都是有限时长，`pumpAndSettle` 可收敛。
class _GestureBackTransition<T> extends StatefulWidget {
  const _GestureBackTransition({
    super.key,
    required this.route,
    required this.animation,
    required this.child,
    this.onGestureBack,
  });

  final _GestureBackPageRoute<T> route;
  final Animation<double> animation;
  final Widget child;
  final VoidCallback? onGestureBack;

  @override
  State<_GestureBackTransition<T>> createState() => _GestureBackTransitionState<T>();
}

class _GestureBackTransitionState<T> extends State<_GestureBackTransition<T>> {
  static final Tween<Offset> _slideTween = Tween<Offset>(
    begin: Offset(1, 0),
    end: Offset.zero,
  );

  late final ValueListenable<bool> _gestureNotifier;
  late final Animation<Offset> _linearPosition;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _curvedPosition;
  _GestureBackController? _dragController;
  double? _pointerDownDx;

  @override
  void initState() {
    super.initState();
    final navigator = widget.route.navigator!;
    _gestureNotifier = navigator.userGestureInProgressNotifier;
    _linearPosition = widget.animation.drive(_slideTween);
    _curve = CurvedAnimation(
      parent: widget.animation,
      curve: AppMotion.standard,
      reverseCurve: Curves.easeInCubic,
    );
    _curvedPosition = _curve.drive(_slideTween);
  }

  @override
  void dispose() {
    _dragController?.dispose();
    _curve.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    if (_dragController != null) return;
    if (widget.onGestureBack == null && !widget.route.popGestureEnabled) return;
    final navigator = widget.route.navigator;
    final controller = widget.route.gestureController;
    if (navigator == null || controller == null) return;
    final startDx = _pointerDownDx ?? details.globalPosition.dx;
    final isEdge = Directionality.of(context) == TextDirection.rtl
        ? startDx >=
            MediaQuery.sizeOf(context).width - PageTransitions.gestureBackEdgeWidth
        : startDx <= PageTransitions.gestureBackEdgeWidth;
    if (!isEdge) return;

    _dragController = _GestureBackController(
      navigator: navigator,
      controller: controller,
      isCurrent: () => widget.route.isCurrent,
      onGestureBack: widget.onGestureBack,
    );

    // DragStartDetails 报告的是越过手势阈值时的位置，先把这段位移补上，
    // 保证第一次 moveBy 也能看到页面跟手。
    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
    if (width > 0) {
      var initialDelta = (details.globalPosition.dx - startDx) / width;
      if (Directionality.of(context) == TextDirection.rtl) {
        initialDelta = -initialDelta;
      }
      _dragController!.update(initialDelta);
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final controller = _dragController;
    if (controller == null) return;
    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
    if (width <= 0) return;
    var logicalDelta = (details.primaryDelta ?? 0) / width;
    if (Directionality.of(context) == TextDirection.rtl) logicalDelta = -logicalDelta;
    controller.update(logicalDelta);
  }

  void _handleDragEnd(DragEndDetails details) {
    final controller = _dragController;
    if (controller == null) return;
    _dragController = null;
    _pointerDownDx = null;
    var velocity = details.primaryVelocity ?? 0;
    if (Directionality.of(context) == TextDirection.rtl) velocity = -velocity;
    controller.end(velocity, isCurrent: widget.route.isCurrent);
  }

  void _handleDragCancel() {
    final controller = _dragController;
    if (controller == null) return;
    _dragController = null;
    _pointerDownDx = null;
    controller.end(0, isCurrent: widget.route.isCurrent);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _gestureNotifier,
      builder: (context, inGesture, _) {
        return SlideTransition(
          key: const ValueKey<String>('gesture-back-slide'),
          position: inGesture ? _linearPosition : _curvedPosition,
          textDirection: Directionality.of(context),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) => _pointerDownDx = event.position.dx,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _handleDragStart,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              onHorizontalDragCancel: _handleDragCancel,
              child: widget.child,
            ),
          ),
        );
      },
    );
  }
}

class _GestureBackController {
  _GestureBackController({
    required this.navigator,
    required this.controller,
    required this.isCurrent,
    required this.onGestureBack,
  }) {
    navigator.didStartUserGesture();
  }

  final NavigatorState navigator;
  final AnimationController controller;
  final bool Function() isCurrent;
  final VoidCallback? onGestureBack;
  bool _stopped = false;

  void update(double logicalDelta) {
    final next = (controller.value - logicalDelta).clamp(0.0, 1.0).toDouble();
    controller.value = next;
  }

  void end(double velocity, {required bool isCurrent}) {
    final completedByVelocity =
        velocity > PageTransitions.gestureBackMinFlingVelocity;
    final completedByDistance =
        velocity.abs() <= PageTransitions.gestureBackMinFlingVelocity &&
        controller.value <= 1 - PageTransitions.gestureBackCompletionThreshold;
    final shouldPop = completedByVelocity || completedByDistance;

    _stopGesture();
    if (!shouldPop) {
      controller.animateTo(1, duration: AppMotion.component, curve: AppMotion.standard);
      return;
    }

    if (onGestureBack != null) {
      controller
          .animateTo(
            0,
            duration: AppMotion.exit,
            curve: Curves.easeInCubic,
          )
          .whenComplete(() => onGestureBack!());
    } else if (isCurrent) {
      navigator.pop();
    }
  }

  void _stopGesture() {
    if (_stopped) return;
    _stopped = true;
    navigator.didStopUserGesture();
  }

  void dispose() => _stopGesture();
}
