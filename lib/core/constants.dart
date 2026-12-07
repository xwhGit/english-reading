class AppConstants {
  static const String appName = '英语阅读学习';

  // 本地数据库
  static const String databaseName = 'english_reading.db';
  static const int databaseVersion = 2;

  // 应用版本（埋点公共参数 app_version）
  static const String appVersion = '1.0.0';

  // 文章分类
  static const List<String> categories = ['科技', '商业', '文化', '日常'];
  static const Map<String, String> categoryKeys = {
    '科技': 'tech',
    '商业': 'business',
    '文化': 'culture',
    '日常': 'daily',
  };

  // 难度分级
  static const List<String> difficulties = ['入门', '初级', '中级', '高级'];
  static const Map<String, String> difficultyKeys = {
    '入门': 'beginner',
    '初级': 'elementary',
    '中级': 'intermediate',
    '高级': 'advanced',
  };

  // 本地存储 Key
  static const String authTokenKey = 'auth_token';
  static const String authUsernameKey = 'auth_username';
  static const String mockAccountsKey = 'mock_accounts';
  static const String themeModeKey = 'theme_mode';
  static const String fontSizeKey = 'reading_font_size';
  static const String lineSpacingKey = 'reading_line_height';
}
