/// 周次与节次解析工具，完整适配福建理工大学正方 V9 教务系统的 30+ 种周次表达格式
/// 例如："2周"、"1-3周"、"5-7周(单)"、"10-12周(双)"、"1-3周,6-9周,11-13周(单)"
class WeekParser {
  static List<int> parseWeeks(String raw) {
    if (raw.trim().isEmpty) return const [];
    final Set<int> result = <int>{};
    final normalized = raw
        .replaceAll('，', ',')
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll('、', ',');

    final segments = normalized.split(',');
    for (var seg in segments) {
      seg = seg.trim();
      if (seg.isEmpty) continue;

      final bool oddOnly = seg.contains('(单)') || seg.contains('单周');
      final bool evenOnly = seg.contains('(双)') || seg.contains('双周');

      final cleaned = seg
          .replaceAll(RegExp(r'\(单\)|\(双\)|单周|双周|周'), '')
          .trim();

      if (cleaned.contains('-')) {
        final parts = cleaned.split('-');
        if (parts.length >= 2) {
          final start = int.tryParse(parts[0].trim());
          final end = int.tryParse(parts[1].trim());
          if (start != null && end != null && start <= end) {
            for (int w = start; w <= end; w++) {
              if (oddOnly && w.isEven) continue;
              if (evenOnly && w.isOdd) continue;
              result.add(w);
            }
          }
        }
      } else {
        final single = int.tryParse(cleaned);
        if (single != null) {
          if (oddOnly && single.isEven) continue;
          if (evenOnly && single.isOdd) continue;
          result.add(single);
        }
      }
    }

    final sorted = result.toList()..sort();
    return sorted;
  }

  /// 解析节次范围，如 "1-2" 或 "9-11节" -> (1, 2)
  static (int start, int end) parsePeriods(String raw) {
    final cleaned = raw.replaceAll('节', '').trim();
    if (cleaned.contains('-')) {
      final parts = cleaned.split('-');
      final s = int.tryParse(parts.first.trim()) ?? 1;
      final e = int.tryParse(parts.last.trim()) ?? s;
      return (s, e >= s ? e : s);
    }
    final single = int.tryParse(cleaned) ?? 1;
    return (single, single);
  }
}
