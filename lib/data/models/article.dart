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

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'] as String,
      title: json['title'] as String,
      coverUrl: json['coverUrl'] as String? ?? '',
      category: ArticleCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => ArticleCategory.daily,
      ),
      difficulty: ArticleDifficulty.values.firstWhere(
        (e) => e.name == json['difficulty'],
        orElse: () => ArticleDifficulty.beginner,
      ),
      content: json['content'] as String? ?? '',
      wordCount: json['wordCount'] as int? ?? 0,
      publishedAt: DateTime.parse(json['publishedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'coverUrl': coverUrl,
        'category': category.name,
        'difficulty': difficulty.name,
        'content': content,
        'wordCount': wordCount,
        'publishedAt': publishedAt.toIso8601String(),
      };
}
