import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../utils/export_share_helper.dart';
import '../utils/room_shortener.dart';
import '../widgets/course_detail_sheet.dart';
import '../widgets/dynamic_background.dart';
import 'partner_schedule_screen.dart';

class ScheduleScreen extends StatefulWidget {
  final AppController controller;

  const ScheduleScreen({super.key, required this.controller});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late PageController _pageController;
  final Map<int, GlobalKey> _repaintKeys = {};
  bool _showWeekRibbon = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: (widget.controller.selectedWeek - 1).clamp(0, 24),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  GlobalKey _keyForWeek(int week) =>
      _repaintKeys.putIfAbsent(week, () => GlobalKey());

  void _jumpToWeek(int week) {
    widget.controller.selectWeek(week);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        (week - 1).clamp(0, widget.controller.profile.totalWeeks - 1),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _showPartnerSwitcher(BuildContext context) async {
    final partners = widget.controller.partnerList;
    if (partners.isEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PartnerScheduleScreen(controller: widget.controller),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final activePartner = widget.controller.activeViewingPartner;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      '切换查看课表 / 小组共同空课',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PartnerScheduleScreen(
                            controller: widget.controller,
                          ),
                        ),
                      );
                    },
                    child: const Text('小组空课对比 ›'),
                  ),
                ],
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.person_rounded),
                title: const Text('我自己的课表'),
                trailing: activePartner == null
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  widget.controller.selectViewingPartnerIndex(null);
                  Navigator.of(ctx).pop();
                },
              ),
              ...List.generate(partners.length, (i) {
                final p = partners[i];
                final sel = activePartner?.nickname == p.nickname;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text('${p.nickname} 的课表'),
                  trailing: sel
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: Theme.of(ctx).colorScheme.primary,
                        )
                      : null,
                  onTap: () {
                    widget.controller.selectViewingPartnerIndex(i);
                    Navigator.of(ctx).pop();
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSemesterPicker(BuildContext context) async {
    final curYear = DateTime.now().year;
    final options = <(String xnm, String xqm, String label)>[
      for (int y = curYear; y >= curYear - 2; y--) ...[
        ('$y', '3', '$y-${y + 1}学年 第1学期'),
        ('$y', '12', '$y-${y + 1}学年 第2学期'),
      ],
    ];

    final chosen = await showModalBottomSheet<(String, String)>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text(
                  '切换查询学年与学期',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              ...options.map((opt) {
                final selected =
                    widget.controller.profile.currentXnm == opt.$1 &&
                    widget.controller.profile.currentXqm == opt.$2;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(
                    opt.$3,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: selected
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: Theme.of(ctx).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(ctx).pop((opt.$1, opt.$2)),
                );
              }),
            ],
          ),
        );
      },
    );

    if (chosen != null && context.mounted) {
      try {
        await widget.controller.switchSemester(chosen.$1, chosen.$2);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('学期课表切换完成')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
            ),
          );
        }
      }
    }
  }

  Future<void> _handleMoreMenu(String action) async {
    try {
      switch (action) {
        case 'partner_menu':
          await _showPartnerSwitcher(context);
          break;
        case 'export_img':
          final w = widget.controller.selectedWeek;
          await ExportAndShareHelper.exportRepaintBoundaryAsImage(
            boundaryKey: _keyForWeek(w),
            weekNumber: w,
          );
          break;
        case 'export_ics':
          await ExportAndShareHelper.exportAndShareIcs(
            profile: widget.controller.profile,
            courses: widget.controller.courses,
            periods: widget.controller.periods,
            exams: widget.controller.exams,
          );
          break;
        case 'semester':
          await _showSemesterPicker(context);
          break;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = widget.controller.themeSettings;
    final cardAlpha = settings.cardOpacity;
    final curWeek = widget.controller.currentWeek;
    final selWeek = widget.controller.selectedWeek;
    final totalWeeks = widget.controller.profile.totalWeeks;
    final activePartner = widget.controller.activeViewingPartner;
    final viewingPartner = activePartner != null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 6),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: selWeek > 1 ? () => _jumpToWeek(selWeek - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              GestureDetector(
                onTap: () => setState(() => _showWeekRibbon = !_showWeekRibbon),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '第 $selWeek 周',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: viewingPartner
                                ? scheme.tertiaryContainer
                                : (selWeek == curWeek
                                      ? scheme.primary.withValues(alpha: 0.16)
                                      : scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.7)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            viewingPartner
                                ? '${activePartner.nickname}的课表'
                                : (selWeek == curWeek ? '本周' : '非本周'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: viewingPartner
                                  ? scheme.onTertiaryContainer
                                  : (selWeek == curWeek
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant),
                            ),
                          ),
                        ),
                        Icon(
                          _showWeekRibbon
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => _showSemesterPicker(context),
                      child: Text(
                        '${widget.controller.profile.currentSemesterLabel} ▾',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: selWeek < totalWeeks
                    ? () => _jumpToWeek(selWeek + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              const Spacer(),
              if (viewingPartner)
                TextButton(
                  onPressed: () =>
                      widget.controller.selectViewingPartnerIndex(null),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('回我的', style: TextStyle(fontSize: 12)),
                )
              else if (selWeek != curWeek)
                TextButton(
                  onPressed: () => _jumpToWeek(curWeek),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('回本周', style: TextStyle(fontSize: 12)),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '添加自定义课程',
                onPressed: () => showAddCustomCourseDialog(
                  context: context,
                  controller: widget.controller,
                ),
                icon: Icon(
                  Icons.add_circle_outline_rounded,
                  color: scheme.primary,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '课表工具菜单',
                icon: Icon(Icons.more_horiz_rounded, color: scheme.onSurface),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onSelected: _handleMoreMenu,
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'partner_menu',
                    child: Row(
                      children: [
                        Icon(
                          Icons.groups_2_outlined,
                          size: 19,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '多人课表切换 / 约空课',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_img',
                    child: Row(
                      children: [
                        Icon(
                          Icons.image_outlined,
                          size: 19,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '导出本周课表高清图',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_ics',
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_repeat_rounded,
                          size: 19,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '导出系统日历 (.ics)',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'semester',
                    child: Row(
                      children: [
                        Icon(
                          Icons.swap_horiz_rounded,
                          size: 19,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        const Text('切换学年学期', style: TextStyle(fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        AnimatedCrossFade(
          duration: const Duration(milliseconds: 200),
          crossFadeState: _showWeekRibbon
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              scrollDirection: Axis.horizontal,
              itemCount: totalWeeks,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (ctx, idx) {
                final w = idx + 1;
                final active = w == selWeek;
                final isCur = w == curWeek;
                return ChoiceChip(
                  selected: active,
                  showCheckmark: false,
                  label: Text(
                    isCur ? '第$w周·今' : '第$w周',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _jumpToWeek(w),
                );
              },
            ),
          ),
          secondChild: const SizedBox.shrink(),
        ),

        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: totalWeeks,
            onPageChanged: (idx) => widget.controller.selectWeek(idx + 1),
            itemBuilder: (ctx, pageIdx) {
              final weekNum = pageIdx + 1;
              return _SingleWeekTimetableView(
                weekNumber: weekNum,
                controller: widget.controller,
                cardOpacity: cardAlpha,
                repaintKey: _keyForWeek(weekNum),
                sourceCourses: viewingPartner
                    ? activePartner.courses
                    : widget.controller.courses,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SingleWeekTimetableView extends StatelessWidget {
  final int weekNumber;
  final AppController controller;
  final double cardOpacity;
  final GlobalKey repaintKey;
  final List<CourseItem> sourceCourses;

  const _SingleWeekTimetableView({
    required this.weekNumber,
    required this.controller,
    required this.cardOpacity,
    required this.repaintKey,
    required this.sourceCourses,
  });

  static const double _rowHeight = 60.0;
  static const double _timeColWidth = 38.0;
  static const List<String> _shortDays = ['一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final showNonCurrent = controller.themeSettings.showNonCurrentWeek;

    final weekMonday = controller.profile.semesterStartMonday.add(
      Duration(days: (weekNumber - 1) * 7),
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: GlassCard(
            opacityOverride: cardOpacity,
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
            child: Row(
              children: [
                SizedBox(
                  width: _timeColWidth,
                  child: Column(
                    children: [
                      Text(
                        '${weekMonday.month}月',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                ...List.generate(7, (i) {
                  final d = weekMonday.add(Duration(days: i));
                  final isToday =
                      d.year == today.year &&
                      d.month == today.month &&
                      d.day == today.day;
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: isToday ? scheme.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _shortDays[i],
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isToday
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                            ),
                          ),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 10,
                              color: isToday
                                  ? scheme.onPrimary.withValues(alpha: 0.9)
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        const SizedBox(height: 6),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RepaintBoundary(
                  key: repaintKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final dayColWidth =
                          (constraints.maxWidth - _timeColWidth) / 7.0;
                      const maxPeriods = 11;
                      final totalHeight = _rowHeight * maxPeriods;

                      return SizedBox(
                        height: totalHeight,
                        child: Stack(
                          children: [
                            Column(
                              children: List.generate(maxPeriods, (idx) {
                                final pNum = idx + 1;
                                final pt = controller.periodOf(pNum);
                                return Container(
                                  height: _rowHeight,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: scheme.outlineVariant.withValues(
                                          alpha: (pNum == 4 || pNum == 8)
                                              ? 0.45
                                              : 0.16,
                                        ),
                                        width: (pNum == 4 || pNum == 8)
                                            ? 1.1
                                            : 0.5,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: _timeColWidth,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              '$pNum',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: scheme.onSurface,
                                              ),
                                            ),
                                            Text(
                                              pt.start,
                                              style: TextStyle(
                                                fontSize: 9.0,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                            Text(
                                              pt.end,
                                              style: TextStyle(
                                                fontSize: 8.6,
                                                color: scheme.onSurfaceVariant
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Expanded(child: SizedBox()),
                                    ],
                                  ),
                                );
                              }),
                            ),
                            ..._buildCourseBlocks(
                              context: context,
                              dayColWidth: dayColWidth,
                              brightness: brightness,
                              showNonCurrent: showNonCurrent,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                if (!controller.viewingPartnerInSchedule &&
                    controller.practiceCourses.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  GlassCard(
                    opacityOverride: cardOpacity,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.laptop_chromebook_rounded,
                              size: 17,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '实践课与网络课程（无固定节次）',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: controller.practiceCourses.map((pc) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    pc.name,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (pc.campus.isNotEmpty) pc.campus,
                                      if (pc.teacher.isNotEmpty) pc.teacher,
                                      if (pc.weeksText.isNotEmpty) pc.weeksText,
                                      if (pc.credit.isNotEmpty) '${pc.credit}学分',
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildCourseBlocks({
    required BuildContext context,
    required double dayColWidth,
    required Brightness brightness,
    required bool showNonCurrent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final activeCourses = sourceCourses
        .where((c) => c.isInWeek(weekNumber))
        .toList();

    final Set<String> occupied = <String>{};
    for (final c in activeCourses) {
      for (int p = c.startPeriod; p <= c.endPeriod; p++) {
        occupied.add('${c.weekday}_$p');
      }
    }

    final List<Widget> widgets = [];

    if (showNonCurrent) {
      final inactiveCourses = sourceCourses.where(
        (c) => !c.isInWeek(weekNumber),
      );
      final Set<String> drawnInactiveSlots = <String>{};
      for (final c in inactiveCourses) {
        bool conflict = false;
        for (int p = c.startPeriod; p <= c.endPeriod; p++) {
          if (occupied.contains('${c.weekday}_$p') ||
              drawnInactiveSlots.contains('${c.weekday}_$p')) {
            conflict = true;
            break;
          }
        }
        if (conflict) continue;
        for (int p = c.startPeriod; p <= c.endPeriod; p++) {
          drawnInactiveSlots.add('${c.weekday}_$p');
        }
        final shortRoom = RoomShortener.shorten(c.room);

        widgets.add(
          Positioned(
            left: _timeColWidth + (c.weekday - 1) * dayColWidth + 1.5,
            top: (c.startPeriod - 1) * _rowHeight + 2,
            width: dayColWidth - 3,
            height: c.span * _rowHeight - 4,
            child: GestureDetector(
              onTap: () => showCourseDetailSheet(
                context: context,
                course: c,
                controller: controller,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '[非本周]\n${c.name}',
                        maxLines: c.span >= 3 ? 5 : 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.4,
                          height: 1.16,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.60),
                        ),
                      ),
                    ),
                    if (shortRoom.isNotEmpty)
                      Text(
                        shortRoom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 8.6,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.52),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }

    // 精简版课表小方块：仅展示【课程名称 + 智能精简地点】，自适应字号保证完整清晰不截断
    for (final c in activeCourses) {
      final glass = AppThemes.courseGlassStyle(
        courseName: c.name,
        settings: controller.themeSettings,
        brightness: brightness,
      );
      final shortRoom = RoomShortener.shorten(c.room);
      final double nameFontSize = c.name.length >= 8 ? 9.6 : 10.4;

      widgets.add(
        Positioned(
          left: _timeColWidth + (c.weekday - 1) * dayColWidth + 1.5,
          top: (c.startPeriod - 1) * _rowHeight + 2,
          width: dayColWidth - 3,
          height: c.span * _rowHeight - 4,
          child: GestureDetector(
            onTap: () => showCourseDetailSheet(
              context: context,
              course: c,
              controller: controller,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: glass.background,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: glass.border, width: 1.0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 2.8,
                    margin: const EdgeInsets.fromLTRB(5, 3, 5, 2),
                    decoration: BoxDecoration(
                      color: glass.accentBar,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(3.5, 0, 3.5, 3.5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              c.name,
                              maxLines: c.span >= 3 ? 6 : 4,
                              overflow: TextOverflow.fade,
                              style: TextStyle(
                                fontSize: nameFontSize,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                                color: glass.titleColor,
                              ),
                            ),
                          ),
                          if (shortRoom.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              shortRoom,
                              maxLines: 2,
                              overflow: TextOverflow.clip,
                              style: TextStyle(
                                fontSize: 8.8,
                                height: 1.10,
                                fontWeight: FontWeight.w600,
                                color: glass.subtitleColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }
}
