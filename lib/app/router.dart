import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/article/presentation/article_detail_page.dart';
import '../features/article/presentation/article_list_page.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/vocabulary/presentation/vocabulary_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final revision = ref.read(authRevisionProvider);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: revision,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isAuthRoute = location == '/login' || location == '/register';
      final isAuthenticated = ref.read(authProvider).isAuthenticated;
      if (!isAuthenticated && !isAuthRoute) return '/login';
      if (isAuthenticated && isAuthRoute) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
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
          sourceOffset: int.tryParse(
            state.uri.queryParameters['sourceOffset'] ?? '',
          ),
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
});
