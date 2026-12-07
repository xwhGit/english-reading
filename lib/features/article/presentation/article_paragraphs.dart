/// 正文段落及其在 article.content 中的字符偏移。
/// sourceOffset 使用正文字符偏移，与滚动偏移无关。
class ArticleParagraph {
  const ArticleParagraph({required this.text, required this.start});

  final String text;
  final int start;

  int get end => start + text.length;
}

/// 按空行分段，保留每段 trim 后的原文起点，保证取词与跳回可用同一偏移口径。
List<ArticleParagraph> splitArticleParagraphs(String content) {
  final result = <ArticleParagraph>[];
  var cursor = 0;
  for (final raw in content.split('\n\n')) {
    final leading = raw.length - raw.trimLeft().length;
    final text = raw.trim();
    if (text.isNotEmpty) {
      result.add(ArticleParagraph(text: text, start: cursor + leading));
    }
    cursor += raw.length + 2;
  }
  return result;
}

/// 找到字符偏移所属的段落；落在段间空行时归到最近的段落。
int paragraphIndexForOffset(List<ArticleParagraph> paragraphs, int offset) {
  if (paragraphs.isEmpty) return -1;
  for (var i = 0; i < paragraphs.length; i++) {
    final paragraph = paragraphs[i];
    if (offset >= paragraph.start && offset < paragraph.end) return i;
    if (offset < paragraph.start) {
      return i == 0 ? 0 : i - 1;
    }
  }
  return paragraphs.length - 1;
}
