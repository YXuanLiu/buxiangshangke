import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../data/quotes_data.dart';
import '../data/vocab_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/room_shortener.dart';

/// 负责驱动：
/// 1. 安卓双桌面小组件实时刷新（课程名句微件 + 待办倒数微件）
/// 2. 成绩出分手机任务栏通知推送
/// 3. 精细化课前提醒（支持按课程/单节课勾选、自定义提前分钟数、响铃/静音独立通道）与考前一天提醒
/// 4. 调起原生 FileProvider 覆盖安装 APK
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

  /// 将当日名句或单词写入 SharedPreferences 并通知全部安卓桌面小组件重绘
  Future<void> syncDesktopWidget({
    required SharedPreferences prefs,
    required DailyQuote quote,
    ThemeSettings? settings,
    VocabWord? todayWord,
  }) async {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final mode = settings?.dailyCardMode ?? DailyCardMode.quote;
    await prefs.setString('fjut_widget_daily_mode', mode.name);
    await prefs.setString('fjut_widget_quote_date', dateStr);

    if (mode == DailyCardMode.word && todayWord != null) {
      final bookCode = settings?.wordBook.shortCode ?? 'CET-4';
      await prefs.setString(
        'fjut_widget_quote_en',
        '[$bookCode] ${todayWord.word} ${todayWord.phonetic}'.trim(),
      );
      await prefs.setString(
        'fjut_widget_quote_zh',
        '${todayWord.pos} ${todayWord.meaning}'.trim(),
      );
    } else {
      final subLine = quote.secondaryText.isNotEmpty
          ? '${quote.secondaryText} —— ${quote.source}'
          : '—— ${quote.source}';
      await prefs.setString('fjut_widget_quote_en', quote.primaryText);
      await prefs.setString('fjut_widget_quote_zh', subLine);
    }
    await refreshWidgetsOnly();
  }

  Future<void> refreshWidgetsOnly() async {
    try {
      await _widgetChannel.invokeMethod('updateWidget');
    } catch (_) {}
  }

  /// 通知 Android 原生刷新或关闭动态锁屏课程卡片（纯原生调度，不唤醒 Flutter 引擎）
  Future<void> syncLockscreenCard({
    required ThemeSettings settings,
    required bool isDark,
  }) async {
    try {
      await _widgetChannel.invokeMethod('syncLockscreenCard', {
        'enabled': settings.lockscreenCardEnabled,
        'seedColor': settings.effectiveSeedColor.toARGB32(),
        'presetKey': settings.presetKey,
        'themeMode': settings.themeMode.name,
        'isDark': isDark,
        'leadMinutes': settings.lockscreenLeadMinutes,
        'showNextCourse': settings.lockscreenShowNextCourse,
        'showProgress': settings.lockscreenShowProgress,
        'showDayEnd': settings.lockscreenShowDayEnd,
        'privacyMode': settings.lockscreenPrivacyMode,
      });
    } catch (_) {}
  }

  /// 一键发送指定状态的锁屏卡片真实系统测试通知（用于用户真机验收）
  Future<bool> sendLockscreenPreviewNotification({
    required String stateKey,
    required ThemeSettings settings,
    required bool isDark,
  }) async {
    await init();
    await requestPermissionIfNeeded();
    try {
      final res = await _widgetChannel.invokeMethod<bool>(
        'sendLockscreenPreview',
        {
          'state': stateKey,
          'seedColor': settings.effectiveSeedColor.toARGB32(),
          'isDark': isDark,
          'showNextCourse': settings.lockscreenShowNextCourse,
          'showProgress': settings.lockscreenShowProgress,
          'privacyMode': settings.lockscreenPrivacyMode,
        },
      );
      return res == true;
    } catch (_) {
      return false;
    }
  }

  /// 跳转系统通知权限设置页（便于引导部分厂商手机开启锁屏显示）
  Future<void> openSystemNotificationSettings() async {
    try {
      await _widgetChannel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  /// 配置 Android 原生 WorkManager 后台定时静默查分任务
  Future<void> syncBackgroundGradeChecker({
    required bool enabled,
    required int intervalHours,
    String? username,
    String? password,
  }) async {
    try {
      await _widgetChannel.invokeMethod('syncBgGradeCheck', {
        'enabled': enabled && intervalHours > 0,
        'intervalHours': intervalHours.clamp(4, 24),
        'username': username ?? '',
        'password': password ?? '',
      });
    } catch (_) {}
  }

  /// 将最新有效 WebView Cookie 快照同步给原生后台查分 Worker
  Future<void> syncWebViewCookiesForBgCheck() async {
    try {
      await _widgetChannel.invokeMethod('syncWebViewCookies');
    } catch (_) {}
  }

  /// 动态切换安卓桌面应用图标
  Future<void> switchLauncherIcon(String iconKey) async {
    try {
      await _widgetChannel.invokeMethod('setLauncherIcon', {'key': iconKey});
    } catch (_) {}
  }

  /// 调起安卓原生系统安装器安装已下载的 APK（返回 LAUNCHED 或 NEED_PERMISSION）
  static Future<String> installDownloadedApk(String apkPath) async {
    final res = await _widgetChannel.invokeMethod<String>(
      'installApk',
      {'path': apkPath},
    );
    return res ?? 'LAUNCHED';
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

  /// 发送一条测试通知（跟随当前响铃/静音偏好）
  Future<void> sendTestNotification({bool playSound = true}) async {
    await init();
    await requestPermissionIfNeeded();
    final androidDetails = playSound
        ? const AndroidNotificationDetails(
            'fjut_class_ring_v2',
            '课前响铃提醒',
            channelDescription: '上课前响铃与震动提醒',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
          )
        : const AndroidNotificationDetails(
            'fjut_class_silent_v2',
            '课前静音提醒',
            channelDescription: '上课前静默通知栏提醒（不响铃）',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: false,
            enableVibration: false,
          );
    await _fln.show(
      id: 9099,
      title: playSound ? '不想上课 · 响铃提醒测试' : '不想上课 · 静音提醒测试',
      body: playSound
          ? '当前已开启响铃发声，课前将按设定时间准时提醒您~'
          : '当前为静音通知模式，仅在任务栏显示而不发出铃声~',
      notificationDetails: NotificationDetails(android: androidDetails),
    );
  }

  /// 根据精细化规则重排未来 7 天内的课前提醒与考前一天提醒
  /// 注意：按 ID 段精准取消，绝不误删独立的原生动态锁屏课程卡片通知（ID=7701）
  Future<void> rescheduleAcademicReminders({
    required ThemeSettings settings,
    required StudentProfile profile,
    required List<CourseItem> courses,
    required List<PeriodTime> periods,
    required List<ExamItem> exams,
    Map<String, String> adjustedToOriginCourseId = const {},
  }) async {
    await init();
    final pending = await _fln.pendingNotificationRequests();
    for (final req in pending) {
      if ((req.id >= 1000 && req.id < 1200) ||
          (req.id >= 2000 && req.id < 2100)) {
        await _fln.cancel(id: req.id);
      }
    }

    if (!settings.notifyUpcomingClass && !settings.notifyUpcomingExam) {
      return;
    }
    await requestPermissionIfNeeded();

    final now = DateTime.now();
    int nextId = 1000;

    // 1. 未来 7 天精细化课前提醒（支持按单节课过滤 + 自定义分钟 + 响铃/静音分通道）
    if (settings.notifyUpcomingClass && courses.isNotEmpty) {
      final leadMinutes = settings.classRemindMinutes.clamp(1, 180);
      final ring = settings.classRemindRing;
      final mutedIds = settings.mutedRemindCourseIds;

      final classDetails = NotificationDetails(
        android: ring
            ? const AndroidNotificationDetails(
                'fjut_class_ring_v2',
                '课前响铃提醒',
                channelDescription: '上课前响铃与震动提醒课程与教室',
                importance: Importance.max,
                priority: Priority.high,
                playSound: true,
                enableVibration: true,
              )
            : const AndroidNotificationDetails(
                'fjut_class_silent_v2',
                '课前静音提醒',
                channelDescription: '上课前静默通知栏提醒（不响铃）',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                playSound: false,
                enableVibration: false,
              ),
      );

      for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
        final date = DateTime(now.year, now.month, now.day).add(
          Duration(days: dayOffset),
        );
        final week = profile.computeCurrentWeek(date);
        final dayCourses = courses.where((c) {
          if (!c.isInWeek(week) || c.weekday != date.weekday) return false;
          if (mutedIds.contains(c.id)) return false;
          final originId = adjustedToOriginCourseId[c.id];
          if (originId != null && mutedIds.contains(originId)) return false;
          return true;
        });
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
          final remindTime = classStart.subtract(
            Duration(minutes: leadMinutes),
          );
          if (remindTime.isAfter(now) && nextId < 1150) {
            final shortRoom = RoomShortener.shorten(c.room);
            try {
              await _fln.zonedSchedule(
                id: nextId++,
                title: '$leadMinutes分钟后上课：${c.name}',
                body: [
                  '${p.start} 第${c.startPeriod}-${c.endPeriod}节',
                  if (shortRoom.isNotEmpty) '@$shortRoom',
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
