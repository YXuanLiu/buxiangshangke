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
import '../utils/schedule_resolver.dart';

class AppController extends ChangeNotifier {
  final LocalStorageService storage;
  final FjutSyncEngine syncEngine;
  final NotificationAndWidgetService notifyWidget;

  ThemeSettings _themeSettings;
  StudentProfile _profile;
  List<CourseItem> _rawCourses;
  List<CourseItem> _effectiveCourses = const [];
  List<CourseAdjustment> _courseAdjustments;
  List<CourseAdjustment> _orphanedAdjustments = const [];
  List<PracticeCourse> _practiceCourses;
  List<PeriodTime> _periods;
  List<ExamItem> _exams;
  List<GradeItem> _grades;
  List<PartnerScheduleBundle> _partnerList;
  List<MemoItem> _memos;
  List<CountdownItem> _countdowns;
  List<AchievementItem> _achievements;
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
  bool _lastPlatformIsDark = false;

  List<GradeItem> _pendingNewGradesPopup = const [];

  AppController({
    required this.storage,
    required this.syncEngine,
    required this.notifyWidget,
  })  : _themeSettings = storage.loadThemeSettings(),
        _profile = storage.loadProfile(),
        _rawCourses = storage.loadCourses(),
        _courseAdjustments = storage.loadCourseAdjustments(),
        _practiceCourses = storage.loadPracticeCourses(),
        _periods = storage.loadPeriods(),
        _exams = storage.loadExams(),
        _grades = storage.loadGrades(),
        _partnerList = storage.loadPartnerList(),
        _memos = storage.loadMemos(),
        _countdowns = storage.loadCountdowns(),
        _achievements = storage.loadAchievements(),
        _schoolCalendar = storage.loadSchoolCalendar(),
        _masteredWords = storage.loadMasteredWords() {
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());
    _rebuildEffectiveCourses();
    syncEngine.onStatusUpdate = (msg) {
      _syncMessage = msg;
      notifyListeners();
    };
  }

  ThemeSettings get themeSettings => _themeSettings;
  StudentProfile get profile => _profile;
  /// 合并本地临时调课后的最终有效课表（全 App、微件、提醒与锁屏卡片共用单一数据源）
  List<CourseItem> get courses => _effectiveCourses;
  List<CourseItem> get rawCourses => _rawCourses;
  List<CourseAdjustment> get courseAdjustments => _courseAdjustments;
  List<CourseAdjustment> get orphanedAdjustments => _orphanedAdjustments;
  List<PracticeCourse> get practiceCourses => _practiceCourses;
  List<PeriodTime> get periods => _periods;
  List<ExamItem> get exams => _exams;
  List<GradeItem> get grades => _grades;
  List<PartnerScheduleBundle> get partnerList => _partnerList;
  List<MemoItem> get memos => _memos;
  List<CountdownItem> get countdowns => _countdowns;
  List<AchievementItem> get achievements => _achievements;
  SchoolCalendarCache? get schoolCalendar => _schoolCalendar;
  Set<String> get masteredWords => _masteredWords;
  int get currentWordIndex => _currentWordIndex;

  String get currentSemesterKey =>
      '${_profile.currentXnm}_${_profile.currentXqm}';

  List<CourseAdjustment> get currentSemesterAdjustments => _courseAdjustments
      .where((a) => a.semesterKey == currentSemesterKey)
      .toList()
    ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));

  bool get effectiveDarkMode {
    if (_themeSettings.themeMode == ThemeMode.dark) return true;
    if (_themeSettings.themeMode == ThemeMode.light) return false;
    return _lastPlatformIsDark;
  }

  void updatePlatformBrightness(Brightness b) {
    final nextDark = b == Brightness.dark;
    if (_lastPlatformIsDark != nextDark) {
      _lastPlatformIsDark = nextDark;
      if (_themeSettings.lockscreenCardEnabled &&
          _themeSettings.themeMode == ThemeMode.system) {
        notifyWidget.syncLockscreenCard(
          settings: _themeSettings,
          isDark: effectiveDarkMode,
        );
      }
    }
  }

  void _rebuildEffectiveCourses() {
    final res = ScheduleResolver.resolve(
      rawCourses: _rawCourses,
      adjustments: _courseAdjustments,
      semesterKey: currentSemesterKey,
      totalWeeks: _profile.totalWeeks,
    );
    _effectiveCourses = res.effectiveCourses;
    _orphanedAdjustments = res.orphanedAdjustments;
  }

  Map<String, String> _buildAdjustedToOriginIdMap() {
    final map = <String, String>{};
    for (final a in _courseAdjustments) {
      if (a.semesterKey == currentSemesterKey) {
        map['adj_${a.id}'] = a.sourceCourseId;
      }
    }
    return map;
  }

  Future<void> _syncEffectiveOutputs({bool rescheduleReminders = true}) async {
    _rebuildEffectiveCourses();
    await storage.saveEffectiveCourses(_effectiveCourses);
    await _syncWidget();
    if (rescheduleReminders) {
      await notifyWidget.rescheduleAcademicReminders(
        settings: _themeSettings,
        profile: _profile,
        courses: _effectiveCourses,
        periods: _periods,
        exams: _exams,
        adjustedToOriginCourseId: _buildAdjustedToOriginIdMap(),
      );
    }
    await notifyWidget.syncLockscreenCard(
      settings: _themeSettings,
      isDark: effectiveDarkMode,
    );
  }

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
  bool get hasSavedData => _rawCourses.isNotEmpty || _profile.name.isNotEmpty;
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

    await storage.saveEffectiveCourses(_effectiveCourses);
    await _syncWidget();
    notifyListeners();

    // 原生锁屏卡片与后台定时查分延迟至首帧渲染后异步同步，确保启动路径零阻塞
    Future<void>.delayed(const Duration(milliseconds: 600), () async {
      try {
        await notifyWidget.syncLockscreenCard(
          settings: _themeSettings,
          isDark: effectiveDarkMode,
        );
      } catch (_) {}
      try {
        await notifyWidget.syncBackgroundGradeChecker(
          enabled: hasCredentials && _themeSettings.notifyNewGrades,
          intervalHours: _themeSettings.bgGradeCheckHours,
          username: _username,
          password: _password,
        );
      } catch (_) {}
    });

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

    final customCourses = _rawCourses.where((c) => c.isCustom).toList();
    _profile = payload.profile;
    _rawCourses = [...payload.courses, ...customCourses];
    _practiceCourses = payload.practiceCourses;
    _periods = payload.periods;
    _exams = payload.exams;
    _grades = payload.grades;
    if (payload.schoolCalendar != null) {
      _schoolCalendar = payload.schoolCalendar;
    }
    _selectedWeek = _profile.computeCurrentWeek(DateTime.now());
    _rebuildEffectiveCourses();

    await Future.wait([
      storage.saveProfile(_profile),
      storage.saveCourses(_rawCourses),
      storage.saveEffectiveCourses(_effectiveCourses),
      storage.savePracticeCourses(_practiceCourses),
      storage.savePeriods(_periods),
      storage.saveExams(_exams),
      storage.saveGrades(_grades),
      if (_schoolCalendar != null) storage.saveSchoolCalendar(_schoolCalendar!),
    ]);

    await notifyWidget.syncWebViewCookiesForBgCheck();
    await notifyWidget.syncBackgroundGradeChecker(
      enabled: hasCredentials && _themeSettings.notifyNewGrades,
      intervalHours: _themeSettings.bgGradeCheckHours,
      username: _username,
      password: _password,
    );
    await _syncEffectiveOutputs();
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
      final customCourses = _rawCourses.where((c) => c.isCustom).toList();
      _rawCourses = [...newCourses, ...customCourses];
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
      await storage.saveCourses(_rawCourses);
      await storage.savePracticeCourses(_practiceCourses);
      await _syncEffectiveOutputs();
    } finally {
      _isSyncing = false;
      _syncMessage = '';
      notifyListeners();
    }
  }

  Future<void> addCustomCourse(CourseItem course) async {
    _rawCourses = [..._rawCourses, course];
    await storage.saveCourses(_rawCourses);
    await _syncEffectiveOutputs();
    notifyListeners();
  }

  Future<void> removeCourse(String id) async {
    _rawCourses = _rawCourses.where((c) => c.id != id).toList();
    await storage.saveCourses(_rawCourses);
    await _syncEffectiveOutputs();
    notifyListeners();
  }

  /// 查找一条有效课程背后的原始课程（若该课程本身由调课生成，自动回溯原始源课程）
  CourseItem _resolveSourceCourse(CourseItem effectiveCourse) {
    if (effectiveCourse.isLocallyAdjusted) {
      final adj = _courseAdjustments.where(
        (a) => a.id == effectiveCourse.adjustmentId,
      );
      if (adj.isNotEmpty) {
        final origId = adj.first.sourceCourseId;
        final found = _rawCourses.where((c) => c.id == origId);
        if (found.isNotEmpty) return found.first;
      }
    }
    return effectiveCourse;
  }

  /// 应用单条本地调课/补课/停课记录，返回新记录 ID（可用于快捷撤销）
  Future<String> applyCourseAdjustment({
    required CourseItem course,
    required CourseAdjustmentType type,
    required int originWeek,
    required int targetWeek,
    required int targetWeekday,
    required int targetStartPeriod,
    required int targetEndPeriod,
    String targetRoom = '',
  }) async {
    final source = _resolveSourceCourse(course);
    final updated = List<CourseAdjustment>.from(_courseAdjustments);

    // 若拖动的是已经调过一次的课程且为单次移动/停课，替换该条旧调整避免重叠套娃
    if (course.isLocallyAdjusted &&
        (type == CourseAdjustmentType.moveOnce ||
            type == CourseAdjustmentType.cancelOnce)) {
      updated.removeWhere((a) => a.id == course.adjustmentId);
    }

    final id = 'adj_${DateTime.now().microsecondsSinceEpoch}';
    final adj = CourseAdjustment(
      id: id,
      semesterKey: currentSemesterKey,
      sourceCourseId: source.id,
      courseFingerprint: source.stableFingerprint,
      courseName: source.name,
      type: type,
      originWeek: originWeek,
      originWeekday: course.weekday,
      originStartPeriod: course.startPeriod,
      originEndPeriod: course.endPeriod,
      originRoom: course.room,
      targetWeek: targetWeek,
      targetWeekday: targetWeekday,
      targetStartPeriod: targetStartPeriod,
      targetEndPeriod: targetEndPeriod,
      targetRoom: targetRoom.trim(),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    updated.add(adj);
    _courseAdjustments = updated;
    await storage.saveCourseAdjustments(_courseAdjustments);
    await _syncEffectiveOutputs();
    notifyListeners();
    return id;
  }

  /// 交换两门课程本次（单周）的上课时间，返回成对 groupId 便于一键撤销
  Future<String> swapTwoCoursesOnce({
    required CourseItem first,
    required CourseItem second,
    required int firstWeek,
    required int secondWeek,
    String firstNewRoom = '',
    String secondNewRoom = '',
  }) async {
    final srcA = _resolveSourceCourse(first);
    final srcB = _resolveSourceCourse(second);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final groupId = 'swap_${DateTime.now().microsecondsSinceEpoch}';

    final updated = List<CourseAdjustment>.from(_courseAdjustments);
    if (first.isLocallyAdjusted) {
      updated.removeWhere((a) => a.id == first.adjustmentId);
    }
    if (second.isLocallyAdjusted) {
      updated.removeWhere((a) => a.id == second.adjustmentId);
    }

    updated.add(
      CourseAdjustment(
        id: '${groupId}_a',
        groupId: groupId,
        semesterKey: currentSemesterKey,
        sourceCourseId: srcA.id,
        courseFingerprint: srcA.stableFingerprint,
        courseName: srcA.name,
        type: CourseAdjustmentType.moveOnce,
        originWeek: firstWeek,
        originWeekday: first.weekday,
        originStartPeriod: first.startPeriod,
        originEndPeriod: first.endPeriod,
        originRoom: first.room,
        targetWeek: secondWeek,
        targetWeekday: second.weekday,
        targetStartPeriod: second.startPeriod,
        targetEndPeriod: second.endPeriod,
        targetRoom: firstNewRoom.trim(),
        createdAtMs: nowMs,
      ),
    );
    updated.add(
      CourseAdjustment(
        id: '${groupId}_b',
        groupId: groupId,
        semesterKey: currentSemesterKey,
        sourceCourseId: srcB.id,
        courseFingerprint: srcB.stableFingerprint,
        courseName: srcB.name,
        type: CourseAdjustmentType.moveOnce,
        originWeek: secondWeek,
        originWeekday: second.weekday,
        originStartPeriod: second.startPeriod,
        originEndPeriod: second.endPeriod,
        originRoom: second.room,
        targetWeek: firstWeek,
        targetWeekday: first.weekday,
        targetStartPeriod: first.startPeriod,
        targetEndPeriod: first.endPeriod,
        targetRoom: secondNewRoom.trim(),
        createdAtMs: nowMs + 1,
      ),
    );

    _courseAdjustments = updated;
    await storage.saveCourseAdjustments(_courseAdjustments);
    await _syncEffectiveOutputs();
    notifyListeners();
    return groupId;
  }

  /// 撤销/恢复单条或成对交换的调课记录
  Future<void> revertAdjustment(String idOrGroupId) async {
    final target = _courseAdjustments.where(
      (a) => a.id == idOrGroupId || a.groupId == idOrGroupId,
    );
    if (target.isEmpty) return;
    final groupIds = target
        .map((a) => a.groupId)
        .where((g) => g.isNotEmpty)
        .toSet();
    _courseAdjustments = _courseAdjustments.where((a) {
      if (a.id == idOrGroupId) return false;
      if (groupIds.isNotEmpty && groupIds.contains(a.groupId)) return false;
      return true;
    }).toList();
    await storage.saveCourseAdjustments(_courseAdjustments);
    await _syncEffectiveOutputs();
    notifyListeners();
  }

  /// 恢复本学期全部本地调课记录（保留用户自行添加的自定义课程）
  Future<void> revertAllCurrentSemesterAdjustments() async {
    _courseAdjustments = _courseAdjustments
        .where((a) => a.semesterKey != currentSemesterKey)
        .toList();
    await storage.saveCourseAdjustments(_courseAdjustments);
    await _syncEffectiveOutputs();
    notifyListeners();
  }

  CourseAdjustment? findAdjustmentById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final a in _courseAdjustments) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// 荣誉与证书证明图片持久化至 App 沙盒目录
  Future<String> copyAchievementImageToSandbox(String pickedPath) async {
    final docDir = await getApplicationDocumentsDirectory();
    final achDir = Directory('${docDir.path}/achievements');
    if (!achDir.existsSync()) {
      await achDir.create(recursive: true);
    }
    final ext = pickedPath.contains('.')
        ? pickedPath.substring(pickedPath.lastIndexOf('.'))
        : '.jpg';
    final targetPath =
        '${achDir.path}/cert_${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(pickedPath).copy(targetPath);
    return targetPath;
  }

  Future<void> upsertAchievement(AchievementItem item) async {
    final idx = _achievements.indexWhere((e) => e.id == item.id);
    final updated = List<AchievementItem>.from(_achievements);
    if (idx >= 0) {
      updated[idx] = item;
    } else {
      updated.insert(0, item);
    }
    _achievements = updated;
    await storage.saveAchievements(_achievements);
    notifyListeners();
  }

  Future<void> deleteAchievement(String id) async {
    final removed = _achievements.where((e) => e.id == id).toList();
    _achievements = _achievements.where((e) => e.id != id).toList();
    await storage.saveAchievements(_achievements);
    for (final item in removed) {
      for (final path in item.imagePaths) {
        try {
          final f = File(path);
          if (f.existsSync()) await f.delete();
        } catch (_) {}
      }
    }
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
    await _syncEffectiveOutputs();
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
    final lockscreenChanged =
        next.lockscreenCardEnabled != _themeSettings.lockscreenCardEnabled ||
        next.lockscreenLeadMinutes != _themeSettings.lockscreenLeadMinutes ||
        next.lockscreenShowNextCourse !=
            _themeSettings.lockscreenShowNextCourse ||
        next.lockscreenShowProgress != _themeSettings.lockscreenShowProgress ||
        next.lockscreenShowDayEnd != _themeSettings.lockscreenShowDayEnd ||
        next.lockscreenPrivacyMode != _themeSettings.lockscreenPrivacyMode ||
        next.presetKey != _themeSettings.presetKey ||
        next.customSeedValue != _themeSettings.customSeedValue ||
        next.themeMode != _themeSettings.themeMode;
    final bgGradeChanged =
        next.notifyNewGrades != _themeSettings.notifyNewGrades ||
        next.bgGradeCheckHours != _themeSettings.bgGradeCheckHours;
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
        courses: _effectiveCourses,
        periods: _periods,
        exams: _exams,
        adjustedToOriginCourseId: _buildAdjustedToOriginIdMap(),
      );
    }
    if (lockscreenChanged) {
      await notifyWidget.syncLockscreenCard(
        settings: _themeSettings,
        isDark: effectiveDarkMode,
      );
    }
    if (bgGradeChanged) {
      await notifyWidget.syncBackgroundGradeChecker(
        enabled: hasCredentials && _themeSettings.notifyNewGrades,
        intervalHours: _themeSettings.bgGradeCheckHours,
        username: _username,
        password: _password,
      );
    }
    notifyListeners();
  }

  /// 从桌面小组件或原生后台查分完成后回到前台时同步刷新磁盘数据
  Future<void> reloadMemosFromDisk() async {
    await storage.prefs.reload();
    _memos = storage.loadMemos();
    _countdowns = storage.loadCountdowns();
    final diskGrades = storage.loadGrades();
    if (diskGrades.length > _grades.length) {
      _grades = diskGrades;
    }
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
    await notifyWidget.syncBackgroundGradeChecker(
      enabled: false,
      intervalHours: 0,
    );
    if (clearCache) {
      await storage.clearAllAcademicCache();
      _rawCourses = const [];
      _effectiveCourses = const [];
      _practiceCourses = const [];
      _exams = const [];
      _grades = const [];
    }
    notifyListeners();
  }
}
