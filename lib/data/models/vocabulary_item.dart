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

  factory VocabularyItem.fromJson(Map<String, dynamic> json) {
    return VocabularyItem(
      id: json['id'] as String,
      word: json['word'] as String,
      definition: json['definition'] as String? ?? '',
      articleId: json['articleId'] as String,
      sourceOffset: json['sourceOffset'] as int? ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'definition': definition,
        'articleId': articleId,
        'sourceOffset': sourceOffset,
        'createdAt': createdAt.toIso8601String(),
      };
}
