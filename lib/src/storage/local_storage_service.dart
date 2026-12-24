import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/export_share_helper.dart';

class LocalStorageService {
  static const _kCourses = 'fjut_courses_v1';
  static const _kPracticeCourses = 'fjut_practice_courses_v1';
  static const _kPeriods = 'fjut_periods_v1';
  static const _kExams = 'fjut_exams_v1';
  static const _kGrades = 'fjut_grades_v1';
  static const _kProfile = 'fjut_profile_v1';
  static const _kTheme = 'fjut_theme_v1';
  static const _kRememberPwd = 'fjut_remember_pwd_v1';
  static const _kPartnerBundle = 'fjut_partner_bundle_v1';
  static const _kPartnerList = 'fjut_partner_list_v2';
  static const _kKnownGradeKeys = 'fjut_known_grade_keys_v1';
  static const _kMemos = 'fjut_memos_v1';
  static const _kCountdowns = 'fjut_countdowns_v1';
  static const _kSchoolCalendar = 'fjut_school_calendar_v1';
  static const _kMasteredWords = 'fjut_mastered_words_v1';
  static const _kAchievements = 'fjut_achievements_v1';
  static const _kCourseAdjustments = 'fjut_course_adjustments_v1';
  static const _kEffectiveCourses = 'fjut_effective_courses_v1';

  static const _secUsername = 'fjut_sec_username';
  static const _secPassword = 'fjut_sec_password';

  final SharedPreferences prefs;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  LocalStorageService(this.prefs);

  Future<void> saveCredentials({
    required String username,
    required String password,
    required bool rememberPassword,
  }) async {
    await prefs.setBool(_kRememberPwd, rememberPassword);
    await _secure.write(key: _secUsername, value: username);
    if (rememberPassword) {
      await _secure.write(key: _secPassword, value: password);
    } else {
      await _secure.delete(key: _secPassword);
    }
  }

  Future<(String username, String password, bool remember)>
      loadCredentials() async {
    final remember = prefs.getBool(_kRememberPwd) ?? true;
    final u = await _secure.read(key: _secUsername) ?? '';
    final p = remember ? (await _secure.read(key: _secPassword) ?? '') : '';
    return (u, p, remember);
  }

  Future<void> clearCredentials() async {
    await _secure.delete(key: _secPassword);
  }

  ThemeSettings loadThemeSettings() {
    final raw = prefs.getString(_kTheme);
    if (raw == null || raw.isEmpty) return const ThemeSettings();
    try {
      return ThemeSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ThemeSettings();
    }
  }

  Future<void> saveThemeSettings(ThemeSettings settings) async {
    await prefs.setString(_kTheme, jsonEncode(settings.toJson()));
  }

  StudentProfile loadProfile() {
    final raw = prefs.getString(_kProfile);
    if (raw == null || raw.isEmpty) {
      return StudentProfile(semesterStartMonday: DateTime(2026, 9, 7));
    }
    try {
      return StudentProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return StudentProfile(semesterStartMonday: DateTime(2026, 9, 7));
    }
  }

  Future<void> saveProfile(StudentProfile profile) async {
    await prefs.setString(_kProfile, jsonEncode(profile.toJson()));
  }

  List<CourseItem> loadCourses() {
    final raw = prefs.getString(_kCourses);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => CourseItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCourses(List<CourseItem> courses) async {
    await prefs.setString(
      _kCourses,
      jsonEncode(courses.map((e) => e.toJson()).toList()),
    );
  }

  List<PracticeCourse> loadPracticeCourses() {
    final raw = prefs.getString(_kPracticeCourses);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PracticeCourse.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePracticeCourses(List<PracticeCourse> list) async {
    await prefs.setString(
      _kPracticeCourses,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  List<PeriodTime> loadPeriods() {
    final raw = prefs.getString(_kPeriods);
    if (raw == null || raw.isEmpty) return PeriodTime.fjutDefaults;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = list
          .map((e) => PeriodTime.fromJson(e as Map<String, dynamic>))
          .toList();
      return parsed.isEmpty ? PeriodTime.fjutDefaults : parsed;
    } catch (_) {
      return PeriodTime.fjutDefaults;
    }
  }

  Future<void> savePeriods(List<PeriodTime> periods) async {
    await prefs.setString(
      _kPeriods,
      jsonEncode(periods.map((e) => e.toJson()).toList()),
    );
  }

  List<ExamItem> loadExams() {
    final raw = prefs.getString(_kExams);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ExamItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveExams(List<ExamItem> exams) async {
    await prefs.setString(
      _kExams,
      jsonEncode(exams.map((e) => e.toJson()).toList()),
    );
  }

  List<GradeItem> loadGrades() {
    final raw = prefs.getString(_kGrades);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => GradeItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveGrades(List<GradeItem> grades) async {
    await prefs.setString(
      _kGrades,
      jsonEncode(grades.map((e) => e.toJson()).toList()),
    );
  }

  /// 已知成绩唯一指纹集合（用于精准检测新发布的成绩，避免把历史已出分课程误判为新成绩）
  Set<String>? loadKnownGradeKeys() {
    final list = prefs.getStringList(_kKnownGradeKeys);
    return list?.toSet();
  }

  Future<void> saveKnownGradeKeys(Set<String> keys) async {
    await prefs.setStringList(_kKnownGradeKeys, keys.toList());
  }

  List<PartnerScheduleBundle> loadPartnerList() {
    final rawList = prefs.getString(_kPartnerList);
    if (rawList != null && rawList.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawList) as List<dynamic>;
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(PartnerScheduleBundle.fromJson)
            .toList();
      } catch (_) {}
    }
    // 兼容迁移 v1.1.0 单一好友数据
    final legacy = prefs.getString(_kPartnerBundle);
    if (legacy != null && legacy.isNotEmpty) {
      try {
        return [
          PartnerScheduleBundle.fromJson(
            jsonDecode(legacy) as Map<String, dynamic>,
          ),
        ];
      } catch (_) {}
    }
    return const [];
  }

  Future<void> savePartnerList(List<PartnerScheduleBundle> list) async {
    await prefs.setString(
      _kPartnerList,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  List<MemoItem> loadMemos() {
    final raw = prefs.getString(_kMemos);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(MemoItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveMemos(List<MemoItem> memos) async {
    await prefs.setString(
      _kMemos,
      jsonEncode(memos.map((e) => e.toJson()).toList()),
    );
  }

  List<CountdownItem> loadCountdowns() {
    final raw = prefs.getString(_kCountdowns);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(CountdownItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCountdowns(List<CountdownItem> items) async {
    await prefs.setString(
      _kCountdowns,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  SchoolCalendarCache? loadSchoolCalendar() {
    final raw = prefs.getString(_kSchoolCalendar);
    if (raw == null || raw.isEmpty) return null;
    try {
      return SchoolCalendarCache.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSchoolCalendar(SchoolCalendarCache cache) async {
    await prefs.setString(_kSchoolCalendar, jsonEncode(cache.toJson()));
  }

  Set<String> loadMasteredWords() {
    final list = prefs.getStringList(_kMasteredWords);
    return list?.toSet() ?? const {};
  }

  Future<void> saveMasteredWords(Set<String> words) async {
    await prefs.setStringList(_kMasteredWords, words.toList());
  }

  List<AchievementItem> loadAchievements() {
    final raw = prefs.getString(_kAchievements);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(AchievementItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAchievements(List<AchievementItem> items) async {
    await prefs.setString(
      _kAchievements,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  List<CourseAdjustment> loadCourseAdjustments() {
    final raw = prefs.getString(_kCourseAdjustments);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(CourseAdjustment.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCourseAdjustments(List<CourseAdjustment> items) async {
    await prefs.setString(
      _kCourseAdjustments,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  /// 将合并本地调课后的最终有效课表写入 SharedPreferences，供 Android 原生微件与锁屏卡片统一读取
  Future<void> saveEffectiveCourses(List<CourseItem> effectiveCourses) async {
    await prefs.setString(
      _kEffectiveCourses,
      jsonEncode(effectiveCourses.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearAllAcademicCache() async {
    await prefs.remove(_kCourses);
    await prefs.remove(_kPracticeCourses);
    await prefs.remove(_kExams);
    await prefs.remove(_kGrades);
    await prefs.remove(_kKnownGradeKeys);
  }
}
