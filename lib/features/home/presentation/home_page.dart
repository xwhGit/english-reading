import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/auth_controller.dart';

/// 主壳页面，展示当前登录用户并提供各功能入口。
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('英语阅读学习'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Colors.teal),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('英语阅读学习', style: TextStyle(color: Colors.white, fontSize: 22)),
                  const SizedBox(height: 12),
                  Text(
                    user?.username ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.article),
              title: const Text('文章列表'),
              onTap: () => context.go('/articles'),
            ),
            ListTile(
              leading: const Icon(Icons.bookmark),
              title: const Text('生词本'),
              onTap: () => context.go('/vocabulary'),
            ),
          ],
        ),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_stories, size: 96, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(user == null ? '' : '欢迎，${user.username}'),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.article),
              label: const Text('开始阅读'),
              onPressed: () => context.go('/articles'),
            ),
          ],
        ),
      ),
    );
  }
}
