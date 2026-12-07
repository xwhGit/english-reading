import 'package:go_router/go_router.dart';

import '../features/article/presentation/article_detail_page.dart';
import '../features/article/presentation/article_list_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/vocabulary/presentation/vocabulary_page.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: '/articles',
        builder: (context, state) => const ArticleListPage(),
      ),
      GoRoute(
        path: '/articles/:id',
        builder: (context, state) => ArticleDetailPage(
          articleId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/vocabulary',
        builder: (context, state) => const VocabularyPage(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
    ],
  );
}
