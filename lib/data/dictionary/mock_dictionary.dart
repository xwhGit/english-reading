/// 内置离线词典：覆盖种子文章中的常见高频词，未命中时给出明确的语境释义占位。
enum DictionarySource { builtIn, contextual }

class DictionaryEntry {
  const DictionaryEntry({
    required this.word,
    required this.meaning,
    required this.source,
  });

  final String word;
  final String meaning;
  final DictionarySource source;

  String get sourceLabel => switch (source) {
        DictionarySource.builtIn => '内置词表',
        DictionarySource.contextual => '语境占位',
      };

  /// 落库文案自带来源标注，生词本无需再次查询词表即可展示来源。
  String get storedDefinition => switch (source) {
        DictionarySource.builtIn => '$meaning（来源：$sourceLabel）',
        DictionarySource.contextual =>
          '语境释义：结合上下文理解「$word」在此处的含义与用法（来源：$sourceLabel）',
      };
}

class MockDictionary {
  const MockDictionary._();

  static const Map<String, String> _meanings = {
    'loom': '织布机',
    'shuttle': '织梭；穿梭往返的物体',
    'cloth': '布；织物',
    'thread': '线；线索',
    'pattern': '图案；模式',
    'apprentice': '学徒；实习生',
    'tailor': '裁缝',
    'tailor\'s': '裁缝铺',
    'machine': '机器',
    'invent': '发明',
    'invention': '发明；发明物',
    'ladder': '梯子；阶梯',
    'weave': '编织',
    'wove': '编织（过去式）',
    'logic': '逻辑；推理',
    'patient': '耐心的；有耐性的',
    'balance': '平衡；使平衡',
    'speed': '速度',
    'order': '秩序；顺序',
    'technology': '技术；科技',
    'sudden': '突然的',
    'flash': '闪光；一瞬间',
    'distant': '遥远的',
    'laboratory': '实验室',
    'worker': '工人；劳动者',
    'notice': '注意到；通知',
    'noticing': '注意到',
    'repeated': '反复的；重复的',
    'motion': '运动；动作',
    'wonder': '想知道；奇迹',
    'ancient': '古老的',
    'tool': '工具',
    'tools': '工具',
    'memory': '记忆；存储器',
    'manual': '手册；手动的',
    'object': '物体；对象',
    'clerk': '职员；书记员',
    'notebook': '笔记本',
    'ledger': '账簿；分类账',
    'customer': '顾客',
    'returned': '返回；归还',
    'reason': '推理；理由',
    'refused': '拒绝',
    'forget': '忘记',
    'electricity': '电；电力',
    'store': '存储；商店',
    'shape': '形状；塑造',
    'photograph': '照片',
    'voice': '声音；嗓音',
    'humble': '谦逊的；不起眼的',
    'service': '服务；功用',
    'human': '人类；人的',
    'feeling': '感觉；情感',
    'afternoon': '下午',
    'address': '地址；寻址',
    'judgment': '判断；判断力',
    'partnership': '伙伴关系',
    'storage': '存储；储存空间',
    'bridge': '桥；桥梁',
    'invisible': '看不见的',
    'message': '消息；信息',
    'cable': '电缆',
    'ocean': '海洋',
    'tower': '塔',
    'traveler': '旅行者',
    'journey': '旅程',
    'engineer': '工程师',
    'network': '网络',
    'packet': '数据包；小包',
    'piece': '碎片；部分',
    'queue': '队列；排队',
    'assemble': '组装；集合',
    'metaphor': '隐喻；比喻',
    'constantly': '不断地',
    'narrow': '变窄；狭窄的',
    'mud': '泥；杂质',
    'duplicate': '重复的；复制',
    'signal': '信号',
    'filter': '过滤器；过滤',
    'scale': '规模；尺度',
    'ordinary': '普通的',
    'lecture': '讲座',
    'crowded': '拥挤的',
    'agreement': '约定；一致',
    'whole': '完整的；整体',
  };

  /// 先精确匹配，再按常见英文变形做一次简单归一，保证释义始终非空。
  static DictionaryEntry lookup(String rawWord) {
    final word = rawWord.trim();
    final key = word.toLowerCase();
    final meaning = _meanings[key] ?? _byStem(key);
    if (meaning != null) {
      return DictionaryEntry(
        word: word,
        meaning: meaning,
        source: DictionarySource.builtIn,
      );
    }
    return DictionaryEntry(
      word: word,
      meaning: '结合上下文理解「$word」在此处的含义与用法',
      source: DictionarySource.contextual,
    );
  }

  static String? _byStem(String key) {
    for (final suffix in const <String>['s', 'es', 'ed', 'ing']) {
      if (key.length <= suffix.length + 2 || !key.endsWith(suffix)) continue;
      final stem = key.substring(0, key.length - suffix.length);
      final meaning = _meanings[stem] ?? _meanings['${stem}e'];
      if (meaning != null) return meaning;
    }
    return null;
  }
}
