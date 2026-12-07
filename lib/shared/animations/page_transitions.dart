import 'package:material_ui/material_ui.dart';

/// 共享元素转场与手势返回的页面过渡集合。
class PageTransitions {
  static const Duration duration = Duration(milliseconds: 320);

  /// 列表卡片 -> 详情使用 Hero 共享元素，由两端相同 tag 触发。
  static Widget sharedElement(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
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
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    );
  }
}
