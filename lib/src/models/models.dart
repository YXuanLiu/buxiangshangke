import '../utils/week_parser.dart';

/// 单门网格课程（来自正方 V9 `kbList` 或用户自定义添加）
class CourseItem {
  final String id;
  final String name;
  final String courseCode;
  final String teacher;
  final String room;
  final String campus;
  final int weekday; // 1 = 周一 ... 7 = 周日
  final int startPeriod; // 1..11
  final int endPeriod; // 1..11
  final String weeksText; // 原始周次描述，如 "1-3周,6-14周"
  final List<int> weeks; // 解析后的具体周次列表
  final String credit;
  final String category;
  final String xnm; // 学年代码，如 "2026"
  final String xqm; // 学期代码，如 "3"(第1学期) / "12"(第2学期)
  final bool isCustom;
  final String? adjustmentId; // 若由本地调课/补课生成，记录关联调课 ID
  final String? adjustmentOriginText; // 如 "周二 第3-4节"
  final String? adjustmentScopeText; // 如 "仅第8周" / "第8周起" / "临时补课"

  const CourseItem({
    required this.id,
    required this.name,
    this.courseCode = '',
    this.teacher = '',
    this.room = '',
    this.campus = '',
    required this.weekday,
    required this.startPeriod,
    required this.endPeriod,
    required this.weeksText,
    required this.weeks,
    this.credit = '',
    this.category = '',
    required this.xnm,
    required this.xqm,
    this.isCustom = false,
    this.adjustmentId,
    this.adjustmentOriginText,
    this.adjustmentScopeText,
  });

  bool get isLocallyAdjusted => adjustmentId != null && adjustmentId!.isNotEmpty;

  /// 稳定课程指纹（教务重同步即使 jxbId 轻微变化也可稳定回溯同一上课时段）
  String get stableFingerprint =>
      '$name|$courseCode|$weekday|$startPeriod|$endPeriod';

  CourseItem copyWith({
    String? id,
    String? name,
    String? courseCode,
    String? teacher,
    String? room,
    String? campus,
    int? weekday,
    int? startPeriod,
    int? endPeriod,
    String? weeksText,
    List<int>? weeks,
    String? credit,
    String? category,
    String? xnm,
    String? xqm,
    bool? isCustom,
    String? adjustmentId,
    String? adjustmentOriginText,
    String? adjustmentScopeText,
  }) {
    return CourseItem(
      id: id ?? this.id,
      name: name ?? this.name,
      courseCode: courseCode ?? this.courseCode,
      teacher: teacher ?? this.teacher,
      room: room ?? this.room,
      campus: campus ?? this.campus,
      weekday: weekday ?? this.weekday,
      startPeriod: startPeriod ?? this.startPeriod,
      endPeriod: endPeriod ?? this.endPeriod,
      weeksText: weeksText ?? this.weeksText,
      weeks: weeks ?? this.weeks,
      credit: credit ?? this.credit,
      category: category ?? this.category,
      xnm: xnm ?? this.xnm,
      xqm: xqm ?? this.xqm,
      isCustom: isCustom ?? this.isCustom,
      adjustmentId: adjustmentId ?? this.adjustmentId,
      adjustmentOriginText: adjustmentOriginText ?? this.adjustmentOriginText,
      adjustmentScopeText: adjustmentScopeText ?? this.adjustmentScopeText,
    );
  }

  bool isInWeek(int week) => weeks.contains(week);

  int get span => (endPeriod - startPeriod + 1).clamp(1, 11);

  factory CourseItem.fromJwJson(
    Map<String, dynamic> json, {
    required String fallbackXnm,
    required String fallbackXqm,
  }) {
    final name = (json['kcmc'] ?? '未知课程').toString().trim();
    final code = (json['kch_id'] ?? json['kch'] ?? '').toString().trim();
    final teacher = (json['xm'] ?? '').toString().trim();
    final room = (json['cdmc'] ?? '').toString().trim();
    final campus = (json['xqmc'] ?? '').toString().trim();
    final weekday = int.tryParse((json['xqj'] ?? '1').toString()) ?? 1;
    final jcsRaw = (json['jcs'] ?? json['jc'] ?? '1-2').toString();
    final (startP, endP) = WeekParser.parsePeriods(jcsRaw);
    final zcd = (json['zcd'] ?? '').toString().trim();
    final parsedWeeks = WeekParser.parseWeeks(zcd);
    final credit = (json['xf'] ?? '').toString().trim();
    final category = (json['kcxz'] ?? json['kclb'] ?? '').toString().trim();
    final xnm = (json['xnm'] ?? fallbackXnm).toString();
    final xqm = (json['xqm'] ?? fallbackXqm).toString();
    final jxbId = (json['jxb_id'] ?? '').toString();

    return CourseItem(
      id: '${xnm}_${xqm}_${code}_${jxbId}_${weekday}_${startP}_${endP}_$zcd',
      name: name,
      courseCode: code,
      teacher: teacher,
      room: room,
      campus: campus,
      weekday: weekday.clamp(1, 7),
      startPeriod: startP.clamp(1, 12),
      endPeriod: endP.clamp(1, 12),
      weeksText: zcd,
      weeks: parsedWeeks,
      credit: credit,
      category: category,
      xnm: xnm,
      xqm: xqm,
      isCustom: false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'courseCode': courseCode,
        'teacher': teacher,
        'room': room,
        'campus': campus,
        'weekday': weekday,
        'startPeriod': startPeriod,
        'endPeriod': endPeriod,
        'weeksText': weeksText,
        'weeks': weeks,
        'credit': credit,
        'category': category,
        'xnm': xnm,
        'xqm': xqm,
        'isCustom': isCustom,
      };

  factory CourseItem.fromJson(Map<String, dynamic> json) {
    final weeksRaw = json['weeks'];
    final weeksText = (json['weeksText'] ?? '').toString();
    return CourseItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      courseCode: (json['courseCode'] ?? '').toString(),
      teacher: (json['teacher'] ?? '').toString(),
      room: (json['room'] ?? '').toString(),
      campus: (json['campus'] ?? '').toString(),
      weekday: (json['weekday'] as num?)?.toInt() ?? 1,
      startPeriod: (json['startPeriod'] as num?)?.toInt() ?? 1,
      endPeriod: (json['endPeriod'] as num?)?.toInt() ?? 2,
      weeksText: weeksText,
      weeks: weeksRaw is List
          ? weeksRaw.map((e) => (e as num).toInt()).toList()
          : WeekParser.parseWeeks(weeksText),
      credit: (json['credit'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      xnm: (json['xnm'] ?? '2026').toString(),
      xqm: (json['xqm'] ?? '3').toString(),
      isCustom: json['isCustom'] == true,
    );
  }
}

/// 实践课 / 网络课（无固定星期节次，来自 `sjkList`）
class PracticeCourse {
  final String name;
  final String teacher;
  final String weeksText;
  final String summary;
  final String credit;
  final String campus;
  final String xnm;
  final String xqm;

  const PracticeCourse({
    required this.name,
    this.teacher = '',
    this.weeksText = '',
    this.summary = '',
    this.credit = '',
    this.campus = '',
    required this.xnm,
    required this.xqm,
  });

  factory PracticeCourse.fromJwJson(
    Map<String, dynamic> json, {
    required String fallbackXnm,
    required String fallbackXqm,
  }) {
    return PracticeCourse(
      name: (json['kcmc'] ?? '实践课程').toString().trim(),
      teacher: (json['jsxm'] ?? '').toString().trim(),
      weeksText: (json['qsjsz'] ?? '').toString().trim(),
      summary: (json['sjkcgs'] ?? json['qtkcgs'] ?? '').toString().trim(),
      credit: (json['xf'] ?? '').toString().trim(),
      campus: (json['xqmc'] ?? '').toString().trim(),
      xnm: fallbackXnm,
      xqm: fallbackXqm,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'teacher': teacher,
        'weeksText': weeksText,
        'summary': summary,
        'credit': credit,
        'campus': campus,
        'xnm': xnm,
        'xqm': xqm,
      };

  factory PracticeCourse.fromJson(Map<String, dynamic> json) => PracticeCourse(
        name: (json['name'] ?? '').toString(),
        teacher: (json['teacher'] ?? '').toString(),
        weeksText: (json['weeksText'] ?? '').toString(),
        summary: (json['summary'] ?? '').toString(),
        credit: (json['credit'] ?? '').toString(),
        campus: (json['campus'] ?? '').toString(),
        xnm: (json['xnm'] ?? '2026').toString(),
        xqm: (json['xqm'] ?? '3').toString(),
      );
}

/// 作息时间表（默认内置福建理工大学实测 11 节课时间表，并支持从教务接口动态更新）
class PeriodTime {
  final int period;
  final String start; // HH:mm
  final String end; // HH:mm
  final String section; // 上午 / 下午 / 晚上

  const PeriodTime({
    required this.period,
    required this.start,
    required this.end,
    required this.section,
  });

  int get startMinutes => _toMinutes(start);
  int get endMinutes => _toMinutes(end);

  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  static String _trimSec(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
    }
    return raw;
  }

  factory PeriodTime.fromJwJson(Map<String, dynamic> json) {
    final p = int.tryParse((json['jcmc'] ?? '1').toString()) ?? 1;
    return PeriodTime(
      period: p,
      start: _trimSec((json['qssj'] ?? '08:20').toString()),
      end: _trimSec((json['jssj'] ?? '09:05').toString()),
      section: (json['rsdmc'] ?? (p <= 4 ? '上午' : (p <= 8 ? '下午' : '晚上')))
          .toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'period': period,
        'start': start,
        'end': end,
        'section': section,
      };

  factory PeriodTime.fromJson(Map<String, dynamic> json) => PeriodTime(
        period: (json['period'] as num?)?.toInt() ?? 1,
        start: (json['start'] ?? '08:20').toString(),
        end: (json['end'] ?? '09:05').toString(),
        section: (json['section'] ?? '上午').toString(),
      );

  static const List<PeriodTime> fjutDefaults = [
    PeriodTime(period: 1, start: '08:20', end: '09:05', section: '上午'),
    PeriodTime(period: 2, start: '09:15', end: '10:00', section: '上午'),
    PeriodTime(period: 3, start: '10:15', end: '11:00', section: '上午'),
    PeriodTime(period: 4, start: '11:05', end: '11:50', section: '上午'),
    PeriodTime(period: 5, start: '14:00', end: '14:45', section: '下午'),
    PeriodTime(period: 6, start: '14:55', end: '15:40', section: '下午'),
    PeriodTime(period: 7, start: '15:55', end: '16:40', section: '下午'),
    PeriodTime(period: 8, start: '16:50', end: '17:35', section: '下午'),
    PeriodTime(period: 9, start: '18:30', end: '19:15', section: '晚上'),
    PeriodTime(period: 10, start: '19:25', end: '20:10', section: '晚上'),
    PeriodTime(period: 11, start: '20:20', end: '21:05', section: '晚上'),
  ];
}

/// 考试安排记录（来自 `kscx_cxXsksxxIndex.html`）
class ExamItem {
  final String courseName;
  final String examName;
  final String rawTime; // 如 "第15周周3(2026-12-16) 14:20-16:20"
  final DateTime? startDateTime;
  final DateTime? endDateTime;
  final String location;
  final String campus;
  final String seatNumber;
  final String method;
  final String teacher;
  final String credit;
  final String xnm;
  final String xnmc;
  final String xqm;
  final String xqmmc;

  const ExamItem({
    required this.courseName,
    this.examName = '',
    required this.rawTime,
    this.startDateTime,
    this.endDateTime,
    this.location = '',
    this.campus = '',
    this.seatNumber = '',
    this.method = '',
    this.teacher = '',
    this.credit = '',
    this.xnm = '',
    this.xnmc = '',
    this.xqm = '',
    this.xqmmc = '',
  });

  bool isFinished(DateTime now) {
    final target = endDateTime ?? startDateTime;
    if (target == null) return false;
    return target.isBefore(now);
  }

  int? daysUntil(DateTime now) {
    if (startDateTime == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final examDay = DateTime(
      startDateTime!.year,
      startDateTime!.month,
      startDateTime!.day,
    );
    return examDay.difference(today).inDays;
  }

  String get semesterLabel {
    final yr = xnmc.isNotEmpty
        ? xnmc
        : (xnm.isNotEmpty ? '$xnm-${(int.tryParse(xnm) ?? 2026) + 1}' : '');
    final term = xqmmc.isNotEmpty
        ? '第$xqmmc学期'
        : (xqm == '12' ? '第2学期' : '第1学期');
    return yr.isEmpty ? term : '$yr $term';
  }

  static (DateTime?, DateTime?) _parseExamTime(String text) {
    final reg = RegExp(
      r'(\d{4}-\d{1,2}-\d{1,2})[^\d]*(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})',
    );
    final m = reg.firstMatch(text);
    if (m != null) {
      final dParts = m.group(1)!.split('-').map(int.parse).toList();
      final sParts = m.group(2)!.split(':').map(int.parse).toList();
      final eParts = m.group(3)!.split(':').map(int.parse).toList();
      return (
        DateTime(dParts[0], dParts[1], dParts[2], sParts[0], sParts[1]),
        DateTime(dParts[0], dParts[1], dParts[2], eParts[0], eParts[1]),
      );
    }
    final dateOnly = RegExp(r'(\d{4}-\d{1,2}-\d{1,2})').firstMatch(text);
    if (dateOnly != null) {
      final dParts = dateOnly.group(1)!.split('-').map(int.parse).toList();
      final dt = DateTime(dParts[0], dParts[1], dParts[2], 9, 0);
      return (dt, dt.add(const Duration(hours: 2)));
    }
    return (null, null);
  }

  factory ExamItem.fromJwJson(Map<String, dynamic> json) {
    final kssj = (json['kssj'] ?? '').toString().trim();
    final (sdt, edt) = _parseExamTime(kssj);
    String teacherRaw = (json['jsxx'] ?? '').toString().trim();
    if (teacherRaw.contains('/')) {
      teacherRaw = teacherRaw.split('/').last.trim();
    }
    return ExamItem(
      courseName: (json['kcmc'] ?? '未知课程').toString().trim(),
      examName: (json['ksmc'] ?? '').toString().trim(),
      rawTime: kssj.isEmpty ? '时间待定' : kssj,
      startDateTime: sdt,
      endDateTime: edt,
      location: (json['cdmc'] ?? '地点待定').toString().trim(),
      campus: (json['cdxqmc'] ?? json['xqmc'] ?? '').toString().trim(),
      seatNumber: (json['zwh'] ?? '').toString().trim(),
      method: (json['ksfs'] ?? '').toString().trim(),
      teacher: teacherRaw,
      credit: (json['xf'] ?? '').toString().trim(),
      xnm: (json['xnm'] ?? '').toString(),
      xnmc: (json['xnmc'] ?? json['xnmmc'] ?? '').toString(),
      xqm: (json['xqm'] ?? '').toString(),
      xqmmc: (json['xqmmc'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'courseName': courseName,
        'examName': examName,
        'rawTime': rawTime,
        'startDateTime': startDateTime?.toIso8601String(),
        'endDateTime': endDateTime?.toIso8601String(),
        'location': location,
        'campus': campus,
        'seatNumber': seatNumber,
        'method': method,
        'teacher': teacher,
        'credit': credit,
        'xnm': xnm,
        'xnmc': xnmc,
        'xqm': xqm,
        'xqmmc': xqmmc,
      };

  factory ExamItem.fromJson(Map<String, dynamic> json) => ExamItem(
        courseName: (json['courseName'] ?? '').toString(),
        examName: (json['examName'] ?? '').toString(),
        rawTime: (json['rawTime'] ?? '').toString(),
        startDateTime: json['startDateTime'] != null
            ? DateTime.tryParse(json['startDateTime'].toString())
            : null,
        endDateTime: json['endDateTime'] != null
            ? DateTime.tryParse(json['endDateTime'].toString())
            : null,
        location: (json['location'] ?? '').toString(),
        campus: (json['campus'] ?? '').toString(),
        seatNumber: (json['seatNumber'] ?? '').toString(),
        method: (json['method'] ?? '').toString(),
        teacher: (json['teacher'] ?? '').toString(),
        credit: (json['credit'] ?? '').toString(),
        xnm: (json['xnm'] ?? '').toString(),
        xnmc: (json['xnmc'] ?? '').toString(),
        xqm: (json['xqm'] ?? '').toString(),
        xqmmc: (json['xqmmc'] ?? '').toString(),
      );
}

/// 成绩记录（来自 `cjcx_cxXsgrcj.html`）
class GradeItem {
  final String courseName;
  final String courseCode;
  final String score; // 原始成绩，如 "87"、"优秀"
  final double? numericScore; // 百分制成绩 bfzcj
  final double? gpa; // 绩点 jd
  final double credit; // 学分 xf
  final String category; // 课程性质名称 kcxzmc
  final String examNature; // 考试性质 ksxz（正常考试 / 补考 / 重修）
  final String teacher; // 任课教师 jsxm
  final String department; // 开课学院 kkbmmc
  final bool isInvalid; // 成绩是否作废 cjsfzf == "是"
  final String xnm;
  final String xnmmc; // 如 "2025-2026"
  final String xqm;
  final String xqmmc; // 如 "1"

  const GradeItem({
    required this.courseName,
    this.courseCode = '',
    required this.score,
    this.numericScore,
    this.gpa,
    required this.credit,
    this.category = '',
    this.examNature = '',
    this.teacher = '',
    this.department = '',
    this.isInvalid = false,
    required this.xnm,
    required this.xnmmc,
    required this.xqm,
    required this.xqmmc,
  });

  String get semesterKey => '${xnm}_$xqm';

  String get semesterLabel {
    final yr = xnmmc.isNotEmpty
        ? xnmmc
        : '$xnm-${(int.tryParse(xnm) ?? 2025) + 1}';
    final term = xqmmc.isNotEmpty
        ? '第$xqmmc学期'
        : (xqm == '12' ? '第2学期' : '第1学期');
    return '$yr $term';
  }

  factory GradeItem.fromJwJson(Map<String, dynamic> json) {
    final cj = (json['cj'] ?? '').toString().trim();
    final bfz = double.tryParse((json['bfzcj'] ?? cj).toString().trim());
    final jd = double.tryParse((json['jd'] ?? '').toString().trim());
    final xf = double.tryParse((json['xf'] ?? '0').toString().trim()) ?? 0.0;
    return GradeItem(
      courseName: (json['kcmc'] ?? '未知课程').toString().trim(),
      courseCode: (json['kch'] ?? '').toString().trim(),
      score: cj,
      numericScore: bfz,
      gpa: jd,
      credit: xf,
      category: (json['kcxzmc'] ?? json['kclbmc'] ?? '').toString().trim(),
      examNature: (json['ksxz'] ?? '正常考试').toString().trim(),
      teacher: (json['jsxm'] ?? '').toString().trim(),
      department: (json['kkbmmc'] ?? '').toString().trim(),
      isInvalid: (json['cjsfzf'] ?? '否').toString().trim() == '是',
      xnm: (json['xnm'] ?? '').toString(),
      xnmmc: (json['xnmmc'] ?? '').toString(),
      xqm: (json['xqm'] ?? '').toString(),
      xqmmc: (json['xqmmc'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'courseName': courseName,
        'courseCode': courseCode,
        'score': score,
        'numericScore': numericScore,
        'gpa': gpa,
        'credit': credit,
        'category': category,
        'examNature': examNature,
        'teacher': teacher,
        'department': department,
        'isInvalid': isInvalid,
        'xnm': xnm,
        'xnmmc': xnmmc,
        'xqm': xqm,
        'xqmmc': xqmmc,
      };

  factory GradeItem.fromJson(Map<String, dynamic> json) => GradeItem(
        courseName: (json['courseName'] ?? '').toString(),
        courseCode: (json['courseCode'] ?? '').toString(),
        score: (json['score'] ?? '').toString(),
        numericScore: (json['numericScore'] as num?)?.toDouble(),
        gpa: (json['gpa'] as num?)?.toDouble(),
        credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
        category: (json['category'] ?? '').toString(),
        examNature: (json['examNature'] ?? '').toString(),
        teacher: (json['teacher'] ?? '').toString(),
        department: (json['department'] ?? '').toString(),
        isInvalid: json['isInvalid'] == true,
        xnm: (json['xnm'] ?? '').toString(),
        xnmmc: (json['xnmmc'] ?? '').toString(),
        xqm: (json['xqm'] ?? '').toString(),
        xqmmc: (json['xqmmc'] ?? '').toString(),
      );
}

/// 学生个人信息与当前学期校历元数据
class StudentProfile {
  final String studentId;
  final String name;
  final String className;
  final String major;
  final String currentXnm;
  final String currentXqm;
  final DateTime semesterStartMonday; // 第 1 周周一日期（离线动态算当前周）
  final int totalWeeks;
  final DateTime? lastSyncTime;

  const StudentProfile({
    this.studentId = '',
    this.name = '',
    this.className = '',
    this.major = '',
    this.currentXnm = '2026',
    this.currentXqm = '3',
    required this.semesterStartMonday,
    this.totalWeeks = 20,
    this.lastSyncTime,
  });

  /// 根据系统今日日期实时计算当前教学周（离线也会自动随每周一递增）
  int computeCurrentWeek(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(
      semesterStartMonday.year,
      semesterStartMonday.month,
      semesterStartMonday.day,
    );
    final diffDays = today.difference(start).inDays;
    if (diffDays < 0) return 1;
    final w = (diffDays ~/ 7) + 1;
    return w.clamp(1, totalWeeks);
  }

  String get currentSemesterLabel {
    final yr = int.tryParse(currentXnm) ?? 2026;
    final term = currentXqm == '12'
        ? '第2学期'
        : (currentXqm == '16' ? '第3学期' : '第1学期');
    return '$yr-${yr + 1}学年 $term';
  }

  Map<String, dynamic> toJson() => {
        'studentId': studentId,
        'name': name,
        'className': className,
        'major': major,
        'currentXnm': currentXnm,
        'currentXqm': currentXqm,
        'semesterStartMonday': semesterStartMonday.toIso8601String(),
        'totalWeeks': totalWeeks,
        'lastSyncTime': lastSyncTime?.toIso8601String(),
      };

  factory StudentProfile.fromJson(Map<String, dynamic> json) => StudentProfile(
        studentId: (json['studentId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        className: (json['className'] ?? '').toString(),
        major: (json['major'] ?? '').toString(),
        currentXnm: (json['currentXnm'] ?? '2026').toString(),
        currentXqm: (json['currentXqm'] ?? '3').toString(),
        semesterStartMonday: DateTime.tryParse(
              (json['semesterStartMonday'] ?? '').toString(),
            ) ??
            DateTime(2026, 9, 7),
        totalWeeks: (json['totalWeeks'] as num?)?.toInt() ?? 19,
        lastSyncTime: json['lastSyncTime'] != null
            ? DateTime.tryParse(json['lastSyncTime'].toString())
            : null,
      );
}

/// 随手待办备忘录条目（同步主页简略预览与桌面备忘小组件）
class MemoItem {
  final String id;
  final String title;
  final String dueLabel; // 如 "今天 17:00"、"周三"、""
  final bool isDone;
  final bool isPinned;
  final int createdAtMs;

  const MemoItem({
    required this.id,
    required this.title,
    this.dueLabel = '',
    this.isDone = false,
    this.isPinned = false,
    required this.createdAtMs,
  });

  MemoItem copyWith({
    String? title,
    String? dueLabel,
    bool? isDone,
    bool? isPinned,
  }) {
    return MemoItem(
      id: id,
      title: title ?? this.title,
      dueLabel: dueLabel ?? this.dueLabel,
      isDone: isDone ?? this.isDone,
      isPinned: isPinned ?? this.isPinned,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dueLabel': dueLabel,
        'isDone': isDone,
        'isPinned': isPinned,
        'createdAtMs': createdAtMs,
      };

  factory MemoItem.fromJson(Map<String, dynamic> json) => MemoItem(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        dueLabel: (json['dueLabel'] ?? '').toString(),
        isDone: json['isDone'] == true,
        isPinned: json['isPinned'] == true,
        createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      );
}

/// 自定义重要日程倒数日（「距离 XXX 还有多少天」）或自动同步的教务考试倒数
class CountdownItem {
  final String id;
  final String title; // 如 "英语六级笔试"
  final DateTime targetDate;
  final bool isPinned;
  final bool isAutoExam;
  final String subtitle;

  const CountdownItem({
    required this.id,
    required this.title,
    required this.targetDate,
    this.isPinned = false,
    this.isAutoExam = false,
    this.subtitle = '',
  });

  int daysRemaining(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(targetDate.year, targetDate.month, targetDate.day);
    return target.difference(today).inDays;
  }

  String get formattedDate =>
      '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';

  CountdownItem copyWith({
    String? title,
    DateTime? targetDate,
    bool? isPinned,
    bool? isAutoExam,
    String? subtitle,
  }) {
    return CountdownItem(
      id: id,
      title: title ?? this.title,
      targetDate: targetDate ?? this.targetDate,
      isPinned: isPinned ?? this.isPinned,
      isAutoExam: isAutoExam ?? this.isAutoExam,
      subtitle: subtitle ?? this.subtitle,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'targetDate': formattedDate,
        'isPinned': isPinned,
        'isAutoExam': isAutoExam,
        'subtitle': subtitle,
      };

  factory CountdownItem.fromJson(Map<String, dynamic> json) => CountdownItem(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        targetDate: DateTime.tryParse((json['targetDate'] ?? '').toString()) ??
            DateTime.now().add(const Duration(days: 7)),
        isPinned: json['isPinned'] == true,
        isAutoExam: json['isAutoExam'] == true,
        subtitle: (json['subtitle'] ?? '').toString(),
      );
}

/// 教务系统校历缓存（支持每年随教务置顶通知与学期起止时间自动更新）
class SchoolCalendarCache {
  final String title;
  final String noticeUrl;
  final String publishDate;
  final String semesterRangeText;
  final DateTime? semesterEndDate;
  final DateTime? syncedAt;

  const SchoolCalendarCache({
    this.title = '',
    this.noticeUrl = '',
    this.publishDate = '',
    this.semesterRangeText = '',
    this.semesterEndDate,
    this.syncedAt,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'noticeUrl': noticeUrl,
        'publishDate': publishDate,
        'semesterRangeText': semesterRangeText,
        'semesterEndDate': semesterEndDate?.toIso8601String(),
        'syncedAt': syncedAt?.toIso8601String(),
      };

  factory SchoolCalendarCache.fromJson(Map<String, dynamic> json) =>
      SchoolCalendarCache(
        title: (json['title'] ?? '').toString(),
        noticeUrl: (json['noticeUrl'] ?? '').toString(),
        publishDate: (json['publishDate'] ?? '').toString(),
        semesterRangeText: (json['semesterRangeText'] ?? '').toString(),
        semesterEndDate: json['semesterEndDate'] != null
            ? DateTime.tryParse(json['semesterEndDate'].toString())
            : null,
        syncedAt: json['syncedAt'] != null
            ? DateTime.tryParse(json['syncedAt'].toString())
            : null,
      );
}

/// 个人荣誉与证书档案条目（纯本地持久化，支持按学年归档并一键导出标准 Word .docx）
class AchievementItem {
  final String id;
  final String title;
  final String category; // 学科竞赛 / 技能证书 / 荣誉称号 / 志愿实践 / 科研专利 / 其他
  final String level; // 国家级 / 省级 / 市级 / 校级 / 院级 / 其他
  final DateTime date;
  final String academicYear; // 如 "2025-2026学年"
  final String note; // 证书编号、主办单位或备注
  final List<String> imagePaths; // 沙盒持久化的高清证明照片路径
  final int createdAtMs;

  const AchievementItem({
    required this.id,
    required this.title,
    this.category = '学科竞赛',
    this.level = '校级',
    required this.date,
    required this.academicYear,
    this.note = '',
    this.imagePaths = const [],
    required this.createdAtMs,
  });

  static const List<String> categories = [
    '学科竞赛',
    '技能证书',
    '荣誉称号',
    '志愿实践',
    '科研专利',
    '其他',
  ];

  static const List<String> levels = [
    '国家级',
    '省级',
    '市级',
    '校级',
    '院级',
    '其他',
  ];

  /// 依据获奖日期自动归属高校学年（9月~次年8月归属同一学年）
  static String inferAcademicYear(DateTime d) {
    final startYear = d.month >= 9 ? d.year : d.year - 1;
    return '$startYear-${startYear + 1}学年';
  }

  String get formattedDate =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  AchievementItem copyWith({
    String? title,
    String? category,
    String? level,
    DateTime? date,
    String? academicYear,
    String? note,
    List<String>? imagePaths,
  }) {
    return AchievementItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      level: level ?? this.level,
      date: date ?? this.date,
      academicYear: academicYear ?? this.academicYear,
      note: note ?? this.note,
      imagePaths: imagePaths ?? this.imagePaths,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'level': level,
        'date': formattedDate,
        'academicYear': academicYear,
        'note': note,
        'imagePaths': imagePaths,
        'createdAtMs': createdAtMs,
      };

  factory AchievementItem.fromJson(Map<String, dynamic> json) {
    final d =
        DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now();
    final rawImgs = json['imagePaths'];
    return AchievementItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: (json['category'] ?? '学科竞赛').toString(),
      level: (json['level'] ?? '校级').toString(),
      date: d,
      academicYear: (json['academicYear'] ?? '').toString().isNotEmpty
          ? json['academicYear'].toString()
          : inferAcademicYear(d),
      note: (json['note'] ?? '').toString(),
      imagePaths: rawImgs is List
          ? rawImgs.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [],
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 课表本地临时调课类型
enum CourseAdjustmentType {
  moveOnce('仅调整本次课程'),
  moveFromWeek('从本周起调整'),
  copyOnce('复制为一次补课'),
  cancelOnce('本次停课');

  final String label;
  const CourseAdjustmentType(this.label);
}

/// 独立的课表本地调课覆盖记录（不破坏原始教务同步数据，重同步后自动保留）
class CourseAdjustment {
  final String id;
  final String groupId; // 交换两门课时成对关联，便于一键撤销/恢复
  final String semesterKey; // "${xnm}_$xqm"，隔离不同学期
  final String sourceCourseId;
  final String courseFingerprint;
  final String courseName;
  final CourseAdjustmentType type;
  final int originWeek;
  final int originWeekday;
  final int originStartPeriod;
  final int originEndPeriod;
  final String originRoom;
  final int targetWeek;
  final int targetWeekday;
  final int targetStartPeriod;
  final int targetEndPeriod;
  final String targetRoom; // 空串表示沿用原教室
  final int createdAtMs;

  const CourseAdjustment({
    required this.id,
    this.groupId = '',
    required this.semesterKey,
    required this.sourceCourseId,
    required this.courseFingerprint,
    required this.courseName,
    required this.type,
    required this.originWeek,
    required this.originWeekday,
    required this.originStartPeriod,
    required this.originEndPeriod,
    this.originRoom = '',
    required this.targetWeek,
    required this.targetWeekday,
    required this.targetStartPeriod,
    required this.targetEndPeriod,
    this.targetRoom = '',
    required this.createdAtMs,
  });

  static const List<String> _dayLabels = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  String get originDisplay =>
      '${_dayLabels[(originWeekday - 1).clamp(0, 6)]} 第$originStartPeriod-$originEndPeriod节';

  String get targetDisplay =>
      '${_dayLabels[(targetWeekday - 1).clamp(0, 6)]} 第$targetStartPeriod-$targetEndPeriod节';

  String get scopeDisplay {
    switch (type) {
      case CourseAdjustmentType.moveOnce:
        return originWeek == targetWeek
            ? '仅第$originWeek周'
            : '第$originWeek周 → 第$targetWeek周';
      case CourseAdjustmentType.moveFromWeek:
        return '第$originWeek周起';
      case CourseAdjustmentType.copyOnce:
        return '第$targetWeek周临时补课';
      case CourseAdjustmentType.cancelOnce:
        return '第$originWeek周停课';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'semesterKey': semesterKey,
        'sourceCourseId': sourceCourseId,
        'courseFingerprint': courseFingerprint,
        'courseName': courseName,
        'type': type.name,
        'originWeek': originWeek,
        'originWeekday': originWeekday,
        'originStartPeriod': originStartPeriod,
        'originEndPeriod': originEndPeriod,
        'originRoom': originRoom,
        'targetWeek': targetWeek,
        'targetWeekday': targetWeekday,
        'targetStartPeriod': targetStartPeriod,
        'targetEndPeriod': targetEndPeriod,
        'targetRoom': targetRoom,
        'createdAtMs': createdAtMs,
      };

  factory CourseAdjustment.fromJson(Map<String, dynamic> json) {
    final typeStr = (json['type'] ?? 'moveOnce').toString();
    return CourseAdjustment(
      id: (json['id'] ?? '').toString(),
      groupId: (json['groupId'] ?? '').toString(),
      semesterKey: (json['semesterKey'] ?? '').toString(),
      sourceCourseId: (json['sourceCourseId'] ?? '').toString(),
      courseFingerprint: (json['courseFingerprint'] ?? '').toString(),
      courseName: (json['courseName'] ?? '').toString(),
      type: CourseAdjustmentType.values.firstWhere(
        (e) => e.name == typeStr,
        orElse: () => CourseAdjustmentType.moveOnce,
      ),
      originWeek: (json['originWeek'] as num?)?.toInt() ?? 1,
      originWeekday: (json['originWeekday'] as num?)?.toInt() ?? 1,
      originStartPeriod: (json['originStartPeriod'] as num?)?.toInt() ?? 1,
      originEndPeriod: (json['originEndPeriod'] as num?)?.toInt() ?? 2,
      originRoom: (json['originRoom'] ?? '').toString(),
      targetWeek: (json['targetWeek'] as num?)?.toInt() ?? 1,
      targetWeekday: (json['targetWeekday'] as num?)?.toInt() ?? 1,
      targetStartPeriod: (json['targetStartPeriod'] as num?)?.toInt() ?? 1,
      targetEndPeriod: (json['targetEndPeriod'] as num?)?.toInt() ?? 2,
      targetRoom: (json['targetRoom'] ?? '').toString(),
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}
