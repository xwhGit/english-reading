import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:english_reading/data/models/article.dart';

void main() {
  test('种子文章包含 20 篇、四类各 5 篇且字段完整', () {
    final raw = File('assets/data/seed_articles.json').readAsStringSync();
    final decoded = jsonDecode(raw) as List<dynamic>;
    final articles = decoded
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();

    expect(articles, hasLength(20));
    expect(
      articles.map((article) => article.id).toSet(),
      hasLength(20),
      reason: 'id 不应重复',
    );

    for (final category in ArticleCategory.values) {
      expect(
        articles.where((article) => article.category == category),
        hasLength(5),
        reason: '$category 应有 5 篇',
      );
    }

    for (final article in articles) {
      expect(article.title.trim(), isNotEmpty);
      expect(article.content.split('\n\n').length, greaterThanOrEqualTo(3));
      expect(
        article.wordCount,
        article.content.split(RegExp(r'\s+')).length,
      );
      expect(article.wordCount, greaterThanOrEqualTo(180));
      expect(article.wordCount, lessThanOrEqualTo(350));
      expect(article.publishedAt.isBefore(DateTime(2027)), isTrue);
      expect(article.coverUrl, isA<String>());
    }
  });

  test('每类种子文章覆盖多个难度', () {
    final raw = File('assets/data/seed_articles.json').readAsStringSync();
    final decoded = jsonDecode(raw) as List<dynamic>;
    final articles = decoded
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();

    for (final category in ArticleCategory.values) {
      final difficulties = articles
          .where((article) => article.category == category)
          .map((article) => article.difficulty)
          .toSet();
      expect(
        difficulties.length,
        greaterThanOrEqualTo(2),
        reason: '$category 不应集中在单一难度',
      );
    }
  });

  test('Article.toJson 使用数据库 snake_case 字段且可回读', () {
    final article = Article(
      id: 'seed-test',
      title: 'A Test Article',
      coverUrl: '',
      category: ArticleCategory.tech,
      difficulty: ArticleDifficulty.beginner,
      content: 'one\ntwo',
      wordCount: 2,
      publishedAt: DateTime.utc(2026, 1, 1),
    );

    final json = article.toJson();
    expect(json['cover_url'], '');
    expect(json['word_count'], 2);
    expect(json['published_at'], '2026-01-01T00:00:00.000Z');

    final restored = Article.fromJson(json);
    expect(restored.title, article.title);
    expect(restored.wordCount, 2);
    expect(restored.publishedAt, article.publishedAt);
  });
}
