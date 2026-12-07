import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// 生词本：查看、删除词条目，并跳回原文出处。
class VocabularyPage extends StatelessWidget {
  const VocabularyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('生词本'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: ListView.builder(
        itemCount: 5,
        itemBuilder: (context, index) => ListTile(
          leading: const CircleAvatar(child: Icon(Icons.translate)),
          title: Text('word ${index + 1}'),
          subtitle: const Text('释义 · 来自文章出处'),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {},
          ),
          onTap: () => context.go('/articles/seed-1'),
        ),
      ),
    );
  }
}
