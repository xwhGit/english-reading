import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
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
        ],
      ),
    );
  }
}
