import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/vocab_data.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/course_detail_sheet.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';
import 'login_screen.dart';
import 'memo_countdown_screen.dart';
import 'school_calendar_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onJumpToSchedule;
  final VoidCallback onJumpToExams;

  const HomeScreen({
    super.key,
    required this.controller,
    required this.onJumpToSchedule,
    required this.onJumpToExams,
  });

  static const List<String> _weekdayNames = [
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  Future<void> _handleSync(BuildContext context) async {
    if (!controller.hasCredentials) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DynamicBackgroundScaffold(
            settings: controller.themeSettings,
            child: LoginScreen(controller: controller, isModal: true),
          ),
        ),
      );
      return;
    }
    try {
      await controller.refreshData();
      if (context.mounted) {
        showGlassToast(
          context,
          '课表、考试与成绩已同步至最新',
          icon: Icons.check_circle_outline_rounded,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showGlassToast(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final brightness = Theme.of(context).brightness;
    final settings = controller.themeSettings;
    final cardAlpha = settings.cardOpacity;
    final seed = settings.effectiveSeedColor;

    final curWeek = controller.currentWeek;
    final totalWeeks = controller.profile.totalWeeks;
    final todayWeekday = now.weekday;

    final todayCourses = controller.courses
        .where((c) => c.isInWeek(curWeek) && c.weekday == todayWeekday)
        .toList()
      ..sort((a, b) => a.startPeriod.compareTo(b.startPeriod));

    final tomorrow = now.add(const Duration(days: 1));
    final tomorrowWeek = controller.profile.computeCurrentWeek(tomorrow);
    final tomorrowCount = controller.courses
        .where(
          (c) => c.isInWeek(tomorrowWeek) && c.weekday == tomorrow.weekday,
        )
        .length;

    final upcomingExams = controller.exams
        .where((e) => !e.isFinished(now))
        .toList()
      ..sort((a, b) {
        final da = a.startDateTime ?? DateTime(2099);
        final db = b.startDateTime ?? DateTime(2099);
        return da.compareTo(db);
      });

    // 计算距离本学期结束放假的剩余天数（第 totalWeeks 周结束后次日放假）
    final semStart = DateTime(
      controller.profile.semesterStartMonday.year,
      controller.profile.semesterStartMonday.month,
      controller.profile.semesterStartMonday.day,
    );
    final vacationStart = semStart.add(Duration(days: totalWeeks * 7));
    final todayDate = DateTime(now.year, now.month, now.day);
    final daysBeforeStart = semStart.difference(todayDate).inDays;
    final daysToVacation = vacationStart.difference(todayDate).inDays;
    final bool isVacationMode =
        controller.hasSavedData && (daysBeforeStart > 0 || daysToVacation <= 0);
    final progressRatio = daysBeforeStart > 0
        ? 0.0
        : (daysToVacation <= 0 ? 1.0 : (curWeek / totalWeeks).clamp(0.05, 1.0));

    final quote = controller.todayQuote;
    final nowMinutes = now.hour * 60 + now.minute;

    final headerWidget = _buildHeader(
      context,
      now,
      curWeek,
      cardAlpha,
      isVacationMode: isVacationMode,
    );
    final Widget? dailyCard = _buildDailyCard(context, quote, cardAlpha);
    final holidayBar = _buildVacationAndCountdownSection(
      context,
      now: now,
      curWeek: curWeek,
      totalWeeks: totalWeeks,
      daysToVacation: daysToVacation,
      daysBeforeStart: daysBeforeStart,
      progress: progressRatio,
      cardAlpha: cardAlpha,
    );
    final memoCompactCard = _buildCompactMemoCard(context, cardAlpha);
    final todaySection = _buildTodayCoursesSection(
      context,
      todayCourses: todayCourses,
      tomorrowCount: tomorrowCount,
      nowMinutes: nowMinutes,
      seed: seed,
      brightness: brightness,
      cardAlpha: cardAlpha,
      isVacationMode: isVacationMode,
      daysBeforeStart: daysBeforeStart,
    );
    final examSection = upcomingExams.isEmpty
        ? const SizedBox.shrink()
        : _buildUpcomingExamsSection(
            context,
            upcomingExams: upcomingExams,
            now: now,
            cardAlpha: cardAlpha,
          );

    return RefreshIndicator(
      onRefresh: () => _handleSync(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWideTablet = constraints.maxWidth >= 720;

          if (isWideTablet) {
            // 平板 / 横屏舒展双栏布局：左侧专注今日课程，右侧排布每日名言 + 放假进度 + 考试提醒
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 104),
              children: [
                headerWidget,
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: todaySection),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 5,
                      child: Column(
                        children: [
                          if (dailyCard != null) ...[
                            dailyCard,
                            const SizedBox(height: 12),
                          ],
                          holidayBar,
                          const SizedBox(height: 10),
                          memoCompactCard,
                          if (upcomingExams.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            examSection,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
          }

          // 手机竖屏紧凑清爽单栏流式布局
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              headerWidget,
              const SizedBox(height: 14),
              if (dailyCard != null) ...[
                dailyCard,
                const SizedBox(height: 10),
              ],
              holidayBar,
              const SizedBox(height: 10),
              memoCompactCard,
              const SizedBox(height: 16),
              todaySection,
              if (upcomingExams.isNotEmpty) ...[
                const SizedBox(height: 12),
                examSection,
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    DateTime now,
    int curWeek,
    double cardAlpha, {
    bool isVacationMode = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        SchoolCalendarScreen(controller: controller),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${now.month}月${now.day}日 · ${_weekdayNames[now.weekday - 1]}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          isVacationMode ? '假期中' : '第 $curWeek 周',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_month_rounded,
                                size: 12.5,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${controller.profile.currentSemesterLabel} · 校历',
                                style: TextStyle(
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.all(10),
              borderRadius: 14,
              onTap: controller.isSyncing ? null : () => _handleSync(context),
              child: controller.isSyncing
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: scheme.primary,
                      ),
                    )
                  : Icon(Icons.sync_rounded, size: 20, color: scheme.primary),
            ),
          ],
        ),
        if (controller.isSyncing && controller.syncMessage.isNotEmpty) ...[
          const SizedBox(height: 10),
          GlassCard(
            opacityOverride: cardAlpha,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            borderRadius: 14,
            child: Row(
              children: [
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    controller.syncMessage,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget? _buildDailyCard(
    BuildContext context,
    dynamic quote,
    double cardAlpha,
  ) {
    switch (controller.themeSettings.dailyCardMode) {
      case DailyCardMode.off:
        return null;
      case DailyCardMode.word:
        return _buildWordCard(context, cardAlpha);
      case DailyCardMode.quote:
        return _buildQuoteCard(context, quote, cardAlpha);
    }
  }

  Future<void> _showDailyCardSettingsSheet(BuildContext context) async {
    await showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final scheme = Theme.of(ctx).colorScheme;
          final settings = controller.themeSettings;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune_rounded, color: scheme.primary, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      '主页每日卡片设置',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '可切换每日一句、每日背词或完全关闭，并同步联动桌面课表小组件',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<DailyCardMode>(
                  showSelectedIcon: false,
                  segments: DailyCardMode.values
                      .map(
                        (m) => ButtonSegment(
                          value: m,
                          label: Text(
                            m.label,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  selected: {settings.dailyCardMode},
                  onSelectionChanged: (s) {
                    controller.updateThemeSettings(
                      settings.copyWith(dailyCardMode: s.first),
                    );
                  },
                ),
                if (settings.dailyCardMode == DailyCardMode.word) ...[
                  const SizedBox(height: 16),
                  Text(
                    '选择词库（纯离线完整大词库 · 共 ${VocabRepository.totalKnownCount} 词）',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: WordBookType.values.map((book) {
                      final selected = settings.wordBook == book;
                      final cnt = VocabRepository.totalCountFor(book);
                      return ChoiceChip(
                        selected: selected,
                        showCheckmark: false,
                        label: Text('${book.label} ${book.shortCode} · $cnt词'),
                        onSelected: (_) {
                          controller.updateThemeSettings(
                            settings.copyWith(wordBook: book),
                          );
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '每日推送词数',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: const [1, 3, 5, 10].map((cnt) {
                      final selected = settings.dailyWordCount == cnt;
                      return ChoiceChip(
                        selected: selected,
                        showCheckmark: false,
                        label: Text('每天 $cnt 词'),
                        onSelected: (_) {
                          controller.updateThemeSettings(
                            settings.copyWith(dailyWordCount: cnt),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWordCard(BuildContext context, double cardAlpha) {
    final scheme = Theme.of(context).colorScheme;
    final settings = controller.themeSettings;
    final words = controller.todayWords;
    final VocabWord? word = controller.activeTodayWord;
    if (word == null) return const SizedBox.shrink();

    final curIdx = controller.currentWordIndex.clamp(0, words.length - 1);
    final mastered = controller.isWordMastered(word);

    return GlassCard(
      opacityOverride: cardAlpha,
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.translate_rounded, size: 17, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                '每日单词 · ${settings.wordBook.shortCode}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${curIdx + 1}/${words.length}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => controller.toggleWordMastered(word),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: mastered
                        ? scheme.primary.withValues(alpha: 0.18)
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        mastered
                            ? Icons.check_circle_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 13.5,
                        color: mastered
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        mastered ? '已掌握' : '打卡',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: mastered
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: controller.nextWordBatch,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showDailyCardSettingsSheet(context),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 15.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                word.word,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: scheme.onSurface,
                  letterSpacing: 0.2,
                ),
              ),
              Text(
                word.phonetic,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${word.pos}  ${word.meaning}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          if (word.example.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              word.example,
              style: TextStyle(
                fontSize: 11.8,
                fontStyle: FontStyle.italic,
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 7),
          Row(
            children: [
              if (words.length > 1) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: controller.prevWord,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      '‹ 上一词',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: controller.nextWord,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      '下一词 ›',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '已掌握 ${controller.currentWordBookMasteredCount}/${controller.currentWordBookTotal}',
                style: TextStyle(
                  fontSize: 10.8,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          '${word.word} ${word.phonetic}\n${word.pos} ${word.meaning}\n${word.example}',
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('已复制单词与例句'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 14.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuoteCard(
    BuildContext context,
    dynamic quote,
    double cardAlpha,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final bool isEn = quote.isEnglish == true;
    final String sec = (quote.secondaryText ?? '').toString();
    return GlassCard(
      opacityOverride: cardAlpha,
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.format_quote_rounded,
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                '每日一句 · ${quote.category}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: scheme.primary,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  final copyStr = [
                    quote.primaryText,
                    if (sec.isNotEmpty) sec,
                    '—— ${quote.source}',
                  ].join('\n');
                  Clipboard.setData(ClipboardData(text: copyStr));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('已复制今日名句与出处'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 15,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: controller.nextQuote,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showDailyCardSettingsSheet(context),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 15.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '“${quote.primaryText}”',
            style: TextStyle(
              fontFamily: isEn ? 'serif' : null,
              fontStyle: isEn ? FontStyle.italic : FontStyle.normal,
              fontSize: 14.8,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          if (sec.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              sec,
              style: TextStyle(
                fontSize: 12.2,
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '—— ${quote.source}',
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.82),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVacationAndCountdownSection(
    BuildContext context, {
    required DateTime now,
    required int curWeek,
    required int totalWeeks,
    required int daysToVacation,
    required int daysBeforeStart,
    required double progress,
    required double cardAlpha,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final activeCountdowns = controller.mergedActiveCountdowns;
    final vacationText = daysBeforeStart > 0
        ? '距离新学期开学还有 $daysBeforeStart 天'
        : (daysToVacation > 0 ? '距离放假还有 $daysToVacation 天' : '本学期已圆满结束~');
    final vacationShortTitle = daysBeforeStart > 0 ? '距离新学期开学' : '距离学期放假';
    final vacationShortValue = daysBeforeStart > 0
        ? '还有 $daysBeforeStart 天'
        : (daysToVacation > 0 ? '还有 $daysToVacation 天' : '假期愉快');

    if (activeCountdowns.isEmpty) {
      return GlassCard(
        opacityOverride: cardAlpha,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        borderRadius: 16,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MemoCountdownScreen(controller: controller, initialTab: 1),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.beach_access_rounded, size: 17, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        vacationText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        '$curWeek/$totalWeeks周 · +重要日程',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: scheme.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 有自定义倒数日或自动同步的考试时，左右双胶囊并排展示
    final topCd = activeCountdowns.first;
    final cdDays = topCd.daysRemaining(now);
    final extraCount = activeCountdowns.length - 1;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderRadius: 16,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SchoolCalendarScreen(controller: controller),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    vacationShortTitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    vacationShortValue,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4.5,
                      backgroundColor: scheme.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderRadius: 16,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MemoCountdownScreen(
                    controller: controller,
                    initialTab: 1,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (topCd.isAutoExam) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            color: scheme.tertiary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '考试',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: scheme.tertiary,
                            ),
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          '距离 ${topCd.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cdDays == 0 ? '就在今天！' : '还有 $cdDays 天',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: scheme.tertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    extraCount > 0
                        ? '${topCd.formattedDate} · 另$extraCount项'
                        : topCd.formattedDate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 主页简略展示近期未完成待办备忘（支持直接勾选完成或点入完整备忘录）
  Widget _buildCompactMemoCard(BuildContext context, double cardAlpha) {
    final scheme = Theme.of(context).colorScheme;
    final pending = controller.sortedPendingMemos;

    if (pending.isEmpty) {
      return GlassCard(
        opacityOverride: cardAlpha,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        borderRadius: 15,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MemoCountdownScreen(controller: controller, initialTab: 0),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.edit_note_rounded, size: 18, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '随手待办备忘 · 点此记一条作业或提醒事项',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.add_circle_outline_rounded,
              size: 16,
              color: scheme.primary,
            ),
          ],
        ),
      );
    }

    final previewItems = pending.take(2).toList();
    return GlassCard(
      opacityOverride: cardAlpha,
      padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist_rounded, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                '待办备忘（${pending.length} 项未完成）',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MemoCountdownScreen(
                      controller: controller,
                      initialTab: 0,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    pending.length > 2 ? '查看全部 ›' : '管理 / +记一条 ›',
                    style: TextStyle(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...previewItems.map((m) {
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => controller.toggleMemoDone(m.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3.5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: Checkbox(
                        value: m.isDone,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (_) => controller.toggleMemoDone(m.id),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        m.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    if (m.dueLabel.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        m.dueLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTodayCoursesSection(
    BuildContext context, {
    required List<CourseItem> todayCourses,
    required int tomorrowCount,
    required int nowMinutes,
    required Color seed,
    required Brightness brightness,
    required double cardAlpha,
    bool isVacationMode = false,
    int daysBeforeStart = 0,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isVacationMode ? '假期模式' : '今日课程（${todayCourses.length} 门）',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            TextButton.icon(
              onPressed: onJumpToSchedule,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.calendar_view_week_rounded, size: 16),
              label: const Text('完整周课表', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (todayCourses.isEmpty)
          GlassCard(
            opacityOverride: cardAlpha,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              children: [
                Text(
                  isVacationMode
                      ? '当前处于假期中，好好享受悠闲时光吧~'
                      : (controller.hasSavedData
                          ? '今天没有排课，自在放松一下吧~'
                          : '还没有导入课表数据哦'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isVacationMode
                      ? (daysBeforeStart > 0
                          ? '距离新学期开学还有 $daysBeforeStart 天，可先看看校历做好规划~'
                          : '本学期教学周已全部结束，新学年校历更新后会自动同步哦~')
                      : (controller.hasSavedData
                          ? (tomorrowCount > 0
                              ? '温馨提示：明天共有 $tomorrowCount 门课程'
                              : '明天也没有固定排课，享受好时光！')
                          : '点击右上角同步按钮登录福建理工大学 WebVPN 即可导入'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (isVacationMode) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            SchoolCalendarScreen(controller: controller),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded, size: 16),
                    label: const Text('查看学校校历'),
                  ),
                ],
              ],
            ),
          )
        else
          ...todayCourses.map((course) {
            final startP = controller.periodOf(course.startPeriod);
            final endP = controller.periodOf(course.endPeriod);
            final startMin = startP.startMinutes;
            final endMin = endP.endMinutes;

            final bool isOngoing =
                nowMinutes >= startMin && nowMinutes <= endMin;
            final bool isEnded = nowMinutes > endMin;
            final int minsUntil = startMin - nowMinutes;
            final bool isSoon = minsUntil > 0 && minsUntil <= 90;

            String badgeText;
            Color badgeBg;
            Color badgeFg;
            if (isOngoing) {
              badgeText = '上课中';
              badgeBg = scheme.primary;
              badgeFg = scheme.onPrimary;
            } else if (isSoon) {
              badgeText = '$minsUntil分钟后';
              badgeBg = scheme.primary;
              badgeFg = scheme.onPrimary;
            } else if (isEnded) {
              badgeText = '已下课';
              badgeBg = scheme.surfaceContainerHighest.withValues(alpha: 0.6);
              badgeFg = scheme.onSurfaceVariant;
            } else {
              badgeText = startP.section;
              badgeBg = scheme.primary.withValues(alpha: 0.13);
              badgeFg = scheme.primary;
            }

            final accentColor = AppThemes.courseCardColor(
              course.name,
              seed,
              brightness,
              saturation: controller.themeSettings.courseBlockSaturation + 0.14,
              hueSpread: controller.themeSettings.courseHueSpread,
            );

            return GlassCard(
              opacityOverride: cardAlpha,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: (isOngoing || isSoon)
                  ? Border.all(color: scheme.primary, width: 1.5)
                  : null,
              onTap: () => showCourseDetailSheet(
                context: context,
                course: course,
                controller: controller,
              ),
              child: Opacity(
                opacity: isEnded ? 0.62 : 1.0,
                child: Row(
                  children: [
                    Container(
                      width: 4.5,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isEnded ? scheme.outline : accentColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 50,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            startP.start,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: (isOngoing || isSoon)
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            endP.end,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [
                              '${course.startPeriod}-${course.endPeriod}节',
                              if (course.room.isNotEmpty) course.room,
                              if (course.teacher.isNotEmpty) course.teacher,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildUpcomingExamsSection(
    BuildContext context, {
    required List<ExamItem> upcomingExams,
    required DateTime now,
    required double cardAlpha,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '近期考试提醒',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            TextButton(
              onPressed: onJumpToExams,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('全部考试 ›', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ...upcomingExams.take(2).map((exam) {
          final days = exam.daysUntil(now);
          return GlassCard(
            opacityOverride: cardAlpha,
            margin: const EdgeInsets.only(bottom: 10),
            onTap: onJumpToExams,
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.edit_calendar_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.courseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          exam.rawTime,
                          if (exam.location.isNotEmpty) exam.location,
                          if (exam.seatNumber.isNotEmpty)
                            '座${exam.seatNumber}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (days != null) ...[
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        days == 0 ? '今天' : '$days 天',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: days <= 7 ? scheme.error : scheme.primary,
                        ),
                      ),
                      Text(
                        '倒计时',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}
