import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../data/quotes_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// 负责驱动：
/// 1. 安卓桌面小组件实时刷新（同步课程与每日名句）
/// 2. 成绩出分手机任务栏通知推送
/// 3. 上课前 15 分钟、考试前一天 20:00 的本地定时通知提醒
class NotificationAndWidgetService {
  static const MethodChannel _widgetChannel = MethodChannel(
    'edu.fjut.schedule/widget',
  );

  final FlutterLocalNotificationsPlugin _fln =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
    } catch (_) {}

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);
    await _fln.initialize(settings: initSettings);
    _initialized = true;
  }

  Future<bool> requestPermissionIfNeeded() async {
    await init();
    final androidImpl = _fln
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  /// 将当日名句及真实出处写入 SharedPreferences 并通知安卓桌面小组件立即重绘
  Future<void> syncDesktopWidget({
    required SharedPreferences prefs,
    required DailyQuote quote,
  }) async {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final subLine = quote.secondaryText.isNotEmpty
        ? '${quote.secondaryText} —— ${quote.source}'
        : '—— ${quote.source}';
    await prefs.setString('fjut_widget_quote_date', dateStr);
    await prefs.setString('fjut_widget_quote_en', quote.primaryText);
    await prefs.setString('fjut_widget_quote_zh', subLine);
    try {
      await _widgetChannel.invokeMethod('updateWidget');
    } catch (_) {}
  }

  /// 动态切换安卓桌面应用图标
  Future<void> switchLauncherIcon(String iconKey) async {
    try {
      await _widgetChannel.invokeMethod('setLauncherIcon', {'key': iconKey});
    } catch (_) {}
  }

  /// 发送新成绩出分任务栏通知
  Future<void> notifyNewGrades(List<GradeItem> newGrades) async {
    if (newGrades.isEmpty) return;
    await init();
    await requestPermissionIfNeeded();

    final first = newGrades.first;
    final title = newGrades.length == 1
        ? '新成绩出分：${first.courseName}'
        : '发现 ${newGrades.length} 门新成绩已发布！';
    final body = newGrades.length == 1
        ? '成绩：${first.score}（${first.credit}学分${first.gpa != null ? ' · 绩点 ${first.gpa!.toStringAsFixed(2)}' : ''}）'
        : newGrades
            .take(4)
            .map((g) => '${g.courseName} ${g.score}')
            .join('、');

    const androidDetails = AndroidNotificationDetails(
      'fjut_grade_alerts',
      '新成绩出分提醒',
      channelDescription: '当教务系统发布新的课程成绩时在通知栏提醒',
      importance: Importance.max,
      priority: Priority.high,
    );

    await _fln.show(
      id: 9001,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }

  /// 发送一条测试通知，便于用户确认通知栏权限正常
  Future<void> sendTestNotification() async {
    await init();
    await requestPermissionIfNeeded();
    const androidDetails = AndroidNotificationDetails(
      'fjut_grade_alerts',
      '新成绩出分提醒',
      channelDescription: '当教务系统发布新的课程成绩时在通知栏提醒',
      importance: Importance.max,
      priority: Priority.high,
    );
    await _fln.show(
      id: 9099,
      title: '不想上课 · 通知通道正常',
      body: '当新成绩发布或开启课前提醒时，您会在任务栏收到这样的通知~',
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }

  /// 根据开关状态，自动重排未来 7 天内的课前 15 分钟提醒与考前一天提醒
  Future<void> rescheduleAcademicReminders({
    required ThemeSettings settings,
    required StudentProfile profile,
    required List<CourseItem> courses,
    required List<PeriodTime> periods,
    required List<ExamItem> exams,
  }) async {
    await init();
    await _fln.cancelAll();

    if (!settings.notifyUpcomingClass && !settings.notifyUpcomingExam) {
      return;
    }
    await requestPermissionIfNeeded();

    final now = DateTime.now();
    int nextId = 1000;

    // 1. 未来 7 天课前 15 分钟通知
    if (settings.notifyUpcomingClass && courses.isNotEmpty) {
      const classDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          'fjut_class_reminders',
          '上课前提醒',
          channelDescription: '每节课开始前 15 分钟提醒课程与教室',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final date = DateTime(now.year, now.month, now.day).add(
          Duration(days: dayOffset),
        );
        final week = profile.computeCurrentWeek(date);
        final dayCourses = courses.where(
          (c) => c.isInWeek(week) && c.weekday == date.weekday,
        );
        for (final c in dayCourses) {
          final p = periods.firstWhere(
            (e) => e.period == c.startPeriod,
            orElse: () => PeriodTime.fjutDefaults[
              (c.startPeriod - 1).clamp(0, PeriodTime.fjutDefaults.length - 1)
            ],
          );
          final parts = p.start.split(':');
          if (parts.length < 2) continue;
          final classStart = DateTime(
            date.year,
            date.month,
            date.day,
            int.tryParse(parts[0]) ?? 8,
            int.tryParse(parts[1]) ?? 20,
          );
          final remindTime = classStart.subtract(const Duration(minutes: 15));
          if (remindTime.isAfter(now) && nextId < 1120) {
            try {
              await _fln.zonedSchedule(
                id: nextId++,
                title: '15分钟后上课：${c.name}',
                body: [
                  '${p.start} 第${c.startPeriod}-${c.endPeriod}节',
                  if (c.room.isNotEmpty) '教室：${c.room}',
                  if (c.teacher.isNotEmpty) c.teacher,
                ].join(' · '),
                scheduledDate: tz.TZDateTime.from(remindTime, tz.local),
                notificationDetails: classDetails,
                androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              );
            } catch (_) {}
          }
        }
      }
    }

    // 2. 考试前一天 20:00 提醒
    if (settings.notifyUpcomingExam && exams.isNotEmpty) {
      const examDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          'fjut_exam_reminders',
          '考前温馨提醒',
          channelDescription: '考试前一天晚上提醒考场与座位号',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      int examId = 2000;
      for (final exam in exams) {
        final sdt = exam.startDateTime;
        if (sdt == null) continue;
        final eve = DateTime(sdt.year, sdt.month, sdt.day - 1, 20, 0);
        if (eve.isAfter(now) && examId < 2050) {
          try {
            await _fln.zonedSchedule(
              id: examId++,
              title: '明日考试提醒：${exam.courseName}',
              body: [
                exam.rawTime,
                exam.location,
                if (exam.seatNumber.isNotEmpty) '座位号 ${exam.seatNumber}',
              ].join(' · '),
              scheduledDate: tz.TZDateTime.from(eve, tz.local),
              notificationDetails: examDetails,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
          } catch (_) {}
        }
      }
    }
  }
}
