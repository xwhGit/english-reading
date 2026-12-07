/// 单篇文章的阅读进度，用于精确恢复阅读位置。
class ReadingProgress {
  const ReadingProgress({
    required this.id,
    required this.articleId,
    this.scrollOffset = 0,
    this.progressPercent = 0,
    this.isCompleted = false,
    this.totalReadSeconds = 0,
    required this.updatedAt,
  });

  final String id;
  final String articleId;
  final int scrollOffset;
  final double progressPercent;
  final bool isCompleted;
  final int totalReadSeconds;
  final DateTime updatedAt;

  /// 只更新进度字段，articleId / id 保持不变，便于 UPSERT 前合并最新值。
  ReadingProgress copyWith({
    double? progressPercent,
    int? scrollOffset,
    bool? isCompleted,
    int? totalReadSeconds,
    DateTime? updatedAt,
  }) {
    return ReadingProgress(
      id: id,
      articleId: articleId,
      progressPercent: progressPercent ?? this.progressPercent,
      scrollOffset: scrollOffset ?? this.scrollOffset,
      isCompleted: isCompleted ?? this.isCompleted,
      totalReadSeconds: totalReadSeconds ?? this.totalReadSeconds,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// SQLite 列名为 snake_case；同时兼容旧代码里的 camelCase Map。
  factory ReadingProgress.fromJson(Map<String, dynamic> json) {
    final articleId = (json['article_id'] ?? json['articleId']) as String;
    final updatedAt = (json['updated_at'] ?? json['updatedAt']) as String;

    return ReadingProgress(
      id: json['id'] as String,
      articleId: articleId,
      scrollOffset:
          (json['scroll_offset'] ?? json['scrollOffset'] as int?) as int? ?? 0,
      progressPercent: ((json['progress_percent'] ??
                      json['progressPercent'])
                  as num?)
              ?.toDouble() ??
          0,
      isCompleted: (json['is_completed'] ?? json['isCompleted']) == 1,
      totalReadSeconds: (json['total_read_seconds'] ??
              json['totalReadSeconds'] as int?)
          as int? ??
          0,
      updatedAt: DateTime.parse(updatedAt),
    );
  }

  /// 落库字段与 DatabaseSchema.createReadingProgress 保持一致。
  Map<String, dynamic> toJson() => {
        'id': id,
        'article_id': articleId,
        'scroll_offset': scrollOffset,
        'progress_percent': progressPercent,
        'is_completed': isCompleted ? 1 : 0,
        'total_read_seconds': totalReadSeconds,
        'updated_at': updatedAt.toIso8601String(),
      };
}
