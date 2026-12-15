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

/// 完整离线四级 (CET-4) / 六级 (CET-6) / 雅思 (IELTS) 核心大词库引擎
/// 资产以 gzip 压缩的紧凑 JSON 打包在 assets/vocab/ 下（共 12,489 词，约 625 KB），
/// 首次使用时毫秒级解压缓存到内存，零网络依赖。
class VocabRepository {
  static const Map<WordBookType, int> knownCounts = {
    WordBookType.cet4: 3739,
    WordBookType.cet6: 3475,
    WordBookType.ielts: 5275,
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

  // 极早期异步解压完成前的首帧兜底精选词（仅占几百字节）
  static const List<VocabWord> _fallbackCet4 = [
    VocabWord(word: 'enormous', phonetic: "/ɪ'nɔrməs/", pos: 'adj.', meaning: '巨大的，庞大的', example: 'an enormous bunch of flowers'),
    VocabWord(word: 'eyesight', phonetic: "/'aɪsaɪt/", pos: 'n.', meaning: '视力，目力', example: 'He had a problem with his eyesight.'),
    VocabWord(word: 'exhibition', phonetic: "/,ɛksɪ'bɪʃən/", pos: 'n.', meaning: '展览会；展览，陈列', example: 'an exhibition of black and white photographs'),
    VocabWord(word: 'accomplish', phonetic: '/əˈkʌmplɪʃ/', pos: 'v.', meaning: '完成；实现', example: 'We accomplished the lab task ahead of schedule.'),
    VocabWord(word: 'accurate', phonetic: '/ˈækjərət/', pos: 'adj.', meaning: '精确的；准确的', example: 'Please make sure the measurements are accurate.'),
  ];

  static const List<VocabWord> _fallbackCet6 = [
    VocabWord(word: 'disposable', phonetic: "/dɪ'spozəbl/", pos: 'adj.', meaning: '可任意使用的；n. 一次性物品', example: 'disposable resources'),
    VocabWord(word: 'peninsula', phonetic: "/pə'nɪnsələ/", pos: 'n.', meaning: '半岛', example: 'the Korean peninsula'),
    VocabWord(word: 'canvas', phonetic: "/'kænvəs/", pos: 'n.', meaning: '帆布；画布，油画', example: 'a canvas bag'),
    VocabWord(word: 'ambiguous', phonetic: '/æmˈbɪɡjuəs/', pos: 'adj.', meaning: '模棱两可的；含糊的', example: 'The wording of the rule is slightly ambiguous.'),
    VocabWord(word: 'coherent', phonetic: '/kəʊˈhɪərənt/', pos: 'adj.', meaning: '连贯的；条理清晰的', example: 'Write a coherent essay with clear transitions.'),
  ];

  static const List<VocabWord> _fallbackIelts = [
    VocabWord(word: 'load', phonetic: '/lod/', pos: 'v.', meaning: '装载；装；n. 负荷', example: 'Have you finished loading up?'),
    VocabWord(word: 'bounce', phonetic: '/baʊns/', pos: 'v.', meaning: '弹起，反弹；n. 活力，精力', example: 'Stop bouncing up and down on the sofa.'),
    VocabWord(word: 'typhoon', phonetic: "/taɪ'fʊn/", pos: 'n.', meaning: '台风，强热带风暴', example: 'The coastal city prepared well for the typhoon.'),
    VocabWord(word: 'sustainable', phonetic: '/səˈsteɪnəbl/', pos: 'adj.', meaning: '可持续的；环保的', example: 'Cities need sustainable water management systems.'),
    VocabWord(word: 'mitigate', phonetic: '/ˈmɪtɪɡeɪt/', pos: 'v.', meaning: '减轻；缓和', example: 'Green roofs help mitigate urban heat islands.'),
  ];
}
