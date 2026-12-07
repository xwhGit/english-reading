/// 生词条：记录取词、释义以及可跳回的原文位置。
class VocabularyItem {
  final String id;
  final String word;
  final String definition;
  final String articleId;
  final int sourceOffset;
  final DateTime createdAt;

  const VocabularyItem({
    required this.id,
    required this.word,
    required this.definition,
    required this.articleId,
    required this.sourceOffset,
    required this.createdAt,
  });

  /// 同一篇文章、同一单词、同一原文出处共用稳定 ID。
  /// DAO 使用 ConflictAlgorithm.replace，重复收藏不会产生重复条目。
  static String buildId(String articleId, String word, int sourceOffset) {
    return '$articleId|${word.toLowerCase().trim()}|$sourceOffset';
  }

  /// 同时兼容 SQLite 的 snake_case 列与旧代码里的 camelCase Map。
  factory VocabularyItem.fromJson(Map<String, dynamic> json) {
    return VocabularyItem(
      id: json['id'] as String,
      word: json['word'] as String,
      definition: (json['definition'] as String?) ?? '',
      articleId: (json['article_id'] ?? json['articleId']) as String,
      sourceOffset:
          (json['source_offset'] ?? json['sourceOffset'] as int?) as int? ?? 0,
      createdAt: DateTime.parse(
        (json['created_at'] ?? json['createdAt']) as String,
      ),
    );
  }

  /// 落库字段与 DatabaseSchema.createVocabulary 保持一致。
  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'definition': definition,
        'article_id': articleId,
        'source_offset': sourceOffset,
        'created_at': createdAt.toIso8601String(),
      };
}
