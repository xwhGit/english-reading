/// 本地数据库建表语句与索引。新增表或字段时同步提升 databaseVersion 并补充迁移。
class DatabaseSchema {
  static const String createArticles = '''
    CREATE TABLE IF NOT EXISTS articles (
      id            TEXT PRIMARY KEY,
      title         TEXT NOT NULL,
      cover_url     TEXT,
      category      TEXT NOT NULL,
      difficulty    TEXT NOT NULL,
      content       TEXT NOT NULL,
      word_count    INTEGER NOT NULL DEFAULT 0,
      published_at  TEXT NOT NULL
    )
  ''';

  static const String createReadingProgress = '''
    CREATE TABLE IF NOT EXISTS reading_progress (
      id               TEXT PRIMARY KEY,
      article_id       TEXT NOT NULL UNIQUE,
      scroll_offset    INTEGER NOT NULL DEFAULT 0,
      progress_percent REAL NOT NULL DEFAULT 0,
      is_completed     INTEGER NOT NULL DEFAULT 0,
      total_read_seconds INTEGER NOT NULL DEFAULT 0,
      updated_at       TEXT NOT NULL,
      FOREIGN KEY (article_id) REFERENCES articles(id)
    )
  ''';

  static const String createVocabulary = '''
    CREATE TABLE IF NOT EXISTS vocabulary (
      id            TEXT PRIMARY KEY,
      word          TEXT NOT NULL,
      definition    TEXT NOT NULL DEFAULT '',
      article_id    TEXT NOT NULL,
      source_offset INTEGER NOT NULL DEFAULT 0,
      created_at    TEXT NOT NULL,
      FOREIGN KEY (article_id) REFERENCES articles(id)
    )
  ''';

  /// 埋点事件队列表：离线落库、批量上报、event_id 幂等去重。
  static const String createEventQueue = '''
    CREATE TABLE IF NOT EXISTS event_queue (
      event_id      TEXT PRIMARY KEY,
      event_name    TEXT NOT NULL,
      payload       TEXT NOT NULL,
      created_at    TEXT NOT NULL,
      retry_count   INTEGER NOT NULL DEFAULT 0,
      reported_at   TEXT,
      next_retry_at TEXT
    )
  ''';

  /// 通用键值表：Token、主题、字号等轻量配置统一落 SQLite，避免额外原生插件依赖。
  static const String createAppConfig = '''
    CREATE TABLE IF NOT EXISTS app_config (
      key   TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''';

  static const String indexArticlesCategory = '''
    CREATE INDEX IF NOT EXISTS idx_articles_category ON articles(category)
  ''';

  static const String indexVocabularyWord = '''
    CREATE INDEX IF NOT EXISTS idx_vocabulary_word ON vocabulary(word)
  ''';

  static const String indexEventQueueReported = '''
    CREATE INDEX IF NOT EXISTS idx_event_queue_reported ON event_queue(reported_at)
  ''';

  /// 退避事件扫描：先按是否上报，再按下次可重试时间。
  static const String indexEventQueueRetry = '''
    CREATE INDEX IF NOT EXISTS idx_event_queue_retry ON event_queue(reported_at, next_retry_at)
  ''';

  static const List<String> createStatements = [
    createArticles,
    createReadingProgress,
    createVocabulary,
    createEventQueue,
    createAppConfig,
    indexArticlesCategory,
    indexVocabularyWord,
    indexEventQueueReported,
    indexEventQueueRetry,
  ];
}
