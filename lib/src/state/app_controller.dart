import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../data/quotes_data.dart';
import '../data/vocab_data.dart';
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
  List<MemoItem> _memos;
  List<CountdownItem> _countdowns;
  SchoolCalendarCache? _schoolCalendar;
  Set<String> _masteredWords;

  String _username = '';
  String _password = '';
  bool _rememberPassword = true;

  bool _isSyncing = false;
  String _syncMessage = '';
  int _selectedWeek = 1;
  int _quoteOffset = 0;
  int _wordBatchOffset = 0;
  int _currentWordIndex = 0;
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
        _partnerList = storage.loadPartnerList(),
        _memos = storage.loadMemos(),
        _countdowns = storage.loadCountdowns(),
        _schoolCalendar = storage.loadSchoolCalendar(),
        _masteredWords = storage.loadMasteredWords() {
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
  List<MemoItem> get memos => _memos;
  List<CountdownItem> get countdowns => _countdowns;
  SchoolCalendarCache? get schoolCalendar => _schoolCalendar;
  Set<String> get masteredWords => _masteredWords;
  int get currentWordIndex => _currentWordIndex;

  List<VocabWord> get todayWords => VocabRepository.wordsForDate(
        DateTime.now(),
        _themeSettings.wordBook,
        _themeSettings.dailyWordCount,
        batchOffset: _wordBatchOffset,
      );

  VocabWord? get activeTodayWord {
    final list = todayWords;
    if (list.isEmpty) return null;
    final idx = _currentWordIndex.clamp(0, list.length - 1);
    return list[idx];
  }

  String _wordMasterKey(VocabWord word) =>
      '${_themeSettings.wordBook.name}:${word.word.toLowerCase()}';

  bool isWordMastered(VocabWord word) =>
      _masteredWords.contains(_wordMasterKey(word));

  int get currentWordBookTotal =>
      VocabRepository.totalCountFor(_themeSettings.wordBook);

  int get currentWordBookMasteredCount {
    final prefix = '${_themeSettings.wordBook.name}:';
    return _masteredWords.where((k) => k.startsWith(prefix)).length;
  }

  /// 合并用户自定义倒数日 + 未结束的教务考试（当 autoExamCountdown 开启时）
  List<CountdownItem> get mergedActiveCountdowns {
    final now = DateTime.now();
    final combined = <CountdownItem>[...sortedActiveCountdowns];
    if (_themeSettings.autoExamCountdown) {
      for (final exam in _exams) {
        final sdt = exam.startDateTime;
        if (sdt == null) continue;
        final target = DateTime(sdt.year, sdt.month, sdt.day);
        final item = CountdownItem(
          id: 'auto_exam_${exam.courseName}_${exam.rawTime}',
          title: exam.courseName,
          targetDate: target,
          isPinned: false,
          isAutoExam: true,
          subtitle: [
            exam.rawTime,
            exam.location,
            if (exam.seatNumber.isNotEmpty) '座${exam.seatNumber}',
          ].where((e) => e.isNotEmpty).join(' · '),
        );
        if (item.daysRemaining(now) >= 0) {
          combined.add(item);
        }
      }
      combined.sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        final cmp = a.daysRemaining(now).compareTo(b.daysRemaining(now));
        if (cmp != 0) return cmp;
        if (a.isAutoExam != b.isAutoExam) return a.isAutoExam ? 1 : -1;
        return a.title.compareTo(b.title);
      });
    }
    return combined;
  }

  List<MemoItem> get sortedPendingMemos {
    final list = _memos.where((m) => !m.isDone).toList()
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.createdAtMs.compareTo(a.createdAtMs);
      });
    return list;
  }

  List<CountdownItem> get sortedActiveCountdowns {
    final now = DateTime.now();
    final list = _countdowns.where((c) => c.daysRemaining(now) >= 0).toList()
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return a.daysRemaining(now).compareTo(b.daysRemaining(now));
      });
    return list;
  }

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

  Future<void> _syncWidget() {
    return notifyWidget.syncDesktopWidget(
      prefs: storage.prefs,
      quote: todayQuote,
      settings: _themeSettings,
      todayWord: activeTodayWord,
    );
  }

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

    if (_themeSettings.dailyCardMode == DailyCardMode.word) {
      await VocabRepository.ensureLoaded(_themeSettings.wordBook);
    } else {
      // 后台静默预热默认词库，切换时瞬时可用
      VocabRepository.ensureLoaded(_themeSettings.wordBook).then((_) {
        notifyListeners();
      });
    }

    await _syncWidget();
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
    _syncWidget();
    notifyListeners();
  }

  void nextWord() {
    final len = todayWords.length;
    if (len <= 0) return;
    _currentWordIndex = (_currentWordIndex + 1) % len;
    _syncWidget();
    notifyListeners();
  }

  void prevWord() {
    final len = todayWords.length;
    if (len <= 0) return;
    _currentWordIndex = (_currentWordIndex - 1 + len) % len;
    _syncWidget();
    notifyListeners();
  }

  void nextWordBatch() {
    _wordBatchOffset++;
    _currentWordIndex = 0;
    _syncWidget();
    notifyListeners();
  }

  Future<void> toggleWordMastered(VocabWord word) async {
    final key = _wordMasterKey(word);
    final updated = Set<String>.from(_masteredWords);
    if (updated.contains(key)) {
      updated.remove(key);
    } else {
      updated.add(key);
    }
    _masteredWords = updated;
    await storage.saveMasteredWords(_masteredWords);
    notifyListeners();
  }

  Future<void> refreshSchoolCalendarOnly() async {
    if (_username.isEmpty || _password.isEmpty) {
      throw Exception('尚未保存登录凭据，请前往“我的”页面重新登录后再刷新校历');
    }
    final latest = await syncEngine.refreshSchoolCalendarOnly(
      username: _username,
      password: _password,
      fallbackXnm: _profile.currentXnm,
    );
    _schoolCalendar = latest;
    await storage.saveSchoolCalendar(latest);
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
    if (payload.schoolCalendar != null) {
      _schoolCalendar = payload.schoolCalendar;
    }
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());

    await Future.wait([
      storage.saveProfile(_profile),
      storage.saveCourses(_courses),
      storage.savePracticeCourses(_practiceCourses),
      storage.savePeriods(_periods),
      storage.saveExams(_exams),
      storage.saveGrades(_grades),
      if (_schoolCalendar != null) storage.saveSchoolCalendar(_schoolCalendar!),
    ]);

    await _syncWidget();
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
      await _syncWidget();
    } finally {
      _isSyncing = false;
      _syncMessage = '';
      notifyListeners();
    }
  }

  Future<void> addCustomCourse(CourseItem course) async {
    _courses = [..._courses, course];
    await storage.saveCourses(_courses);
    await _syncWidget();
    notifyListeners();
  }

  Future<void> removeCourse(String id) async {
    _courses = _courses.where((c) => c.id != id).toList();
    await storage.saveCourses(_courses);
    await _syncWidget();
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
    await _syncWidget();
    notifyListeners();
  }

  Future<void> updateThemeSettings(ThemeSettings next) async {
    final reminderChanged =
        next.notifyUpcomingClass != _themeSettings.notifyUpcomingClass ||
        next.notifyUpcomingExam != _themeSettings.notifyUpcomingExam ||
        next.classRemindMinutes != _themeSettings.classRemindMinutes ||
        next.classRemindRing != _themeSettings.classRemindRing ||
        next.mutedRemindCourseIds.length !=
            _themeSettings.mutedRemindCourseIds.length ||
        !next.mutedRemindCourseIds.containsAll(
          _themeSettings.mutedRemindCourseIds,
        );
    final iconChanged = next.launcherIconKey != _themeSettings.launcherIconKey;
    final dailyCardChanged =
        next.dailyCardMode != _themeSettings.dailyCardMode ||
        next.wordBook != _themeSettings.wordBook ||
        next.dailyWordCount != _themeSettings.dailyWordCount;
    final wordBookChanged = next.wordBook != _themeSettings.wordBook;

    _themeSettings = next;
    if (wordBookChanged) {
      _wordBatchOffset = 0;
      _currentWordIndex = 0;
    } else if (dailyCardChanged) {
      _currentWordIndex = 0;
    }
    await storage.saveThemeSettings(next);

    if (iconChanged) {
      await notifyWidget.switchLauncherIcon(next.launcherIconKey);
    }
    if (next.dailyCardMode == DailyCardMode.word &&
        (dailyCardChanged || !VocabRepository.isLoaded(next.wordBook))) {
      await VocabRepository.ensureLoaded(next.wordBook);
    }
    if (dailyCardChanged) {
      await _syncWidget();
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

  /// 从桌面小组件勾选完成后回到前台时同步刷新内存待办列表
  Future<void> reloadMemosFromDisk() async {
    await storage.prefs.reload();
    _memos = storage.loadMemos();
    _countdowns = storage.loadCountdowns();
    notifyListeners();
  }

  Future<void> addMemo({
    required String title,
    String dueLabel = '',
    bool isPinned = false,
  }) async {
    final item = MemoItem(
      id: 'm_${DateTime.now().microsecondsSinceEpoch}',
      title: title.trim(),
      dueLabel: dueLabel.trim(),
      isDone: false,
      isPinned: isPinned,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _memos = [item, ..._memos];
    await storage.saveMemos(_memos);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> toggleMemoDone(String id) async {
    _memos = _memos
        .map((m) => m.id == id ? m.copyWith(isDone: !m.isDone) : m)
        .toList();
    await storage.saveMemos(_memos);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> toggleMemoPin(String id) async {
    _memos = _memos
        .map((m) => m.id == id ? m.copyWith(isPinned: !m.isPinned) : m)
        .toList();
    await storage.saveMemos(_memos);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> deleteMemo(String id) async {
    _memos = _memos.where((m) => m.id != id).toList();
    await storage.saveMemos(_memos);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> clearCompletedMemos() async {
    _memos = _memos.where((m) => !m.isDone).toList();
    await storage.saveMemos(_memos);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> addCountdown({
    required String title,
    required DateTime targetDate,
    bool isPinned = false,
  }) async {
    final nextList = isPinned
        ? _countdowns.map((c) => c.copyWith(isPinned: false)).toList()
        : [..._countdowns];
    final item = CountdownItem(
      id: 'cd_${DateTime.now().microsecondsSinceEpoch}',
      title: title.trim(),
      targetDate: DateTime(targetDate.year, targetDate.month, targetDate.day),
      isPinned: isPinned,
    );
    _countdowns = [item, ...nextList];
    await storage.saveCountdowns(_countdowns);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> toggleCountdownPin(String id) async {
    _countdowns = _countdowns.map((c) {
      if (c.id == id) return c.copyWith(isPinned: !c.isPinned);
      return c.copyWith(isPinned: false);
    }).toList();
    await storage.saveCountdowns(_countdowns);
    await notifyWidget.refreshWidgetsOnly();
    notifyListeners();
  }

  Future<void> deleteCountdown(String id) async {
    _countdowns = _countdowns.where((c) => c.id != id).toList();
    await storage.saveCountdowns(_countdowns);
    await notifyWidget.refreshWidgetsOnly();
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
