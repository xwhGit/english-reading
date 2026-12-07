import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/auth_controller.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('当前账号'),
            subtitle: Text(user?.username ?? '未登录'),
          ),
          const ListTile(
            leading: Icon(Icons.palette),
            title: Text('主题'),
            subtitle: Text('浅色 / 深色 / 护眼'),
          ),
          const ListTile(
            leading: Icon(Icons.text_fields),
            title: Text('正文字号'),
            subtitle: Text('阅读页可调'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.arrow_back),
            title: const Text('返回首页'),
            onTap: () => context.go('/home'),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('退出登录'),
            onTap: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}
