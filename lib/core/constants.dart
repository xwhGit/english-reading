class AppConstants {
  static const String appName = '英语阅读学习';

  // 本地数据库
  static const String databaseName = 'english_reading.db';
  static const int databaseVersion = 1;

  // 文章分类
  static const List<String> categories = ['科技', '商业', '文化', '日常'];

  // 难度分级
  static const List<String> difficulties = ['入门', '初级', '中级', '高级'];

  // 本地存储 Key
  static const String authTokenKey = 'auth_token';
  static const String authUsernameKey = 'auth_username';
  static const String mockAccountsKey = 'mock_accounts';
  static const String themeModeKey = 'theme_mode';
  static const String fontSizeKey = 'reading_font_size';
}
