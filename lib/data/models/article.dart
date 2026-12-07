/// 文章分类与难度在业务层统一使用枚举，落库时存字符串。
enum ArticleCategory { tech, business, culture, daily }

enum ArticleDifficulty { beginner, elementary, intermediate, advanced }

class Article {
  final String id;
  final String title;
  final String coverUrl;
  final ArticleCategory category;
  final ArticleDifficulty difficulty;
  final String content;
  final int wordCount;
  final DateTime publishedAt;

  const Article({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.category,
    required this.difficulty,
    required this.content,
    required this.wordCount,
    required this.publishedAt,
  });

  /// 同时兼容 assets 中的 camelCase 字段与 SQLite 的 snake_case 列。
  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'] as String,
      title: json['title'] as String,
      coverUrl: (json['cover_url'] ?? json['coverUrl']) as String? ?? '',
      category: ArticleCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => ArticleCategory.daily,
      ),
      difficulty: ArticleDifficulty.values.firstWhere(
        (e) => e.name == json['difficulty'],
        orElse: () => ArticleDifficulty.beginner,
      ),
      content: json['content'] as String? ?? '',
      wordCount: (json['word_count'] ?? json['wordCount']) as int? ?? 0,
      publishedAt: DateTime.parse(
        (json['published_at'] ?? json['publishedAt']) as String,
      ),
    );
  }

  /// 落库字段与 DatabaseSchema.createArticles 保持一致。
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'cover_url': coverUrl,
        'category': category.name,
        'difficulty': difficulty.name,
        'content': content,
        'word_count': wordCount,
        'published_at': publishedAt.toIso8601String(),
      };
}
