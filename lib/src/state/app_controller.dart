import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../data/quotes_data.dart';
import '../models/models.dart';
import '../services/fjut_sync_engine.dart';
import '../services/notification_widget_service.dart';
import '../storage/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/export_share_helper.dart';

class AppController extends ChangeNotifier {
  final LocalStorageService storage;
  final FjutSyncEngine syncEngine;
  final NotificationAndWidgetService notifyWidget;

  ThemeSettings _themeSettings;
  StudentProfile _profile;
  List<CourseItem> _courses;
  List<PracticeCourse> _practiceCourses;
  List<PeriodTime> _periods;
  List<ExamItem> _exams;
  List<GradeItem> _grades;
  PartnerScheduleBundle? _partnerBundle;

  String _username = '';
  String _password = '';
  bool _rememberPassword = true;

  bool _isSyncing = false;
  String _syncMessage = '';
  int _selectedWeek = 1;
  int _quoteOffset = 0;
  DailyQuote? _onlineQuote;
  bool _viewingPartnerInSchedule = false;

  /// 当检测到有新出分成绩时暂存队列，供 UI 层弹出出分喜报弹窗
  List<GradeItem> _pendingNewGradesPopup = const [];

  AppController({
    required this.storage,
    required this.syncEngine,
    required this.notifyWidget,
  })  : _themeSettings = storage.loadThemeSettings(),
        _profile = storage.loadProfile(),
        _courses = storage.loadCourses(),
        _practiceCourses = storage.loadPracticeCourses(),
        _periods = storage.loadPeriods(),
        _exams = storage.loadExams(),
        _grades = storage.loadGrades(),
        _partnerBundle = storage.loadPartnerBundle() {
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());
    syncEngine.onStatusUpdate = (msg) {
      _syncMessage = msg;
      notifyListeners();
    };
  }

  ThemeSettings get themeSettings => _themeSettings;
  StudentProfile get profile => _profile;
  List<CourseItem> get courses => _courses;
  List<PracticeCourse> get practiceCourses => _practiceCourses;
  List<PeriodTime> get periods => _periods;
  List<ExamItem> get exams => _exams;
  List<GradeItem> get grades => _grades;
  PartnerScheduleBundle? get partnerBundle => _partnerBundle;
  bool get viewingPartnerInSchedule =>
      _viewingPartnerInSchedule && _partnerBundle != null;

  List<GradeItem> consumePendingNewGrades() {
    final res = _pendingNewGradesPopup;
    _pendingNewGradesPopup = const [];
    return res;
  }

  String get username => _username;
  String get password => _password;
  bool get rememberPassword => _rememberPassword;
  bool get hasSavedData => _courses.isNotEmpty || _profile.name.isNotEmpty;
  bool get hasCredentials => _username.isNotEmpty && _password.isNotEmpty;

  bool get isSyncing => _isSyncing;
  String get syncMessage => _syncMessage;
  int get currentWeek => _profile.computeCurrentWeek(DateTime.now());
  int get selectedWeek => _selectedWeek;

  DailyQuote get todayQuote {
    if (_quoteOffset == 0 && _onlineQuote != null) {
      return _onlineQuote!;
    }
    return QuotesRepository.quoteForDate(DateTime.now(), offset: _quoteOffset);
  }

  static String _gradeSignature(GradeItem g) =>
      '${g.xnm}_${g.xqm}_${g.courseCode}_${g.courseName}_${g.score}';

  Future<void> initAsync() async {
    await notifyWidget.init();
    final (u, p, rem) = await storage.loadCredentials();
    _username = u;
    _password = p;
    _rememberPassword = rem;

    // 兼容从 v1.0.0 无缝覆盖升级：如果本地已有旧版缓存成绩但尚未建立已知指纹集，则先静默建立基线
    final existingKeys = storage.loadKnownGradeKeys();
    if (existingKeys == null && _grades.isNotEmpty) {
      await storage.saveKnownGradeKeys(_grades.map(_gradeSignature).toSet());
    }

    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    notifyListeners();
    _tryFetchOnlineDailyQuote();

    // 如果已记住密码且开启了新成绩提醒，启动后在后台静默检查一次是否有新成绩
    if (hasCredentials && hasSavedData && _themeSettings.notifyNewGrades) {
      _silentCheckGradesInBackground();
    }
  }

  Future<void> _silentCheckGradesInBackground() async {
    try {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (_isSyncing) return;
      final payload = await syncEngine.syncAll(
        username: _username,
        password: _password,
      );
      await _applySyncPayload(payload);
    } catch (_) {}
  }

  Future<void> _tryFetchOnlineDailyQuote() async {
    try {
      final resp = await http
          .get(Uri.parse('https://open.iciba.com/dsapi/'))
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final map = jsonDecode(utf8.decode(resp.bodyBytes));
        if (map is Map<String, dynamic>) {
          final en = (map['content'] ?? '').toString().trim();
          final zh = (map['note'] ?? '').toString().trim();
          if (en.isNotEmpty && zh.isNotEmpty) {
            _onlineQuote = DailyQuote(
              english: en,
              chinese: zh,
              author: 'Daily Selection',
            );
            await notifyWidget.syncDesktopWidget(
              prefs: storage.prefs,
              quote: todayQuote,
            );
            notifyListeners();
          }
        }
      }
    } catch (_) {}
  }

  void nextQuote() {
    _quoteOffset++;
    notifyWidget.syncDesktopWidget(prefs: storage.prefs, quote: todayQuote);
    notifyListeners();
  }

  void toggleViewingPartnerSchedule(bool viewPartner) {
    _viewingPartnerInSchedule = viewPartner && _partnerBundle != null;
    notifyListeners();
  }

  void selectWeek(int week) {
    _selectedWeek = week.clamp(1, _profile.totalWeeks);
    notifyListeners();
  }

  PeriodTime periodOf(int p) {
    return _periods.firstWhere(
      (e) => e.period == p,
      orElse: () => PeriodTime.fjutDefaults[
        (p - 1).clamp(0, PeriodTime.fjutDefaults.length - 1)
      ],
    );
  }

  // ---------------- 登录与全量同步（含新成绩检测） ----------------

  Future<void> loginAndSync({
    required String username,
    required String password,
    required bool rememberPassword,
  }) async {
    _isSyncing = true;
    _syncMessage = '正在连接学校 WebVPN...';
    notifyListeners();

    try {
      final payload = await syncEngine.syncAll(
        username: username.trim(),
        password: password,
      );

      _username = username.trim();
      _password = password;
      _rememberPassword = rememberPassword;
      await storage.saveCredentials(
        username: _username,
        password: _password,
        rememberPassword: _rememberPassword,
      );

      await _applySyncPayload(payload);
    } finally {
      _isSyncing = false;
      _syncMessage = '';
      notifyListeners();
    }
  }

  Future<void> _applySyncPayload(SyncPayload payload) async {
    // 比对检测是否有新发布的成绩
    final knownKeys = storage.loadKnownGradeKeys();
    if (knownKeys != null && knownKeys.isNotEmpty) {
      final freshGrades = payload.grades
          .where((g) => !knownKeys.contains(_gradeSignature(g)))
          .toList();
      if (freshGrades.isNotEmpty) {
        _pendingNewGradesPopup = freshGrades;
        if (_themeSettings.notifyNewGrades) {
          await notifyWidget.notifyNewGrades(freshGrades);
        }
      }
    }
    await storage.saveKnownGradeKeys(
      payload.grades.map(_gradeSignature).toSet(),
    );

    final customCourses = _courses.where((c) => c.isCustom).toList();
    _profile = payload.profile;
    _courses = [...payload.courses, ...customCourses];
    _practiceCourses = payload.practiceCourses;
    _periods = payload.periods;
    _exams = payload.exams;
    _grades = payload.grades;
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());

    await Future.wait([
      storage.saveProfile(_profile),
      storage.saveCourses(_courses),
      storage.savePracticeCourses(_practiceCourses),
      storage.savePeriods(_periods),
      storage.saveExams(_exams),
      storage.saveGrades(_grades),
    ]);

    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    await notifyWidget.rescheduleAcademicReminders(
      settings: _themeSettings,
      profile: _profile,
      courses: _courses,
      periods: _periods,
      exams: _exams,
    );
    notifyListeners();
  }

  Future<void> refreshData() async {
    if (_username.isEmpty || _password.isEmpty) {
      throw Exception('尚未保存登录密码，请前往“我的”页面重新登录');
    }
    await loginAndSync(
      username: _username,
      password: _password,
      rememberPassword: _rememberPassword,
    );
  }

  Future<void> switchSemester(String xnm, String xqm) async {
    if (_username.isEmpty || _password.isEmpty) {
      throw Exception('切换学期需要连接教务系统，请先登录账号');
    }
    _isSyncing = true;
    _syncMessage = '正在加载所选学期课表...';
    notifyListeners();
    try {
      final (newCourses, newPractices) = await syncEngine.fetchSemesterSchedule(
        username: _username,
        password: _password,
        xnm: xnm,
        xqm: xqm,
      );
      final customCourses = _courses.where((c) => c.isCustom).toList();
      _courses = [...newCourses, ...customCourses];
      _practiceCourses = newPractices;
      _profile = StudentProfile(
        studentId: _profile.studentId,
        name: _profile.name,
        className: _profile.className,
        major: _profile.major,
        currentXnm: xnm,
        currentXqm: xqm,
        semesterStartMonday: _profile.semesterStartMonday,
        totalWeeks: _profile.totalWeeks,
        lastSyncTime: DateTime.now(),
      );
      await storage.saveProfile(_profile);
      await storage.saveCourses(_courses);
      await storage.savePracticeCourses(_practiceCourses);
      await notifyWidget.syncDesktopWidget(
        prefs: storage.prefs,
        quote: todayQuote,
      );
    } finally {
      _isSyncing = false;
      _syncMessage = '';
      notifyListeners();
    }
  }

  Future<void> addCustomCourse(CourseItem course) async {
    _courses = [..._courses, course];
    await storage.saveCourses(_courses);
    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    notifyListeners();
  }

  Future<void> removeCourse(String id) async {
    _courses = _courses.where((c) => c.id != id).toList();
    await storage.saveCourses(_courses);
    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    notifyListeners();
  }

  Future<void> savePartnerSchedule(PartnerScheduleBundle bundle) async {
    _partnerBundle = bundle;
    await storage.savePartnerBundle(bundle);
    notifyListeners();
  }

  Future<void> clearPartnerSchedule() async {
    _partnerBundle = null;
    _viewingPartnerInSchedule = false;
    await storage.savePartnerBundle(null);
    notifyListeners();
  }

  Future<void> updateSemesterStartDate(DateTime newMonday) async {
    final aligned = newMonday.subtract(Duration(days: newMonday.weekday - 1));
    _profile = StudentProfile(
      studentId: _profile.studentId,
      name: _profile.name,
      className: _profile.className,
      major: _profile.major,
      currentXnm: _profile.currentXnm,
      currentXqm: _profile.currentXqm,
      semesterStartMonday: aligned,
      totalWeeks: _profile.totalWeeks,
      lastSyncTime: _profile.lastSyncTime,
    );
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());
    await storage.saveProfile(_profile);
    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    notifyListeners();
  }

  Future<void> updateThemeSettings(ThemeSettings next) async {
    final reminderChanged =
        next.notifyUpcomingClass != _themeSettings.notifyUpcomingClass ||
        next.notifyUpcomingExam != _themeSettings.notifyUpcomingExam;
    _themeSettings = next;
    await storage.saveThemeSettings(next);
    if (reminderChanged) {
      await notifyWidget.rescheduleAcademicReminders(
        settings: _themeSettings,
        profile: _profile,
        courses: _courses,
        periods: _periods,
        exams: _exams,
      );
    }
    notifyListeners();
  }

  Future<void> applyCustomBackgroundFile(
    String pickedPath, {
    required bool isVideo,
  }) async {
    final docDir = await getApplicationDocumentsDirectory();
    final ext = pickedPath.contains('.')
        ? pickedPath.substring(pickedPath.lastIndexOf('.'))
        : (isVideo ? '.mp4' : '.jpg');
    final targetPath =
        '${docDir.path}/custom_bg_${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(pickedPath).copy(targetPath);

    final oldPath = _themeSettings.customMediaPath;
    if (oldPath != null && oldPath != targetPath && File(oldPath).existsSync()) {
      try {
        await File(oldPath).delete();
      } catch (_) {}
    }

    await updateThemeSettings(
      _themeSettings.copyWith(
        bgType: isVideo ? DynamicBgType.customVideo : DynamicBgType.customImage,
        customMediaPath: targetPath,
      ),
    );
  }

  Future<void> logout({bool clearCache = false}) async {
    await syncEngine.logoutCookies();
    await storage.clearCredentials();
    _password = '';
    if (clearCache) {
      await storage.clearAllAcademicCache();
      _courses = const [];
      _practiceCourses = const [];
      _exams = const [];
      _grades = const [];
    }
    notifyListeners();
  }
}
