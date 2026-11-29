import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';

/// 室友/好友分享课表数据包
class PartnerScheduleBundle {
  final String nickname;
  final DateTime semesterStartMonday;
  final List<CourseItem> courses;

  const PartnerScheduleBundle({
    required this.nickname,
    required this.semesterStartMonday,
    required this.courses,
  });

  Map<String, dynamic> toJson() => {
        'n': nickname,
        's': semesterStartMonday.toIso8601String().substring(0, 10),
        'c': courses
            .map(
              (e) => {
                'm': e.name,
                'r': e.room,
                't': e.teacher,
                'd': e.weekday,
                'sp': e.startPeriod,
                'ep': e.endPeriod,
                'w': e.weeksText,
                'wl': e.weeks,
              },
            )
            .toList(),
      };

  factory PartnerScheduleBundle.fromJson(Map<String, dynamic> json) {
    final startStr = (json['s'] ?? '2026-09-07').toString();
    final rawList = json['c'] is List ? json['c'] as List<dynamic> : const [];
    int idx = 0;
    return PartnerScheduleBundle(
      nickname: (json['n'] ?? '我的好友').toString(),
      semesterStartMonday: DateTime.tryParse(startStr) ?? DateTime(2026, 9, 7),
      courses: rawList.whereType<Map<String, dynamic>>().map((m) {
        idx++;
        final wl = m['wl'] is List
            ? (m['wl'] as List).map((x) => (x as num).toInt()).toList()
            : <int>[];
        return CourseItem(
          id: 'partner_$idx',
          name: (m['m'] ?? '').toString(),
          room: (m['r'] ?? '').toString(),
          teacher: (m['t'] ?? '').toString(),
          weekday: (m['d'] as num?)?.toInt() ?? 1,
          startPeriod: (m['sp'] as num?)?.toInt() ?? 1,
          endPeriod: (m['ep'] as num?)?.toInt() ?? 2,
          weeksText: (m['w'] ?? '').toString(),
          weeks: wl,
          xnm: '2026',
          xqm: '3',
        );
      }).toList(),
    );
  }
}

class ExportAndShareHelper {
  static const String _tokenPrefix = '【不想上课课表口令】';

  /// 将当前课表压缩编码为一段可直接粘贴到微信/QQ的短口令
  static String encodePartnerToken({
    required String nickname,
    required DateTime semesterStartMonday,
    required List<CourseItem> courses,
  }) {
    final bundle = PartnerScheduleBundle(
      nickname: nickname.trim().isEmpty ? '福理同学' : nickname.trim(),
      semesterStartMonday: semesterStartMonday,
      courses: courses,
    );
    final rawBytes = utf8.encode(jsonEncode(bundle.toJson()));
    final compressed = gzip.encode(rawBytes);
    return '$_tokenPrefix${base64UrlEncode(compressed)}';
  }

  static PartnerScheduleBundle decodePartnerToken(String rawInput) {
    String cleaned = rawInput.trim();
    final idx = cleaned.indexOf(_tokenPrefix);
    if (idx >= 0) {
      cleaned = cleaned.substring(idx + _tokenPrefix.length).trim();
    }
    cleaned = cleaned.split(RegExp(r'\s+')).first.trim();
    final compressed = base64Url.decode(base64Url.normalize(cleaned));
    final jsonStr = utf8.decode(gzip.decode(compressed));
    return PartnerScheduleBundle.fromJson(
      jsonDecode(jsonStr) as Map<String, dynamic>,
    );
  }

  /// 生成标准 RFC 5545 `.ics` 日历文件（含全学期每节课与考试安排，带提前15分钟提醒）并调起系统分享/导入日历
  static Future<void> exportAndShareIcs({
    required StudentProfile profile,
    required List<CourseItem> courses,
    required List<PeriodTime> periods,
    required List<ExamItem> exams,
  }) async {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//FJUT//Buxiangshangke Schedule v1.1//CN')
      ..writeln('CALSCALE:GREGORIAN')
      ..writeln('X-WR-CALNAME:不想上课-${profile.currentSemesterLabel}')
      ..writeln('X-WR-TIMEZONE:Asia/Shanghai');

    String fmtLocal(DateTime dt) {
      String two(int n) => n.toString().padLeft(2, '0');
      return '${dt.year}${two(dt.month)}${two(dt.day)}T${two(dt.hour)}${two(dt.minute)}00';
    }

    String esc(String s) =>
        s.replaceAll(',', r'\,').replaceAll(';', r'\;').replaceAll('\n', r'\n');

    int uidSeq = 1;
    for (final c in courses) {
      final sp = periods.firstWhere(
        (e) => e.period == c.startPeriod,
        orElse: () => PeriodTime.fjutDefaults[
          (c.startPeriod - 1).clamp(0, PeriodTime.fjutDefaults.length - 1)
        ],
      );
      final ep = periods.firstWhere(
        (e) => e.period == c.endPeriod,
        orElse: () => PeriodTime.fjutDefaults[
          (c.endPeriod - 1).clamp(0, PeriodTime.fjutDefaults.length - 1)
        ],
      );
      final sParts = sp.start.split(':');
      final eParts = ep.end.split(':');
      final sh = int.tryParse(sParts.first) ?? 8;
      final sm = int.tryParse(sParts.last) ?? 20;
      final eh = int.tryParse(eParts.first) ?? 10;
      final em = int.tryParse(eParts.last) ?? 0;

      for (final w in c.weeks) {
        if (w < 1 || w > 25) continue;
        final dayDate = profile.semesterStartMonday.add(
          Duration(days: (w - 1) * 7 + (c.weekday - 1)),
        );
        final dtStart = DateTime(dayDate.year, dayDate.month, dayDate.day, sh, sm);
        final dtEnd = DateTime(dayDate.year, dayDate.month, dayDate.day, eh, em);

        buf
          ..writeln('BEGIN:VEVENT')
          ..writeln('UID:fjut_course_${uidSeq++}@buxiangshangke.fjut')
          ..writeln('DTSTART:${fmtLocal(dtStart)}')
          ..writeln('DTEND:${fmtLocal(dtEnd)}')
          ..writeln('SUMMARY:${esc(c.name)}')
          ..writeln('LOCATION:${esc(c.room)}')
          ..writeln(
            'DESCRIPTION:${esc('第$w周 · 第${c.startPeriod}-${c.endPeriod}节 · ${c.teacher}')}',
          )
          ..writeln('BEGIN:VALARM')
          ..writeln('TRIGGER:-PT15M')
          ..writeln('ACTION:DISPLAY')
          ..writeln('DESCRIPTION:即将上课：${esc(c.name)}')
          ..writeln('END:VALARM')
          ..writeln('END:VEVENT');
      }
    }

    for (final ex in exams) {
      if (ex.startDateTime == null) continue;
      final s = ex.startDateTime!;
      final e = ex.endDateTime ?? s.add(const Duration(hours: 2));
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:fjut_exam_${uidSeq++}@buxiangshangke.fjut')
        ..writeln('DTSTART:${fmtLocal(s)}')
        ..writeln('DTEND:${fmtLocal(e)}')
        ..writeln('SUMMARY:[考试] ${esc(ex.courseName)}')
        ..writeln(
          'LOCATION:${esc('${ex.location}${ex.seatNumber.isNotEmpty ? ' 座位${ex.seatNumber}' : ''}')}',
        )
        ..writeln('DESCRIPTION:${esc(ex.rawTime)}')
        ..writeln('END:VEVENT');
    }

    buf.writeln('END:VCALENDAR');

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/不想上课_福理课表日历.ics');
    await file.writeAsString(buf.toString(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/calendar')],
        subject: '不想上课 · 课表与考试日历',
        text: '选择“日历”应用打开即可一键导入整学期课程与考试提醒',
      ),
    );
  }

  /// 将周课表组件渲染为高清 PNG 图片并调起系统分享/保存相册面板
  static Future<void> exportRepaintBoundaryAsImage({
    required GlobalKey boundaryKey,
    required int weekNumber,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('课表画面尚未渲染完成，请稍后再试');
    }
    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('生成课表图片失败');
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/不想上课_第${weekNumber}周课表.png');
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        subject: '不想上课 · 第$weekNumber周课表',
      ),
    );
  }
}
