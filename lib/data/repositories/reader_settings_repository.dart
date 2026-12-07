import '../../core/constants.dart';
import '../local/daos/config_dao.dart';
import '../models/reader_settings.dart';

/// 阅读偏好仓储：权限之外只负责 app_config 的读取与写入。
class ReaderSettingsRepository {
  ReaderSettingsRepository({ConfigDao? configDao})
      : _configDao = configDao ?? ConfigDao();

  final ConfigDao _configDao;

  Future<ReaderSettings> load() async {
    final fontSize = double.tryParse(
          await _configDao.get(AppConstants.fontSizeKey) ?? '',
        ) ??
        ReaderSettings.defaultFontSize;
    final lineHeight = double.tryParse(
          await _configDao.get(AppConstants.lineSpacingKey) ?? '',
        ) ??
        ReaderSettings.defaultLineHeight;
    final themeName = await _configDao.get(AppConstants.themeModeKey);
    final theme = ReaderTheme.values.firstWhere(
      (value) => value.name == themeName,
      orElse: () => ReaderTheme.light,
    );

    return ReaderSettings(
      fontSize: ReaderSettings.clampFontSize(fontSize),
      lineHeight: ReaderSettings.clampLineHeight(lineHeight),
      theme: theme,
    );
  }

  Future<void> saveFontSize(double value) {
    return _configDao.set(
      AppConstants.fontSizeKey,
      ReaderSettings.clampFontSize(value).toString(),
    );
  }

  Future<void> saveLineHeight(double value) {
    return _configDao.set(
      AppConstants.lineSpacingKey,
      ReaderSettings.clampLineHeight(value).toString(),
    );
  }

  Future<void> saveTheme(ReaderTheme theme) {
    return _configDao.set(AppConstants.themeModeKey, theme.name);
  }
}
