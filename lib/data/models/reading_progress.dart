/// 单篇文章的阅读进度，用于精确恢复阅读位置。
class ReadingProgress {
  final String id;
  final String articleId;
  final int scrollOffset;
  final double progressPercent;
  final bool isCompleted;
  final int totalReadSeconds;
  final DateTime updatedAt;

  const ReadingProgress({
    required this.id,
    required this.articleId,
    required this.scrollOffset,
    required this.progressPercent,
    required this.isCompleted,
    required this.totalReadSeconds,
    required this.updatedAt,
  });

  factory ReadingProgress.fromJson(Map<String, dynamic> json) {
    return ReadingProgress(
      id: json['id'] as String,
      articleId: json['articleId'] as String,
      scrollOffset: json['scrollOffset'] as int? ?? 0,
      progressPercent: (json['progressPercent'] as num?)?.toDouble() ?? 0.0,
      isCompleted: (json['isCompleted'] as int?) == 1,
      totalReadSeconds: json['totalReadSeconds'] as int? ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'articleId': articleId,
        'scrollOffset': scrollOffset,
        'progressPercent': progressPercent,
        'isCompleted': isCompleted ? 1 : 0,
        'totalReadSeconds': totalReadSeconds,
        'updatedAt': updatedAt.toIso8601String(),
      };
}
