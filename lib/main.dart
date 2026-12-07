import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'data/repositories/article_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/reader_settings_repository.dart';
import 'data/repositories/repository_providers.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/settings/presentation/reader_settings_controller.dart';

/// [overrides] 供集成测试注入短计时等测试专用依赖，生产启动无需传参。
Future<void> main({Iterable<Object> overrides = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final authRepository = AuthRepository();
  final restoredUser = await authRepository.currentUser();

  final articleRepository = ArticleRepository();
  await articleRepository.seedIfEmpty();

  final settingsRepository = ReaderSettingsRepository();
  final readerSettings = await settingsRepository.load();

  final scopeOverrides = <Object>[
    authRepositoryProvider.overrideWithValue(authRepository),
    initialUserProvider.overrideWithValue(restoredUser),
    articleRepositoryProvider.overrideWithValue(articleRepository),
    readerSettingsRepositoryProvider.overrideWithValue(settingsRepository),
    readerSettingsProvider.overrideWith(
      () => ReaderSettingsController(readerSettings),
    ),
    ...overrides,
  ];

  runApp(
    ProviderScope(
      overrides: scopeOverrides.cast(),
      child: const EnglishReadingApp(),
    ),
  );
}
