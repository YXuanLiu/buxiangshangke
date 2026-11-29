import 'package:buxiangshangke/src/models/models.dart';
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
}
