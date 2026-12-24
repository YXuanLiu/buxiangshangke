import '../models/models.dart';

class ScheduleResolveResult {
  final List<CourseItem> effectiveCourses;
  final List<CourseAdjustment> orphanedAdjustments;
  final List<CourseAdjustment> redundantAdjustments;

  const ScheduleResolveResult({
    required this.effectiveCourses,
    this.orphanedAdjustments = const [],
    this.redundantAdjustments = const [],
  });
}

/// 课表合并引擎：原始教务课表 + 自定义课程 + 本学期独立本地调课覆盖层 -> 单一有效课表真相源
/// 保证：
/// 1. 绝不破坏原始教务数据，重新同步教务后本地调整自动保留；
/// 2. 严格按学期 semesterKey 隔离，下学期绝不误继承上学期调课；
/// 3. 精准支持单双周、不连续周次、跨周调课、从本周起调整、复制补课、两课互换与本次停课；
/// 4. 若教务官方已同步至相同安排，自动去重不产生双份重复课程；
/// 5. 无法可靠匹配时归入 orphanedAdjustments 提醒用户处理，绝不擅自套用到别的课。
class ScheduleResolver {
  static ScheduleResolveResult resolve({
    required List<CourseItem> rawCourses,
    required List<CourseAdjustment> adjustments,
    required String semesterKey,
    required int totalWeeks,
  }) {
    final activeAdj = adjustments
        .where((a) => a.semesterKey == semesterKey)
        .toList()
      ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));

    if (activeAdj.isEmpty) {
      return ScheduleResolveResult(effectiveCourses: List.of(rawCourses));
    }

    // 为每条原始课程维护可变周次集合
    final List<CourseItem> baseList = List.of(rawCourses);
    final List<Set<int>> mutableWeeks =
        baseList.map((c) => c.weeks.toSet()).toList();
    final List<CourseItem> overlayCourses = [];
    final List<CourseAdjustment> orphaned = [];
    final List<CourseAdjustment> redundant = [];

    int findSourceIndex(CourseAdjustment adj) {
      // 1. 精确 ID 匹配
      final exactIdx = baseList.indexWhere((c) => c.id == adj.sourceCourseId);
      if (exactIdx >= 0) return exactIdx;

      // 2. 稳定指纹唯一匹配（兼容教务重同步后 jxbId 轻微变化）
      final fpMatches = <int>[];
      for (int i = 0; i < baseList.length; i++) {
        if (baseList[i].stableFingerprint == adj.courseFingerprint) {
          fpMatches.add(i);
        }
      }
      if (fpMatches.length == 1) return fpMatches.first;
      return -1;
    }

    bool alreadyOfficiallyMatches(CourseAdjustment adj) {
      if (adj.type == CourseAdjustmentType.cancelOnce) {
        return false;
      }
      return rawCourses.any((c) =>
          c.name == adj.courseName &&
          c.weekday == adj.targetWeekday &&
          c.startPeriod == adj.targetStartPeriod &&
          c.endPeriod == adj.targetEndPeriod &&
          c.isInWeek(adj.targetWeek));
    }

    for (final adj in activeAdj) {
      final srcIdx = findSourceIndex(adj);
      if (srcIdx < 0) {
        if (alreadyOfficiallyMatches(adj)) {
          redundant.add(adj);
        } else {
          orphaned.add(adj);
        }
        continue;
      }

      final src = baseList[srcIdx];
      final weeksSet = mutableWeeks[srcIdx];
      final effRoom =
          adj.targetRoom.trim().isNotEmpty ? adj.targetRoom.trim() : src.room;

      switch (adj.type) {
        case CourseAdjustmentType.cancelOnce:
          weeksSet.remove(adj.originWeek);
          break;

        case CourseAdjustmentType.copyOnce:
          if (adj.targetWeek >= 1 &&
              adj.targetWeek <= totalWeeks &&
              !alreadyOfficiallyMatches(adj)) {
            overlayCourses.add(
              src.copyWith(
                id: 'adj_${adj.id}',
                weekday: adj.targetWeekday.clamp(1, 7),
                startPeriod: adj.targetStartPeriod.clamp(1, 11),
                endPeriod: adj.targetEndPeriod.clamp(1, 11),
                room: effRoom,
                weeks: [adj.targetWeek],
                weeksText: '第${adj.targetWeek}周（临时补课）',
                adjustmentId: adj.id,
                adjustmentOriginText: adj.originDisplay,
                adjustmentScopeText: adj.scopeDisplay,
              ),
            );
          }
          break;

        case CourseAdjustmentType.moveOnce:
          final hadOrigin = weeksSet.remove(adj.originWeek);
          if (!hadOrigin && alreadyOfficiallyMatches(adj)) {
            redundant.add(adj);
            break;
          }
          if (adj.targetWeek >= 1 && adj.targetWeek <= totalWeeks) {
            overlayCourses.add(
              src.copyWith(
                id: 'adj_${adj.id}',
                weekday: adj.targetWeekday.clamp(1, 7),
                startPeriod: adj.targetStartPeriod.clamp(1, 11),
                endPeriod: adj.targetEndPeriod.clamp(1, 11),
                room: effRoom,
                weeks: [adj.targetWeek],
                weeksText: '第${adj.targetWeek}周（调课）',
                adjustmentId: adj.id,
                adjustmentOriginText: adj.originDisplay,
                adjustmentScopeText: adj.scopeDisplay,
              ),
            );
          }
          break;

        case CourseAdjustmentType.moveFromWeek:
          final affected = weeksSet.where((w) => w >= adj.originWeek).toList()
            ..sort();
          if (affected.isEmpty) {
            if (alreadyOfficiallyMatches(adj)) {
              redundant.add(adj);
            }
            break;
          }
          for (final w in affected) {
            weeksSet.remove(w);
          }
          final deltaWeek = adj.targetWeek - adj.originWeek;
          final mappedWeeks = affected
              .map((w) => w + deltaWeek)
              .where((w) => w >= 1 && w <= totalWeeks)
              .toSet()
              .toList()
            ..sort();
          if (mappedWeeks.isNotEmpty) {
            overlayCourses.add(
              src.copyWith(
                id: 'adj_${adj.id}',
                weekday: adj.targetWeekday.clamp(1, 7),
                startPeriod: adj.targetStartPeriod.clamp(1, 11),
                endPeriod: adj.targetEndPeriod.clamp(1, 11),
                room: effRoom,
                weeks: mappedWeeks,
                weeksText: '${_formatWeeksBrief(mappedWeeks)}（已调课）',
                adjustmentId: adj.id,
                adjustmentOriginText: adj.originDisplay,
                adjustmentScopeText: adj.scopeDisplay,
              ),
            );
          }
          break;
      }
    }

    final List<CourseItem> result = [];
    for (int i = 0; i < baseList.length; i++) {
      final wList = mutableWeeks[i].toList()..sort();
      if (wList.isEmpty) continue;
      final item = baseList[i];
      if (wList.length == item.weeks.length) {
        result.add(item);
      } else {
        result.add(item.copyWith(weeks: wList));
      }
    }
    result.addAll(overlayCourses);

    return ScheduleResolveResult(
      effectiveCourses: result,
      orphanedAdjustments: orphaned,
      redundantAdjustments: redundant,
    );
  }

  static String _formatWeeksBrief(List<int> weeks) {
    if (weeks.isEmpty) return '';
    if (weeks.length == 1) return '第${weeks.first}周';
    final ranges = <String>[];
    int start = weeks.first;
    int prev = weeks.first;
    for (int i = 1; i < weeks.length; i++) {
      final w = weeks[i];
      if (w == prev + 1) {
        prev = w;
      } else {
        ranges.add(start == prev ? '$start' : '$start-$prev');
        start = w;
        prev = w;
      }
    }
    ranges.add(start == prev ? '$start' : '$start-$prev');
    return '${ranges.join(',')}周';
  }
}
