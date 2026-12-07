import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// 发丝线下划线输入框：聚焦线生长、错误抖动，见 design.md 5.1。
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
    this.hasError = false,
    this.onSubmitted,
    this.onChanged,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final bool hasError;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField>
    with SingleTickerProviderStateMixin {
  final FocusNode _focus = FocusNode();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.component,
  );
  bool _hadError = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant AuthTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasError && !_hadError) {
      _shake.forward(from: 0);
    }
    _hadError = widget.hasError;
  }

  @override
  void dispose() {
    _focus.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    InputBorder border = UnderlineInputBorder(
      borderSide: BorderSide(
        color: AppPalette.paper.withValues(alpha: 0.22),
      ),
    );
    if (_focus.hasFocus && !widget.hasError) {
      border = const UnderlineInputBorder(
        borderSide: BorderSide(color: AppPalette.signal, width: 2),
      );
    }
    if (widget.hasError) {
      border = const UnderlineInputBorder(
        borderSide: BorderSide(color: AppPalette.error, width: 1.5),
      );
    }

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final progress = _shake.value;
        final dx = 7 * (1 - progress) * math.sin(progress * math.pi * 4);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        obscureText: widget.obscureText,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        cursorColor: AppPalette.signal,
        style: const TextStyle(
          color: AppPalette.paper,
          fontSize: 16,
          letterSpacing: 0.2,
        ),
        decoration: InputDecoration(
          labelText: widget.label,
          labelStyle: TextStyle(
            color: widget.hasError ? AppPalette.error : AppPalette.graphite,
          ),
          floatingLabelStyle: TextStyle(
            color: _focus.hasFocus ? AppPalette.signal : AppPalette.graphite,
          ),
          prefixIcon: Icon(
            widget.icon,
            color: widget.hasError ? AppPalette.error : AppPalette.graphite,
            size: 20,
          ),
          filled: true,
          fillColor: AppPalette.paper.withValues(alpha: 0.04),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
          enabledBorder: border,
          focusedBorder: border,
          border: border,
        ),
      ),
    );
  }
}
