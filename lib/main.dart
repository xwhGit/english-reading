import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'data/repositories/article_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/reader_settings_repository.dart';
import 'data/repositories/repository_providers.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/settings/presentation/reader_settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final authRepository = AuthRepository();
  final restoredUser = await authRepository.currentUser();

  final articleRepository = ArticleRepository();
  await articleRepository.seedIfEmpty();

  final settingsRepository = ReaderSettingsRepository();
  final readerSettings = await settingsRepository.load();

  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        initialUserProvider.overrideWithValue(restoredUser),
        articleRepositoryProvider.overrideWithValue(articleRepository),
        readerSettingsRepositoryProvider.overrideWithValue(settingsRepository),
        readerSettingsProvider.overrideWith(
          () => ReaderSettingsController(readerSettings),
        ),
      ],
      child: const EnglishReadingApp(),
    ),
  );
}
