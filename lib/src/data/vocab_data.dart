import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class VocabWord {
  final String word;
  final String phonetic;
  final String pos;
  final String meaning;
  final String example;

  const VocabWord({
    required this.word,
    required this.phonetic,
    required this.pos,
    required this.meaning,
    required this.example,
  });
}

/// 完整离线四级 (CET-4) / 六级 (CET-6) / 雅思 (IELTS) 真题核心词库引擎
/// 资产以 gzip 压缩的紧凑 JSON 打包在 assets/vocab/ 下（共 5,747 词，约 288 KB），
/// 剔除初中基础词与功能词，首次使用时毫秒级解压缓存到内存，零网络依赖。
class VocabRepository {
  static const Map<WordBookType, int> knownCounts = {
    WordBookType.cet4: 1162,
    WordBookType.cet6: 1189,
    WordBookType.ielts: 3396,
  };

  static int get totalKnownCount =>
      knownCounts.values.fold(0, (sum, v) => sum + v);

  static final Map<WordBookType, List<VocabWord>> _loadedPools = {};
  static final Map<WordBookType, Future<void>> _inflightLoads = {};

  static bool isLoaded(WordBookType book) => _loadedPools.containsKey(book);

  static int totalCountFor(WordBookType book) =>
      _loadedPools[book]?.length ?? knownCounts[book] ?? 0;

  static Future<void> ensureLoaded(WordBookType book) {
    if (_loadedPools.containsKey(book)) {
      return Future<void>.value();
    }
    return _inflightLoads.putIfAbsent(book, () async {
      try {
        final assetPath = 'assets/vocab/${book.name}.json.gz';
        final byteData = await rootBundle.load(assetPath);
        final rawGz = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
        final decodedBytes = gzip.decode(rawGz);
        final rawList =
            jsonDecode(utf8.decode(decodedBytes)) as List<dynamic>;
        final words = <VocabWord>[];
        for (final entry in rawList) {
          if (entry is List && entry.length >= 4) {
            words.add(
              VocabWord(
                word: entry[0].toString(),
                phonetic: entry[1].toString(),
                pos: entry[2].toString(),
                meaning: entry[3].toString(),
                example: entry.length >= 5 ? entry[4].toString() : '',
              ),
            );
          }
        }
        if (words.isNotEmpty) {
          _loadedPools[book] = List<VocabWord>.unmodifiable(words);
        }
      } catch (_) {
        // 极端情况下降级为内置兜底词，不阻塞主界面
      } finally {
        _inflightLoads.remove(book);
      }
    });
  }

  static List<VocabWord> poolFor(WordBookType book) {
    final cached = _loadedPools[book];
    if (cached != null && cached.isNotEmpty) return cached;
    switch (book) {
      case WordBookType.cet4:
        return _fallbackCet4;
      case WordBookType.cet6:
        return _fallbackCet6;
      case WordBookType.ielts:
        return _fallbackIelts;
    }
  }

  static List<VocabWord> wordsForDate(
    DateTime date,
    WordBookType book,
    int count, {
    int batchOffset = 0,
  }) {
    final pool = poolFor(book);
    if (pool.isEmpty) return const [];
    final safeCount = count.clamp(1, pool.length);
    final daySeed =
        date.difference(DateTime(date.year, 1, 1)).inDays + date.year * 13;
    final startIdx =
        ((daySeed * safeCount + batchOffset * safeCount) % pool.length +
                pool.length) %
            pool.length;
    return List.generate(
      safeCount,
      (i) => pool[(startIdx + i) % pool.length],
    );
  }

  // 极早期异步解压完成前的首帧兜底真题核心词
  static const List<VocabWord> _fallbackCet4 = [
    VocabWord(word: 'compel', phonetic: '/kəmˈpel/', pos: 'v.', meaning: '强迫；迫使', example: 'The law can compel employers to provide safe working conditions.'),
    VocabWord(word: 'implication', phonetic: '/ˌɪmplɪˈkeɪʃn/', pos: 'n.', meaning: '含义；暗示；可能的影响', example: 'They failed to consider the wider implications of the policy.'),
    VocabWord(word: 'applicant', phonetic: '/ˈæplɪkənt/', pos: 'n.', meaning: '申请人', example: 'There were over fifty applicants for the research position.'),
  ];

  static const List<VocabWord> _fallbackCet6 = [
    VocabWord(word: 'applicable', phonetic: '/ˈæplɪkəbl/', pos: 'adj.', meaning: '适用的；合适的', example: 'This rule is not applicable to international students.'),
    VocabWord(word: 'frustrate', phonetic: '/frʌˈstreɪt/', pos: 'v.', meaning: '使沮丧；挫败', example: 'Constant delays began to frustrate the entire project team.'),
    VocabWord(word: 'ambiguous', phonetic: '/æmˈbɪɡjuəs/', pos: 'adj.', meaning: '模棱两可的；含糊的', example: 'The wording of the clause is slightly ambiguous.'),
  ];

  static const List<VocabWord> _fallbackIelts = [
    VocabWord(word: 'contrived', phonetic: '/kənˈtraɪvd/', pos: 'adj.', meaning: '人为的；不自然的', example: 'The ending of the film felt somewhat contrived.'),
    VocabWord(word: 'sustainable', phonetic: '/səˈsteɪnəbl/', pos: 'adj.', meaning: '可持续的；环保的', example: 'Cities need sustainable water management systems.'),
    VocabWord(word: 'mitigate', phonetic: '/ˈmɪtɪɡeɪt/', pos: 'v.', meaning: '减轻；缓和', example: 'Green roofs help mitigate urban heat islands.'),
  ];
}
