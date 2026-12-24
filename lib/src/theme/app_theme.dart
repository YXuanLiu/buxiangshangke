import 'package:flutter/material.dart';

enum DynamicBgType {
  wave('流动波浪', Icons.waves_rounded),
  particles('漂浮光粒', Icons.bubble_chart_rounded),
  aurora('渐变流光', Icons.auto_awesome_rounded),
  sakura('樱花飘落', Icons.local_florist_rounded),
  starfield('静谧星空', Icons.nights_stay_rounded),
  solid('纯净渐变', Icons.gradient_rounded),
  customImage('自定义图片', Icons.image_rounded),
  customVideo('自定义视频', Icons.movie_creation_rounded);

  final String label;
  final IconData icon;
  const DynamicBgType(this.label, this.icon);
}

class ThemePreset {
  final String key;
  final String name;
  final Color seedColor;
  final Color secondaryColor;

  const ThemePreset({
    required this.key,
    required this.name,
    required this.seedColor,
    required this.secondaryColor,
  });
}

/// 课程卡片清透融合配色结果
class CourseGlassPalette {
  final Color background;
  final Color border;
  final Color accentBar;
  final Color titleColor;
  final Color subtitleColor;

  const CourseGlassPalette({
    required this.background,
    required this.border,
    required this.accentBar,
    required this.titleColor,
    required this.subtitleColor,
  });
}

class AppThemes {
  static const List<ThemePreset> presets = [
    ThemePreset(
      key: 'teal',
      name: '苍霞青绿（默认）',
      seedColor: Color(0xFF0D9488),
      secondaryColor: Color(0xFF2DD4BF),
    ),
    ThemePreset(
      key: 'sky',
      name: '晴空蔚蓝',
      seedColor: Color(0xFF0284C7),
      secondaryColor: Color(0xFF38BDF8),
    ),
    ThemePreset(
      key: 'mint',
      name: '薄荷森绿',
      seedColor: Color(0xFF10B981),
      secondaryColor: Color(0xFF6EE7B7),
    ),
    ThemePreset(
      key: 'sakura',
      name: '早春樱粉',
      seedColor: Color(0xFFEC4899),
      secondaryColor: Color(0xFFF9A8D4),
    ),
    ThemePreset(
      key: 'lavender',
      name: '微风薰紫',
      seedColor: Color(0xFF7C3AED),
      secondaryColor: Color(0xFFA78BFA),
    ),
    ThemePreset(
      key: 'amber',
      name: '暖阳琥珀',
      seedColor: Color(0xFFD97706),
      secondaryColor: Color(0xFFFBBF24),
    ),
    ThemePreset(
      key: 'coral',
      name: '晚霞珊瑚',
      seedColor: Color(0xFFF43F5E),
      secondaryColor: Color(0xFFFB7185),
    ),
    ThemePreset(
      key: 'indigo',
      name: '福理星蓝',
      seedColor: Color(0xFF2563EB),
      secondaryColor: Color(0xFF60A5FA),
    ),
  ];

  static ThemePreset byKey(String key) {
    return presets.firstWhere(
      (p) => p.key == key,
      orElse: () => presets.first,
    );
  }

  static ThemeData buildTheme({
    required Color seed,
    required Brightness brightness,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.72),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xEB152433)
            : const Color(0xF2FFFFFF),
        contentTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 13.0,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        actionTextColor: scheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: scheme.primary.withValues(
              alpha: brightness == Brightness.dark ? 0.38 : 0.28,
            ),
            width: 1.1,
          ),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      ),
    );
  }

  static int _hashCourse(String courseName) {
    int hash = 0;
    for (final code in courseName.runes) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return hash;
  }

  /// 支持自由调节饱和度与色差跨度的课程色彩计算器
  /// - [hueSpread] 0.0（完全同色）~ 1.0（最大约 ±65° 邻近过渡），默认 0.20（仅 ±13° 极微差）
  /// - [saturation] 0.0（纯无彩毛玻璃）~ 0.85，默认 0.28（莫兰迪雾感低饱和）
  static HSLColor _tunedCourseHsl({
    required String courseName,
    required Color seedColor,
    required double saturation,
    required double hueSpread,
  }) {
    final seedHsl = HSLColor.fromColor(seedColor);
    const List<(double normOffset, double lightShift)> slots = [
      (0.0, 0.00),
      (-0.35, 0.03),
      (0.35, -0.02),
      (-0.70, 0.04),
      (0.70, -0.03),
      (-0.18, -0.03),
      (0.20, 0.04),
      (-1.0, 0.02),
      (1.0, -0.01),
      (0.52, 0.02),
    ];
    final slot = slots[_hashCourse(courseName) % slots.length];
    final maxDeg = 68.0 * hueSpread.clamp(0.0, 1.0);
    final hue = (seedHsl.hue + slot.$1 * maxDeg + 360) % 360;
    final sat = saturation.clamp(0.0, 0.88);
    final light = (0.48 + slot.$2).clamp(0.36, 0.58);
    return HSLColor.fromAHSL(1.0, hue, sat, light);
  }

  static Color courseCardColor(
    String courseName,
    Color seedColor,
    Brightness brightness, {
    double saturation = 0.36,
    double hueSpread = 0.22,
  }) {
    final base = _tunedCourseHsl(
      courseName: courseName,
      seedColor: seedColor,
      saturation: saturation,
      hueSpread: hueSpread,
    );
    return base
        .withLightness(brightness == Brightness.dark ? 0.62 : 0.45)
        .toColor();
  }

  /// 周课表清透融合样式：低饱和、半透明融进底图/动态背景，并支持用户实时拉动三项滑块自定义
  static CourseGlassPalette courseGlassStyle({
    required String courseName,
    required ThemeSettings settings,
    required Brightness brightness,
  }) {
    final seed = settings.effectiveSeedColor;
    final sat = settings.courseBlockSaturation;
    final spread = settings.courseHueSpread;
    final alpha = settings.courseBlockOpacity.clamp(0.10, 0.92);
    final base = _tunedCourseHsl(
      courseName: courseName,
      seedColor: seed,
      saturation: sat,
      hueSpread: spread,
    );
    final isDark = brightness == Brightness.dark;

    if (isDark) {
      final tint = base.withLightness(0.56).toColor();
      final glassFill = Color.lerp(const Color(0xFF1A262D), tint, 0.48)!;
      final accent = base
          .withSaturation((sat + 0.16).clamp(0.08, 0.85))
          .withLightness(0.68)
          .toColor();
      return CourseGlassPalette(
        background: glassFill.withValues(alpha: alpha),
        border: accent.withValues(alpha: (alpha * 0.65 + 0.12).clamp(0.16, 0.55)),
        accentBar: accent.withValues(alpha: 0.85),
        titleColor: Colors.white.withValues(alpha: 0.95),
        subtitleColor: Colors.white.withValues(alpha: 0.76),
      );
    } else {
      // 浅色下用柔和雾感浅底色与白色混合，清透不抢眼，深色字保证极佳可读性
      final tint = base.withLightness(0.76).toColor();
      final glassFill = Color.lerp(Colors.white, tint, 0.55)!;
      final accent = base
          .withSaturation((sat + 0.18).clamp(0.10, 0.85))
          .withLightness(0.42)
          .toColor();
      final textTone = base
          .withSaturation((sat + 0.22).clamp(0.12, 0.72))
          .withLightness(0.20)
          .toColor();
      return CourseGlassPalette(
        background: glassFill.withValues(alpha: alpha),
        border: accent.withValues(alpha: (alpha * 0.50 + 0.12).clamp(0.15, 0.48)),
        accentBar: accent.withValues(alpha: 0.82),
        titleColor: textTone,
        subtitleColor: textTone.withValues(alpha: 0.75),
      );
    }
  }
}

enum DailyCardMode {
  quote('每日一句', '英文/诗词/名著/影视等比例名言'),
  word('每日单词', '四级/六级/雅思核心高频词打卡'),
  off('关闭卡片', '主页隐藏每日卡片，界面更清爽');

  final String label;
  final String subtitle;
  const DailyCardMode(this.label, this.subtitle);
}

enum WordBookType {
  cet4('英语四级', 'CET-4'),
  cet6('英语六级', 'CET-6'),
  ielts('雅思核心', 'IELTS');

  final String label;
  final String shortCode;
  const WordBookType(this.label, this.shortCode);
}

enum SplashAnimStyle {
  fuiHud('机能终端唤醒', '深空星尘 + 乱码解码 + 线框锁定扫描揭幕 (约1.3s)'),
  twitterZoom('镂空穿透变焦', 'Twitter 经典回拉蓄力 + 透明取景窗穿透放大 (约0.9s)'),
  telegramCascade('极速错层瀑布', 'Telegram 同底色流光圆环 + 6 层卡片弹簧级联 (约0.8s)'),
  duolingoIsland('福理娘灵动收纳', '果冻弹跳俏皮眨眼 + 跃入顶部状态胶囊展开 (约1.1s)'),
  none('无开屏动画', '零过渡直接进入主界面');

  final String label;
  final String subtitle;
  const SplashAnimStyle(this.label, this.subtitle);
}

class ThemeSettings {
  final String presetKey;
  final int? customSeedValue;
  final ThemeMode themeMode;
  final DynamicBgType bgType;
  final String? customMediaPath;
  final double bgDimOpacity;
  final double bgBlurSigma;
  final double cardOpacity;
  final bool showNonCurrentWeek;

  // 新增：课表课程方块视觉微调三件套（默认低饱和、清透半透明、极窄同色系微差）
  final double courseBlockOpacity; // 0.12 ~ 0.90，默认 0.36
  final double courseBlockSaturation; // 0.00 ~ 0.85，默认 0.28
  final double courseHueSpread; // 0.00 ~ 1.00，默认 0.20

  // 通知提醒独立开关与精细化课前提醒参数
  final bool notifyNewGrades;
  final bool notifyUpcomingClass;
  final bool notifyUpcomingExam;
  final int classRemindMinutes; // 提前多少分钟提醒，默认 15
  final bool classRemindRing; // 是否响铃发声，默认 true
  final Set<String> mutedRemindCourseIds; // 被单独关闭提醒的 CourseItem.id 集合

  // 桌面图标、“我的”顶部自定义头像与开屏动画方案
  final String launcherIconKey;
  final String? customAvatarPath;
  final SplashAnimStyle splashStyle;

  // 主页每日卡片模式（名言/单词/关闭）、词库、词数与学业/考试增强选项
  final DailyCardMode dailyCardMode;
  final WordBookType wordBook;
  final int dailyWordCount;
  final double graduationTargetCredits;
  final bool autoExamCountdown;
  final bool enableDragReschedule;
  final bool lockscreenCardEnabled;
  final int lockscreenLeadMinutes;
  final bool lockscreenShowNextCourse;
  final bool lockscreenShowProgress;
  final bool lockscreenShowDayEnd;
  final bool lockscreenPrivacyMode;
  final int bgGradeCheckHours; // 0=关闭后台定时, 4/6/12 小时

  const ThemeSettings({
    this.presetKey = 'teal',
    this.customSeedValue,
    this.themeMode = ThemeMode.system,
    this.bgType = DynamicBgType.wave,
    this.customMediaPath,
    this.bgDimOpacity = 0.12,
    this.bgBlurSigma = 2.0,
    this.cardOpacity = 0.78,
    this.showNonCurrentWeek = true,
    this.courseBlockOpacity = 0.36,
    this.courseBlockSaturation = 0.28,
    this.courseHueSpread = 0.20,
    this.notifyNewGrades = true,
    this.notifyUpcomingClass = false,
    this.notifyUpcomingExam = true,
    this.classRemindMinutes = 15,
    this.classRemindRing = true,
    this.mutedRemindCourseIds = const {},
    this.launcherIconKey = 'icon_default',
    this.customAvatarPath,
    this.splashStyle = SplashAnimStyle.fuiHud,
    this.dailyCardMode = DailyCardMode.quote,
    this.wordBook = WordBookType.cet4,
    this.dailyWordCount = 3,
    this.graduationTargetCredits = 183.0,
    this.autoExamCountdown = true,
    this.enableDragReschedule = true,
    this.lockscreenCardEnabled = false,
    this.lockscreenLeadMinutes = 15,
    this.lockscreenShowNextCourse = true,
    this.lockscreenShowProgress = true,
    this.lockscreenShowDayEnd = true,
    this.lockscreenPrivacyMode = false,
    this.bgGradeCheckHours = 6,
  });

  Color get effectiveSeedColor => customSeedValue != null
      ? Color(customSeedValue!)
      : AppThemes.byKey(presetKey).seedColor;

  ThemeSettings copyWith({
    String? presetKey,
    int? customSeedValue,
    bool clearCustomSeed = false,
    ThemeMode? themeMode,
    DynamicBgType? bgType,
    String? customMediaPath,
    bool clearCustomMedia = false,
    double? bgDimOpacity,
    double? bgBlurSigma,
    double? cardOpacity,
    bool? showNonCurrentWeek,
    double? courseBlockOpacity,
    double? courseBlockSaturation,
    double? courseHueSpread,
    bool? notifyNewGrades,
    bool? notifyUpcomingClass,
    bool? notifyUpcomingExam,
    int? classRemindMinutes,
    bool? classRemindRing,
    Set<String>? mutedRemindCourseIds,
    String? launcherIconKey,
    String? customAvatarPath,
    bool clearCustomAvatar = false,
    SplashAnimStyle? splashStyle,
    DailyCardMode? dailyCardMode,
    WordBookType? wordBook,
    int? dailyWordCount,
    double? graduationTargetCredits,
    bool? autoExamCountdown,
    bool? enableDragReschedule,
    bool? lockscreenCardEnabled,
    int? lockscreenLeadMinutes,
    bool? lockscreenShowNextCourse,
    bool? lockscreenShowProgress,
    bool? lockscreenShowDayEnd,
    bool? lockscreenPrivacyMode,
    int? bgGradeCheckHours,
  }) {
    return ThemeSettings(
      presetKey: presetKey ?? this.presetKey,
      customSeedValue:
          clearCustomSeed ? null : (customSeedValue ?? this.customSeedValue),
      themeMode: themeMode ?? this.themeMode,
      bgType: bgType ?? this.bgType,
      customMediaPath:
          clearCustomMedia ? null : (customMediaPath ?? this.customMediaPath),
      bgDimOpacity: bgDimOpacity ?? this.bgDimOpacity,
      bgBlurSigma: bgBlurSigma ?? this.bgBlurSigma,
      cardOpacity: cardOpacity ?? this.cardOpacity,
      showNonCurrentWeek: showNonCurrentWeek ?? this.showNonCurrentWeek,
      courseBlockOpacity: courseBlockOpacity ?? this.courseBlockOpacity,
      courseBlockSaturation:
          courseBlockSaturation ?? this.courseBlockSaturation,
      courseHueSpread: courseHueSpread ?? this.courseHueSpread,
      notifyNewGrades: notifyNewGrades ?? this.notifyNewGrades,
      notifyUpcomingClass: notifyUpcomingClass ?? this.notifyUpcomingClass,
      notifyUpcomingExam: notifyUpcomingExam ?? this.notifyUpcomingExam,
      classRemindMinutes: classRemindMinutes ?? this.classRemindMinutes,
      classRemindRing: classRemindRing ?? this.classRemindRing,
      mutedRemindCourseIds: mutedRemindCourseIds ?? this.mutedRemindCourseIds,
      launcherIconKey: launcherIconKey ?? this.launcherIconKey,
      customAvatarPath:
          clearCustomAvatar ? null : (customAvatarPath ?? this.customAvatarPath),
      splashStyle: splashStyle ?? this.splashStyle,
      dailyCardMode: dailyCardMode ?? this.dailyCardMode,
      wordBook: wordBook ?? this.wordBook,
      dailyWordCount: dailyWordCount ?? this.dailyWordCount,
      graduationTargetCredits:
          graduationTargetCredits ?? this.graduationTargetCredits,
      autoExamCountdown: autoExamCountdown ?? this.autoExamCountdown,
      enableDragReschedule: enableDragReschedule ?? this.enableDragReschedule,
      lockscreenCardEnabled:
          lockscreenCardEnabled ?? this.lockscreenCardEnabled,
      lockscreenLeadMinutes:
          lockscreenLeadMinutes ?? this.lockscreenLeadMinutes,
      lockscreenShowNextCourse:
          lockscreenShowNextCourse ?? this.lockscreenShowNextCourse,
      lockscreenShowProgress:
          lockscreenShowProgress ?? this.lockscreenShowProgress,
      lockscreenShowDayEnd: lockscreenShowDayEnd ?? this.lockscreenShowDayEnd,
      lockscreenPrivacyMode:
          lockscreenPrivacyMode ?? this.lockscreenPrivacyMode,
      bgGradeCheckHours: bgGradeCheckHours ?? this.bgGradeCheckHours,
    );
  }

  Map<String, dynamic> toJson() => {
        'presetKey': presetKey,
        'customSeedValue': customSeedValue,
        'themeMode': themeMode.name,
        'bgType': bgType.name,
        'customMediaPath': customMediaPath,
        'bgDimOpacity': bgDimOpacity,
        'bgBlurSigma': bgBlurSigma,
        'cardOpacity': cardOpacity,
        'showNonCurrentWeek': showNonCurrentWeek,
        'courseBlockOpacity': courseBlockOpacity,
        'courseBlockSaturation': courseBlockSaturation,
        'courseHueSpread': courseHueSpread,
        'notifyNewGrades': notifyNewGrades,
        'notifyUpcomingClass': notifyUpcomingClass,
        'notifyUpcomingExam': notifyUpcomingExam,
        'classRemindMinutes': classRemindMinutes,
        'classRemindRing': classRemindRing,
        'mutedRemindCourseIds': mutedRemindCourseIds.toList(),
        'launcherIconKey': launcherIconKey,
        'customAvatarPath': customAvatarPath,
        'splashStyle': splashStyle.name,
        'dailyCardMode': dailyCardMode.name,
        'wordBook': wordBook.name,
        'dailyWordCount': dailyWordCount,
        'graduationTargetCredits': graduationTargetCredits,
        'autoExamCountdown': autoExamCountdown,
        'enableDragReschedule': enableDragReschedule,
        'lockscreenCardEnabled': lockscreenCardEnabled,
        'lockscreenLeadMinutes': lockscreenLeadMinutes,
        'lockscreenShowNextCourse': lockscreenShowNextCourse,
        'lockscreenShowProgress': lockscreenShowProgress,
        'lockscreenShowDayEnd': lockscreenShowDayEnd,
        'lockscreenPrivacyMode': lockscreenPrivacyMode,
        'bgGradeCheckHours': bgGradeCheckHours,
      };

  factory ThemeSettings.fromJson(Map<String, dynamic> json) {
    final modeStr = (json['themeMode'] ?? 'system').toString();
    final bgStr = (json['bgType'] ?? 'wave').toString();
    final splashStr = (json['splashStyle'] ?? 'fuiHud').toString();
    final dailyStr = (json['dailyCardMode'] ?? 'quote').toString();
    final bookStr = (json['wordBook'] ?? 'cet4').toString();
    final rawMuted = json['mutedRemindCourseIds'];
    return ThemeSettings(
      presetKey: (json['presetKey'] ?? 'teal').toString(),
      customSeedValue: (json['customSeedValue'] as num?)?.toInt(),
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == modeStr,
        orElse: () => ThemeMode.system,
      ),
      bgType: DynamicBgType.values.firstWhere(
        (b) => b.name == bgStr,
        orElse: () => DynamicBgType.wave,
      ),
      customMediaPath: json['customMediaPath']?.toString(),
      bgDimOpacity: (json['bgDimOpacity'] as num?)?.toDouble() ?? 0.12,
      bgBlurSigma: (json['bgBlurSigma'] as num?)?.toDouble() ?? 2.0,
      cardOpacity: (json['cardOpacity'] as num?)?.toDouble() ?? 0.78,
      showNonCurrentWeek: json['showNonCurrentWeek'] != false,
      courseBlockOpacity:
          (json['courseBlockOpacity'] as num?)?.toDouble() ?? 0.36,
      courseBlockSaturation:
          (json['courseBlockSaturation'] as num?)?.toDouble() ?? 0.28,
      courseHueSpread: (json['courseHueSpread'] as num?)?.toDouble() ?? 0.20,
      notifyNewGrades: json['notifyNewGrades'] != false,
      notifyUpcomingClass: json['notifyUpcomingClass'] == true,
      notifyUpcomingExam: json['notifyUpcomingExam'] != false,
      classRemindMinutes:
          ((json['classRemindMinutes'] as num?)?.toInt() ?? 15).clamp(1, 180),
      classRemindRing: json['classRemindRing'] != false,
      mutedRemindCourseIds: rawMuted is List
          ? rawMuted.map((e) => e.toString()).toSet()
          : const {},
      launcherIconKey: (json['launcherIconKey'] ?? 'icon_default').toString(),
      customAvatarPath: json['customAvatarPath']?.toString(),
      splashStyle: SplashAnimStyle.values.firstWhere(
        (s) => s.name == splashStr,
        orElse: () => SplashAnimStyle.fuiHud,
      ),
      dailyCardMode: DailyCardMode.values.firstWhere(
        (d) => d.name == dailyStr,
        orElse: () => DailyCardMode.quote,
      ),
      wordBook: WordBookType.values.firstWhere(
        (w) => w.name == bookStr,
        orElse: () => WordBookType.cet4,
      ),
      dailyWordCount:
          ((json['dailyWordCount'] as num?)?.toInt() ?? 3).clamp(1, 20),
      graduationTargetCredits:
          ((json['graduationTargetCredits'] as num?)?.toDouble() ?? 183.0)
              .clamp(60.0, 300.0),
      autoExamCountdown: json['autoExamCountdown'] != false,
      enableDragReschedule: json['enableDragReschedule'] != false,
      lockscreenCardEnabled: json['lockscreenCardEnabled'] == true,
      lockscreenLeadMinutes:
          ((json['lockscreenLeadMinutes'] as num?)?.toInt() ?? 15).clamp(5, 60),
      lockscreenShowNextCourse: json['lockscreenShowNextCourse'] != false,
      lockscreenShowProgress: json['lockscreenShowProgress'] != false,
      lockscreenShowDayEnd: json['lockscreenShowDayEnd'] != false,
      lockscreenPrivacyMode: json['lockscreenPrivacyMode'] == true,
      bgGradeCheckHours:
          ((json['bgGradeCheckHours'] as num?)?.toInt() ?? 6).clamp(0, 24),
    );
  }
}
