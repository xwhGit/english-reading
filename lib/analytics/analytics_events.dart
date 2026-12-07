/// 统一事件名与参数名常量，业务代码不得使用裸字符串。
class AnalyticsEvents {
  static const String appOpen = 'app_open';
  static const String pageView = 'page_view';
  static const String articleListExposure = 'article_list_exposure';
  static const String categorySwitch = 'category_switch';
  static const String difficultySwitch = 'difficulty_switch';
  static const String listRefresh = 'list_refresh';
  static const String articleOpen = 'article_open';
  static const String offlineHit = 'offline_hit';
  static const String readDuration = 'read_duration';
  static const String scrollDepth = 'scroll_depth';
  static const String articleFinish = 'article_finish';
  static const String wordLookup = 'word_lookup';
  static const String wordExplain = 'word_explain';
  static const String wordCollect = 'word_collect';
  static const String wordDelete = 'word_delete';
  static const String wordJumpSource = 'word_jump_source';
  static const String share = 'share';
  static const String login = 'login';
  static const String register = 'register';
  static const String logout = 'logout';
  static const String analyticsDebugAction = 'analytics_debug_action';
}

class AnalyticsParams {
  static const String deviceId = 'device_id';
  static const String userId = 'user_id';
  static const String sessionId = 'session_id';
  static const String appVersion = 'app_version';
  static const String platform = 'platform';
  static const String ts = 'ts';

  static const String reason = 'reason';
  static const String route = 'route';
  static const String previousRoute = 'previous_route';
  static const String articleCount = 'article_count';
  static const String category = 'category';
  static const String difficulty = 'difficulty';
  static const String previousCategory = 'previous_category';
  static const String previousDifficulty = 'previous_difficulty';
  static const String articleId = 'article_id';
  static const String source = 'source';
  static const String seconds = 'seconds';
  static const String progressPercent = 'progress_percent';
  static const String depthPercent = 'depth_percent';
  static const String readSeconds = 'read_seconds';
  static const String word = 'word';
  static const String sourceOffset = 'source_offset';
  static const String definitionSource = 'definition_source';
  static const String channel = 'channel';
  static const String action = 'action';
  static const String phase = 'phase';
}
