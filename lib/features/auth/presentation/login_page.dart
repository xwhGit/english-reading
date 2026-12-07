import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_palette.dart';
import '../../../shared/widgets/auth_message.dart';
import '../../../shared/widgets/auth_shell.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/signal_button.dart';
import 'auth_controller.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _usernameController = TextEditingController(text: 'reader@example.com');
  final _passwordController = TextEditingController(text: '123456');
  bool _loading = false;
  bool _exiting = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final user = await ref.read(authProvider.notifier).login(
          _usernameController.text.trim(),
          _passwordController.text,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (user == null) {
      setState(() => _error = '账号或密码不正确');
      return;
    }
    setState(() => _exiting = true);
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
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
                    '欢迎回来',
                    style: TextStyle(
                      color: AppPalette.paper,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '登录以继续你的阅读',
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
                hasError: _error != null,
                textInputAction: TextInputAction.next,
              )
                  .animate()
                  .fadeIn(delay: 80.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 80.ms),
              const SizedBox(height: 20),
              AuthTextField(
                controller: _passwordController,
                label: '密码',
                icon: Icons.lock_outline,
                obscureText: true,
                hasError: _error != null,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _loading ? null : _submit(),
              )
                  .animate()
                  .fadeIn(delay: 140.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 140.ms),
              if (_error != null) ...[
                const SizedBox(height: 14),
                AuthMessage(text: _error!),
              ],
              const SizedBox(height: 20),
              SignalButton(
                label: '登录',
                loading: _loading,
                onPressed: _submit,
              )
                  .animate()
                  .fadeIn(delay: 220.ms, duration: AppMotion.entrance)
                  .slideY(begin: 0.08, duration: AppMotion.entrance, delay: 220.ms),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppPalette.paperDim,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => context.go('/register'),
                child: const Text('没有账号？立即注册'),
              ).animate().fadeIn(delay: 280.ms, duration: AppMotion.entrance),
              const SizedBox(height: 12),
              const Text(
                '演示账号：reader@example.com / 123456',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppPalette.graphite, fontSize: 11),
              ).animate().fadeIn(delay: 320.ms, duration: AppMotion.entrance),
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
    super.dispose();
  }
}
