import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// 主壳页面，后续接入底部导航与最近阅读模块。
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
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
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.teal),
              child: Text('英语阅读学习', style: TextStyle(color: Colors.white, fontSize: 22)),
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
