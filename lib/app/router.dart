import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../analytics/analytics_lifecycle.dart';
import '../features/article/presentation/article_detail_page.dart';
import '../features/article/presentation/article_list_page.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/debug/presentation/analytics_debug_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/vocabulary/presentation/vocabulary_page.dart';
import '../shared/animations/page_transitions.dart';
import '../shared/widgets/app_tab_bar.dart';

final _shellKey = GlobalKey<StatefulNavigationShellState>();
final _homeKey = GlobalKey<NavigatorState>();
final _articlesKey = GlobalKey<NavigatorState>();
final _vocabularyKey = GlobalKey<NavigatorState>();
final _settingsKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final revision = ref.read(authRevisionProvider);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: revision,
    observers: [ref.read(analyticsRouteObserverProvider)],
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
        path: '/analytics-debug',
        builder: (context, state) => const AnalyticsDebugPage(),
      ),
      StatefulShellRoute.indexedStack(
        key: _shellKey,
        builder: (context, state, navigationShell) {
          return Scaffold(
            body: navigationShell,
            bottomNavigationBar: AppTabBar(
              selectedIndex: navigationShell.currentIndex,
              onTap: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
            ),
          );
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeKey,
            initialLocation: '/home',
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _articlesKey,
            initialLocation: '/articles',
            routes: [
              GoRoute(
                path: '/articles',
                builder: (context, state) => const ArticleListPage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, state) {
                      final router = GoRouter.of(context);
                      return GestureBackPage<void>(
                        child: ArticleDetailPage(
                          articleId: state.pathParameters['id'] ?? '',
                          sourceOffset: int.tryParse(
                            state.uri.queryParameters['sourceOffset'] ?? '',
                          ),
                        ),
                        onGestureBack: () => router.go('/articles'),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _vocabularyKey,
            initialLocation: '/vocabulary',
            routes: [
              GoRoute(
                path: '/vocabulary',
                builder: (context, state) => const VocabularyPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _settingsKey,
            initialLocation: '/settings',
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
