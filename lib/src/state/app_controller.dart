import 'dart:io';
import 'package:flutter/material.dart';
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
  List<PartnerScheduleBundle> _partnerList;

  String _username = '';
  String _password = '';
  bool _rememberPassword = true;

  bool _isSyncing = false;
  String _syncMessage = '';
  int _selectedWeek = 1;
  int _quoteOffset = 0;
  int? _viewingPartnerIndex;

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
        _partnerList = storage.loadPartnerList() {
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
  List<PartnerScheduleBundle> get partnerList => _partnerList;

  PartnerScheduleBundle? get activeViewingPartner {
    final idx = _viewingPartnerIndex;
    if (idx == null || idx < 0 || idx >= _partnerList.length) return null;
    return _partnerList[idx];
  }

  bool get viewingPartnerInSchedule => activeViewingPartner != null;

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

  /// 四大类别等比例精选名句（均含真实作品/作者出处）
  DailyQuote get todayQuote =>
      QuotesRepository.quoteForDate(DateTime.now(), offset: _quoteOffset);

  static String _gradeSignature(GradeItem g) =>
      '${g.xnm}_${g.xqm}_${g.courseCode}_${g.courseName}_${g.score}';

  Future<void> initAsync() async {
    await notifyWidget.init();
    final (u, p, rem) = await storage.loadCredentials();
    _username = u;
    _password = p;
    _rememberPassword = rem;

    final existingKeys = storage.loadKnownGradeKeys();
    if (existingKeys == null && _grades.isNotEmpty) {
      await storage.saveKnownGradeKeys(_grades.map(_gradeSignature).toSet());
    }

    await notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
    );
    notifyListeners();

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

  void nextQuote() {
    _quoteOffset++;
    notifyWidget.syncDesktopWidget(prefs: storage.prefs, quote: todayQuote);
    notifyListeners();
  }

  void selectViewingPartnerIndex(int? index) {
    if (index == null || index < 0 || index >= _partnerList.length) {
      _viewingPartnerIndex = null;
    } else {
      _viewingPartnerIndex = index;
    }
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

  Future<void> addPartnerSchedule(PartnerScheduleBundle bundle) async {
    final existingIdx = _partnerList.indexWhere(
      (e) => e.nickname == bundle.nickname,
    );
    final updated = [..._partnerList];
    if (existingIdx >= 0) {
      updated[existingIdx] = bundle;
    } else {
      updated.add(bundle);
    }
    _partnerList = updated.take(8).toList();
    await storage.savePartnerList(_partnerList);
    notifyListeners();
  }

  Future<void> removePartnerScheduleAt(int index) async {
    if (index < 0 || index >= _partnerList.length) return;
    final updated = [..._partnerList]..removeAt(index);
    _partnerList = updated;
    if (_viewingPartnerIndex == index) {
      _viewingPartnerIndex = null;
    } else if (_viewingPartnerIndex != null && _viewingPartnerIndex! > index) {
      _viewingPartnerIndex = _viewingPartnerIndex! - 1;
    }
    await storage.savePartnerList(_partnerList);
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
    final iconChanged = next.launcherIconKey != _themeSettings.launcherIconKey;

    _themeSettings = next;
    await storage.saveThemeSettings(next);

    if (iconChanged) {
      await notifyWidget.switchLauncherIcon(next.launcherIconKey);
    }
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
        : (isVideo ? '.mp4' : '.png');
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

  Future<void> applyCustomAvatarFile(String croppedPath) async {
    final docDir = await getApplicationDocumentsDirectory();
    final targetPath =
        '${docDir.path}/custom_avatar_${DateTime.now().millisecondsSinceEpoch}.png';
    await File(croppedPath).copy(targetPath);

    final oldPath = _themeSettings.customAvatarPath;
    if (oldPath != null && oldPath != targetPath && File(oldPath).existsSync()) {
      try {
        await File(oldPath).delete();
      } catch (_) {}
    }

    await updateThemeSettings(
      _themeSettings.copyWith(customAvatarPath: targetPath),
    );
  }

  Future<void> resetCustomAvatar() async {
    await updateThemeSettings(_themeSettings.copyWith(clearCustomAvatar: true));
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
