import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:buxiangshangke/src/models/models.dart';
import 'package:buxiangshangke/src/utils/campus_location_helper.dart';
import 'package:buxiangshangke/src/utils/docx_export_helper.dart';
import 'package:buxiangshangke/src/utils/schedule_resolver.dart';
import 'package:buxiangshangke/src/utils/week_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WeekParser 完整解析福建理工大学正方 V9 复杂周次格式', () {
    expect(WeekParser.parseWeeks('2周'), [2]);
    expect(WeekParser.parseWeeks('5-7周(单)'), [5, 7]);
    expect(WeekParser.parseWeeks('10-12周(双)'), [10, 12]);
    expect(
      WeekParser.parseWeeks('1-3周,6-9周,11-13周(单)'),
      [1, 2, 3, 6, 7, 8, 9, 11, 13],
    );
    expect(
      WeekParser.parseWeeks('3-5周(单),6-8周,10周'),
      [3, 5, 6, 7, 8, 10],
    );
  });

  test('校历周次与考试时间解析验证', () {
    final profile = StudentProfile(semesterStartMonday: DateTime(2026, 9, 7));
    expect(profile.computeCurrentWeek(DateTime(2026, 11, 29)), 12);

    final exam = ExamItem.fromJwJson({
      'kcmc': '线性代数I',
      'kssj': '第15周周3(2026-12-16) 14:20-16:20',
      'cdmc': '大教－西1',
      'zwh': '36',
      'ksfs': '笔试',
    });
    expect(exam.startDateTime, DateTime(2026, 12, 16, 14, 20));
    expect(exam.endDateTime, DateTime(2026, 12, 16, 16, 20));
    expect(exam.seatNumber, '36');
  });

  test('ScheduleResolver 本地调课、单双周、跨周、停课与跨学期隔离回归验证', () {
    final c1 = CourseItem(
      id: '2026_3_C1_J1_2_3_4',
      name: '水力学',
      courseCode: 'C1',
      room: '博学7-205',
      weekday: 2,
      startPeriod: 3,
      endPeriod: 4,
      weeksText: '1-15周(单)',
      weeks: const [1, 3, 5, 7, 9, 11, 13, 15],
      xnm: '2026',
      xqm: '3',
    );

    // 1. 仅调第7周到周四7-8节 + 停课第9周 + 异学期调课应被隔离
    final adjustments = [
      CourseAdjustment(
        id: 'a1',
        semesterKey: '2026_3',
        sourceCourseId: c1.id,
        courseFingerprint: c1.stableFingerprint,
        courseName: c1.name,
        type: CourseAdjustmentType.moveOnce,
        originWeek: 7,
        originWeekday: 2,
        originStartPeriod: 3,
        originEndPeriod: 4,
        targetWeek: 7,
        targetWeekday: 4,
        targetStartPeriod: 7,
        targetEndPeriod: 8,
        targetRoom: '至真C201',
        createdAtMs: 100,
      ),
      CourseAdjustment(
        id: 'a2',
        semesterKey: '2026_3',
        sourceCourseId: c1.id,
        courseFingerprint: c1.stableFingerprint,
        courseName: c1.name,
        type: CourseAdjustmentType.cancelOnce,
        originWeek: 9,
        originWeekday: 2,
        originStartPeriod: 3,
        originEndPeriod: 4,
        targetWeek: 9,
        targetWeekday: 2,
        targetStartPeriod: 3,
        targetEndPeriod: 4,
        createdAtMs: 200,
      ),
      CourseAdjustment(
        id: 'other_sem',
        semesterKey: '2025_12',
        sourceCourseId: c1.id,
        courseFingerprint: c1.stableFingerprint,
        courseName: c1.name,
        type: CourseAdjustmentType.cancelOnce,
        originWeek: 5,
        originWeekday: 2,
        originStartPeriod: 3,
        originEndPeriod: 4,
        targetWeek: 5,
        targetWeekday: 2,
        targetStartPeriod: 3,
        targetEndPeriod: 4,
        createdAtMs: 300,
      ),
    ];

    final res = ScheduleResolver.resolve(
      rawCourses: [c1],
      adjustments: adjustments,
      semesterKey: '2026_3',
      totalWeeks: 20,
    );

    final orig = res.effectiveCourses.firstWhere((c) => !c.isLocallyAdjusted);
    final moved = res.effectiveCourses.firstWhere((c) => c.isLocallyAdjusted);
    expect(orig.weeks.contains(5), true); // 异学期调课不得影响本学期
    expect(orig.weeks.contains(7), false); // 第7周已移走
    expect(orig.weeks.contains(9), false); // 第9周已停课
    expect(moved.weeks, [7]);
    expect(moved.weekday, 4);
    expect(moved.startPeriod, 7);
    expect(moved.endPeriod, 8);
    expect(moved.room, '至真C201');

    // 2. 重同步后若 course id 变更但指纹不变，依然可靠回溯保留调课
    final resynced = c1.copyWith(id: '2026_3_C1_NEW_JXB_2_3_4');
    final res2 = ScheduleResolver.resolve(
      rawCourses: [resynced],
      adjustments: adjustments,
      semesterKey: '2026_3',
      totalWeeks: 20,
    );
    expect(res2.orphanedAdjustments, isEmpty);
    expect(res2.effectiveCourses.any((c) => c.isLocallyAdjusted), true);
  });

  test('标准 Word (.docx) 荣誉档案导出与学年归属验证', () async {
    expect(AchievementItem.inferAcademicYear(DateTime(2026, 3, 15)), '2025-2026学年');
    expect(AchievementItem.inferAcademicYear(DateTime(2026, 10, 1)), '2026-2027学年');

    final profile = StudentProfile(
      studentId: '3240000001',
      name: '测试同学',
      className: '给排水2401',
      major: '给排水科学与工程',
      semesterStartMonday: DateTime(2026, 9, 7),
    );
    final item = AchievementItem(
      id: 'ach_1',
      title: '全国大学生数学建模竞赛 & 省级二等奖',
      category: '学科竞赛',
      level: '省级',
      date: DateTime(2026, 11, 20),
      academicYear: '2026-2027学年',
      note: '证书编号 <2026-001>',
      createdAtMs: 1,
    );

    final bytes = await DocxExportHelper.buildAchievementsDocxBytes(
      profile: profile,
      scopeTitle: '2026-2027学年',
      items: [item],
    );
    expect(bytes.length, greaterThan(500));
    expect(bytes[0], 0x50); // ZIP 'P'
    expect(bytes[1], 0x4B); // ZIP 'K'

    final zip = ZipDecoder().decodeBytes(bytes);
    final names = zip.files.map((f) => f.name).toSet();
    expect(names.contains('[Content_Types].xml'), true);
    expect(names.contains('_rels/.rels'), true);
    expect(names.contains('word/document.xml'), true);
    expect(names.contains('word/_rels/document.xml.rels'), true);

    final docFile = zip.files.firstWhere((f) => f.name == 'word/document.xml');
    final docXml = utf8.decode(docFile.content as List<int>);
    expect(docXml.contains('测试同学'), true);
    expect(docXml.contains('全国大学生数学建模竞赛 &amp; 省级二等奖'), true);
    expect(docXml.contains('&lt;2026-001&gt;'), true);
  });

  test('福建理工大学教学楼位置解析验证', () {
    final north = CampusLocationHelper.resolve('博学7-205');
    expect(north.campusName, '旗山北校区');
    expect(north.buildingName, '博学 7 号楼');

    final zhizhen = CampusLocationHelper.resolve('至真C302');
    expect(zhizhen.buildingName, '至真楼 C 区');

    final south = CampusLocationHelper.resolve('南教A201', campus: '旗山南校区');
    expect(south.campusName, '旗山南校区');
  });
}
