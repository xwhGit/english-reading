import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../shared/widgets/auth_message.dart';
import '../../../shared/widgets/auth_shell.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/signal_button.dart';
import 'auth_controller.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  bool _exiting = false;
  int _strength = 0;
  String? _error;

  int _score(String value) {
    if (value.isEmpty) return 0;
    if (value.length < 8) return 1;
    if (value.length < 12) return 2;
    return 3;
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty) {
      setState(() => _error = '请输入账号');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _error = '两次输入的密码不一致');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).register(username, password);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _exiting = true;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Widget _strengthMeter() {
    return Row(
      children: List.generate(3, (index) {
        final active = index < _strength;
        return Expanded(
          child: AnimatedContainer(
            duration: AppMotion.component,
            height: 3,
            margin: EdgeInsets.only(right: index < 2 ? 6 : 0),
            color: active
                ? AppPalette.signal
                : AppPalette.paper.withValues(alpha: 0.16),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AuthShell(
      onBack: () => context.go('/login'),
      child: AnimatedOpacity(
        opacity: _exiting ? 0 : 1,
        duration: AppMotion.exit,
        curve: AppMotion.standard,
        onEnd: () {
          if (_exiting && mounted) context.go('/home');
        },
        child: AnimatedSlide(
          offset: _exiting ? const Offset(-0.06, 0) : Offset.zero,
          duration: AppMotion.exit,
          curve: AppMotion.standard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '创建账号',
                    style: TextStyle(
                      color: AppPalette.paper,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '三步完成，开始你的阅读',
                    style: TextStyle(color: AppPalette.graphite, fontSize: 13),
                  ),
                ],
              )
                  .animate()
                  .fadeIn(duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance),
              const SizedBox(height: 20),
              AuthTextField(
                controller: _usernameController,
                label: '账号',
                icon: Icons.mail_outline,
                hasError: error != null && error.contains('账号'),
                textInputAction: TextInputAction.next,
              )
                  .animate()
                  .fadeIn(delay: 60.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 60.ms),
              const SizedBox(height: 20),
              AuthTextField(
                controller: _passwordController,
                label: '密码（至少 6 位）',
                icon: Icons.lock_outline,
                obscureText: true,
                hasError: error != null && error.contains('密码'),
                textInputAction: TextInputAction.next,
                onChanged: (value) => setState(() => _strength = _score(value)),
              )
                  .animate()
                  .fadeIn(delay: 120.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 120.ms),
              const SizedBox(height: 10),
              _strengthMeter()
                  .animate()
                  .fadeIn(delay: 160.ms, duration: AppMotion.entrance),
              const SizedBox(height: 16),
              AuthTextField(
                controller: _confirmController,
                label: '确认密码',
                icon: Icons.lock_outline,
                obscureText: true,
                hasError: error != null && error.contains('两次'),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _loading ? null : _submit(),
              )
                  .animate()
                  .fadeIn(delay: 180.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 180.ms),
              if (error != null) ...[
                const SizedBox(height: 14),
                AuthMessage(text: error),
              ],
              const SizedBox(height: 20),
              SignalButton(
                label: '注册并登录',
                loading: _loading,
                onPressed: _submit,
              )
                  .animate()
                  .fadeIn(delay: 240.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 240.ms),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppPalette.paperDim,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => context.go('/login'),
                child: const Text('已有账号？返回登录'),
              ).animate().fadeIn(delay: 300.ms, duration: AppMotion.entrance),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }
}
