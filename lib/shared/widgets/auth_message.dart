import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 鉴权反馈文案：前置色块 + 淡入位移，见 design.md 5.4。
class AuthMessage extends StatelessWidget {
  const AuthMessage({
    super.key,
    required this.text,
    this.isError = true,
  });

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppPalette.error : AppPalette.signal;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 5),
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 13, height: 1.4),
          ),
        ),
      ],
    )
        .animate()
        .fadeIn(duration: AppMotion.component)
        .slideY(begin: 0.08, duration: AppMotion.component);
  }
}
