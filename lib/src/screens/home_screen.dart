import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/course_detail_sheet.dart';
import '../widgets/dynamic_background.dart';
import 'login_screen.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('课表、考试与成绩已同步至最新')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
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
    final vacationStart = controller.profile.semesterStartMonday.add(
      Duration(days: totalWeeks * 7),
    );
    final todayDate = DateTime(now.year, now.month, now.day);
    final daysToVacation = vacationStart.difference(todayDate).inDays;
    final progressRatio = (curWeek / totalWeeks).clamp(0.05, 1.0);

    final quote = controller.todayQuote;
    final nowMinutes = now.hour * 60 + now.minute;

    final headerWidget = _buildHeader(context, now, curWeek, cardAlpha);
    final quoteCard = _buildQuoteCard(context, quote, cardAlpha);
    final holidayBar = _buildVacationProgressCard(
      context,
      curWeek: curWeek,
      totalWeeks: totalWeeks,
      daysToVacation: daysToVacation,
      progress: progressRatio,
      cardAlpha: cardAlpha,
    );
    final todaySection = _buildTodayCoursesSection(
      context,
      todayCourses: todayCourses,
      tomorrowCount: tomorrowCount,
      nowMinutes: nowMinutes,
      seed: seed,
      brightness: brightness,
      cardAlpha: cardAlpha,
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
                          quoteCard,
                          const SizedBox(height: 12),
                          holidayBar,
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
              quoteCard,
              const SizedBox(height: 10),
              holidayBar,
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
    double cardAlpha,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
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
                        '第 $curWeek 周',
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
                        child: Text(
                          controller.profile.currentSemesterLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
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

  Widget _buildVacationProgressCard(
    BuildContext context, {
    required int curWeek,
    required int totalWeeks,
    required int daysToVacation,
    required double progress,
    required double cardAlpha,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final label = daysToVacation > 0
        ? '距离放假还有 $daysToVacation 天'
        : '本学期教学周已圆满结束，假期快乐~';
    return GlassCard(
      opacityOverride: cardAlpha,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      borderRadius: 15,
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
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      '学期进度 $curWeek/$totalWeeks 周',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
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

  Widget _buildTodayCoursesSection(
    BuildContext context, {
    required List<CourseItem> todayCourses,
    required int tomorrowCount,
    required int nowMinutes,
    required Color seed,
    required Brightness brightness,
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
              '今日课程（${todayCourses.length} 门）',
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
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/images/fuli_mascot.jpg',
                    width: 106,
                    height: 106,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  controller.hasSavedData ? '今天没有排课，自在放松一下吧~' : '还没有导入课表数据哦',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  controller.hasSavedData
                      ? (tomorrowCount > 0
                          ? '温馨提示：明天共有 $tomorrowCount 门课程'
                          : '明天也没有固定排课，享受好时光！')
                      : '点击右上角同步按钮登录福建理工大学 WebVPN 即可导入',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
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
