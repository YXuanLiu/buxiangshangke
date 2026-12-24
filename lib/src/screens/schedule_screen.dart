import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../utils/export_share_helper.dart';
import '../utils/room_shortener.dart';
import '../widgets/course_detail_sheet.dart';
import '../widgets/course_reschedule_sheets.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';
import 'partner_schedule_screen.dart';

class _DragCoursePayload {
  final CourseItem course;
  final int originWeek;

  const _DragCoursePayload({
    required this.course,
    required this.originWeek,
  });
}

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

  // 拖拽调课实时状态（仅在拖拽期间生效，平时零开销）
  _DragCoursePayload? _dragging;
  int? _hoverWeekday;
  int? _hoverStartPeriod;
  bool _hoverConflict = false;
  bool _hoverOverflow = false;
  bool _hoverCancelZone = false;
  Timer? _edgeFlipTimer;
  int _edgeFlipDir = 0; // -1 上一周, 1 下一周, 0 无

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: (widget.controller.selectedWeek - 1).clamp(0, 24),
    );
  }

  @override
  void dispose() {
    _edgeFlipTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _clearEdgeFlip() {
    _edgeFlipTimer?.cancel();
    _edgeFlipTimer = null;
    _edgeFlipDir = 0;
  }

  void _updateEdgeFlip(double globalX, double screenWidth) {
    final totalWeeks = widget.controller.profile.totalWeeks;
    final selWeek = widget.controller.selectedWeek;
    int dir = 0;
    if (globalX < 34 && selWeek > 1) {
      dir = -1;
    } else if (globalX > screenWidth - 34 && selWeek < totalWeeks) {
      dir = 1;
    }
    if (dir == _edgeFlipDir) return;
    _clearEdgeFlip();
    if (dir == 0) return;
    _edgeFlipDir = dir;
    _edgeFlipTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _dragging == null) return;
      final nextWeek = (widget.controller.selectedWeek + dir).clamp(
        1,
        widget.controller.profile.totalWeeks,
      );
      if (nextWeek != widget.controller.selectedWeek) {
        HapticFeedback.selectionClick();
        _jumpToWeek(nextWeek);
      }
      _clearEdgeFlip();
    });
  }

  void _onDragStart(_DragCoursePayload payload) {
    HapticFeedback.mediumImpact();
    setState(() {
      _dragging = payload;
      _hoverWeekday = payload.course.weekday;
      _hoverStartPeriod = payload.course.startPeriod;
      _hoverConflict = false;
      _hoverOverflow = false;
      _hoverCancelZone = false;
    });
  }

  void _onDragEndReset() {
    _clearEdgeFlip();
    if (!mounted) return;
    setState(() {
      _dragging = null;
      _hoverWeekday = null;
      _hoverStartPeriod = null;
      _hoverConflict = false;
      _hoverOverflow = false;
      _hoverCancelZone = false;
    });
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
          showGlassToast(
            context,
            '学期课表切换完成',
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
  }

  Future<void> _handleMoreMenu(String action) async {
    try {
      switch (action) {
        case 'partner_menu':
          await _showPartnerSwitcher(context);
          break;
        case 'adjustments':
          await showAdjustmentHistorySheet(
            context: context,
            controller: widget.controller,
          );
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
                    value: 'adjustments',
                    child: Row(
                      children: [
                        Icon(
                          Icons.history_toggle_off_rounded,
                          size: 19,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          widget.controller.currentSemesterAdjustments.isEmpty
                              ? '本学期调课记录'
                              : '本学期调课记录 (${widget.controller.currentSemesterAdjustments.length})',
                          style: const TextStyle(fontSize: 13.5),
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
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                physics: _dragging != null
                    ? const NeverScrollableScrollPhysics()
                    : null,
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
                    canDrag: !viewingPartner && settings.enableDragReschedule,
                    draggingPayload: _dragging,
                    hoverWeekday: weekNum == selWeek ? _hoverWeekday : null,
                    hoverStartPeriod:
                        weekNum == selWeek ? _hoverStartPeriod : null,
                    hoverConflict: _hoverConflict,
                    hoverOverflow: _hoverOverflow,
                    onDragStart: _onDragStart,
                    onDragEnd: _onDragEndReset,
                    onDragHover: (
                      weekday,
                      startPeriod,
                      hasConflict,
                      overflow,
                      globalX,
                    ) {
                      _updateEdgeFlip(
                        globalX,
                        MediaQuery.of(context).size.width,
                      );
                      if (_hoverWeekday != weekday ||
                          _hoverStartPeriod != startPeriod ||
                          _hoverConflict != hasConflict ||
                          _hoverOverflow != overflow) {
                        setState(() {
                          _hoverWeekday = weekday;
                          _hoverStartPeriod = startPeriod;
                          _hoverConflict = hasConflict;
                          _hoverOverflow = overflow;
                        });
                      }
                    },
                    onDropCourse: (payload, targetWeek, weekday, startPeriod,
                        overflow) {
                      _onDragEndReset();
                      if (overflow) {
                        showGlassToast(
                          context,
                          '该课程共 ${payload.course.span} 节，超出当天可用节次范围',
                          icon: Icons.warning_amber_rounded,
                        );
                        return;
                      }
                      if (targetWeek == payload.originWeek &&
                          weekday == payload.course.weekday &&
                          startPeriod == payload.course.startPeriod) {
                        return;
                      }
                      showRescheduleConfirmSheet(
                        context: context,
                        controller: widget.controller,
                        course: payload.course,
                        originWeek: payload.originWeek,
                        initialTargetWeek: targetWeek,
                        initialTargetWeekday: weekday,
                        initialTargetStartPeriod: startPeriod,
                      );
                    },
                  );
                },
              ),

              // 拖拽过程中的顶部实时位置提示胶囊（不遮挡目标网格，读真实作息时间）
              if (_dragging != null &&
                  _hoverWeekday != null &&
                  _hoverStartPeriod != null)
                Positioned(
                  top: 4,
                  left: 16,
                  right: 16,
                  child: IgnorePointer(
                    child: Center(
                      child: _DragPositionPill(
                        controller: widget.controller,
                        weekNumber: selWeek,
                        weekday: _hoverWeekday!,
                        startPeriod: _hoverStartPeriod!,
                        span: _dragging!.course.span,
                        hasConflict: _hoverConflict,
                        overflow: _hoverOverflow,
                      ),
                    ),
                  ),
                ),

              // 拖拽时底部自然浮现的「本次停课」投放胶囊
              if (_dragging != null)
                Positioned(
                  left: 36,
                  right: 36,
                  bottom: 92,
                  child: DragTarget<_DragCoursePayload>(
                    onWillAcceptWithDetails: (_) {
                      if (!_hoverCancelZone) {
                        HapticFeedback.lightImpact();
                        setState(() => _hoverCancelZone = true);
                      }
                      return true;
                    },
                    onLeave: (_) {
                      if (_hoverCancelZone) {
                        setState(() => _hoverCancelZone = false);
                      }
                    },
                    onAcceptWithDetails: (details) {
                      final p = details.data;
                      _onDragEndReset();
                      showCancelOnceConfirmSheet(
                        context: context,
                        controller: widget.controller,
                        course: p.course,
                        weekNumber: p.originWeek,
                      );
                    },
                    builder: (ctx, _, _) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: _hoverCancelZone
                              ? scheme.errorContainer.withValues(alpha: 0.94)
                              : scheme.surface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _hoverCancelZone
                                ? scheme.error
                                : scheme.outlineVariant,
                            width: _hoverCancelZone ? 1.6 : 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.event_busy_rounded,
                              size: 18,
                              color: _hoverCancelZone
                                  ? scheme.error
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _hoverCancelZone ? '松手将本次设为停课' : '拖到此处 · 本次停课',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _hoverCancelZone
                                    ? scheme.error
                                    : scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DragPositionPill extends StatelessWidget {
  final AppController controller;
  final int weekNumber;
  final int weekday;
  final int startPeriod;
  final int span;
  final bool hasConflict;
  final bool overflow;

  const _DragPositionPill({
    required this.controller,
    required this.weekNumber,
    required this.weekday,
    required this.startPeriod,
    required this.span,
    required this.hasConflict,
    required this.overflow,
  });

  static const _days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final endPeriod = (startPeriod + span - 1).clamp(startPeriod, 11);
    final startStr = controller.periodOf(startPeriod).start;
    final endStr = controller.periodOf(endPeriod).end;

    final Color accent = overflow
        ? scheme.error
        : (hasConflict ? scheme.tertiary : scheme.primary);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            overflow
                ? '超出当日可用节次（最多至第11节）'
                : '第$weekNumber周 · ${_days[(weekday - 1).clamp(0, 6)]} 第$startPeriod-$endPeriod节${hasConflict ? '（已有课程）' : ''}',
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          if (!overflow)
            Text(
              '$startStr — $endStr',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _SingleWeekTimetableView extends StatelessWidget {
  final int weekNumber;
  final AppController controller;
  final double cardOpacity;
  final GlobalKey repaintKey;
  final List<CourseItem> sourceCourses;
  final bool canDrag;
  final _DragCoursePayload? draggingPayload;
  final int? hoverWeekday;
  final int? hoverStartPeriod;
  final bool hoverConflict;
  final bool hoverOverflow;
  final ValueChanged<_DragCoursePayload> onDragStart;
  final VoidCallback onDragEnd;
  final void Function(
    int weekday,
    int startPeriod,
    bool hasConflict,
    bool overflow,
    double globalX,
  ) onDragHover;
  final void Function(
    _DragCoursePayload payload,
    int targetWeek,
    int weekday,
    int startPeriod,
    bool overflow,
  ) onDropCourse;

  const _SingleWeekTimetableView({
    required this.weekNumber,
    required this.controller,
    required this.cardOpacity,
    required this.repaintKey,
    required this.sourceCourses,
    required this.canDrag,
    required this.draggingPayload,
    required this.hoverWeekday,
    required this.hoverStartPeriod,
    required this.hoverConflict,
    required this.hoverOverflow,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onDragHover,
    required this.onDropCourse,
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

                      return DragTarget<_DragCoursePayload>(
                        onWillAcceptWithDetails: (_) => true,
                        onMove: (details) {
                          final box =
                              repaintKey.currentContext?.findRenderObject()
                                  as RenderBox?;
                          if (box == null) return;
                          final local = box.globalToLocal(details.offset);
                          final col = ((local.dx - _timeColWidth) / dayColWidth)
                              .floor()
                              .clamp(0, 6);
                          final weekday = col + 1;
                          final rawStart = (local.dy / _rowHeight).round() + 1;
                          final span = details.data.course.span;
                          final clampedStart = rawStart.clamp(1, maxPeriods);
                          final overflow = (clampedStart + span - 1) > maxPeriods;
                          final effEnd =
                              (clampedStart + span - 1).clamp(clampedStart, maxPeriods);
                          final hasConflict = sourceCourses.any((c) {
                            if (c.id == details.data.course.id &&
                                weekNumber == details.data.originWeek) {
                              return false;
                            }
                            if (!c.isInWeek(weekNumber)) return false;
                            if (c.weekday != weekday) return false;
                            return !(c.endPeriod < clampedStart ||
                                c.startPeriod > effEnd);
                          });
                          onDragHover(
                            weekday,
                            clampedStart,
                            hasConflict,
                            overflow,
                            details.offset.dx + (dayColWidth * 0.5),
                          );
                        },
                        onAcceptWithDetails: (details) {
                          final box =
                              repaintKey.currentContext?.findRenderObject()
                                  as RenderBox?;
                          int weekday = hoverWeekday ?? details.data.course.weekday;
                          int startP =
                              hoverStartPeriod ?? details.data.course.startPeriod;
                          bool overflow = hoverOverflow;
                          if (box != null) {
                            final local = box.globalToLocal(details.offset);
                            weekday =
                                ((local.dx - _timeColWidth) / dayColWidth)
                                    .floor()
                                    .clamp(0, 6) +
                                1;
                            startP =
                                (local.dy / _rowHeight).round().clamp(0, maxPeriods - 1) +
                                1;
                            overflow =
                                (startP + details.data.course.span - 1) > maxPeriods;
                          }
                          onDropCourse(
                            details.data,
                            weekNumber,
                            weekday,
                            startP,
                            overflow,
                          );
                        },
                        builder: (ctx, _, _) {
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
                                            color: scheme.outlineVariant
                                                .withValues(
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
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                                ),
                                                Text(
                                                  pt.end,
                                                  style: TextStyle(
                                                    fontSize: 8.6,
                                                    color: scheme
                                                        .onSurfaceVariant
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

                                // 拖拽悬停时的柔和目标槽位高亮框
                                if (draggingPayload != null &&
                                    hoverWeekday != null &&
                                    hoverStartPeriod != null)
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 140),
                                    curve: Curves.easeOutCubic,
                                    left: _timeColWidth +
                                        (hoverWeekday! - 1) * dayColWidth +
                                        1.5,
                                    top: (hoverStartPeriod! - 1) * _rowHeight +
                                        2,
                                    width: dayColWidth - 3,
                                    height: (draggingPayload!.course.span
                                                .clamp(
                                                  1,
                                                  (maxPeriods -
                                                          hoverStartPeriod! +
                                                          1)
                                                      .clamp(1, maxPeriods),
                                                )) *
                                            _rowHeight -
                                        4,
                                    child: IgnorePointer(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: (hoverOverflow
                                                  ? scheme.error
                                                  : (hoverConflict
                                                      ? scheme.tertiary
                                                      : scheme.primary))
                                              .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          border: Border.all(
                                            color: (hoverOverflow
                                                    ? scheme.error
                                                    : (hoverConflict
                                                        ? scheme.tertiary
                                                        : scheme.primary))
                                                .withValues(alpha: 0.78),
                                            width: 1.6,
                                          ),
                                        ),
                                      ),
                                    ),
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
                activeWeek: weekNumber,
                readOnly: !canDrag && controller.viewingPartnerInSchedule,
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

    // 精简版课表小方块：仅展示【课程名称 + 智能精简地点】，支持长按拖拽临时调课
    for (final c in activeCourses) {
      final glass = AppThemes.courseGlassStyle(
        courseName: c.name,
        settings: controller.themeSettings,
        brightness: brightness,
      );
      final shortRoom = RoomShortener.shorten(c.room);
      final double nameFontSize = c.name.length >= 8 ? 9.6 : 10.4;
      final blockWidth = dayColWidth - 3;
      final blockHeight = c.span * _rowHeight - 4;

      Widget buildCardVisual({bool elevated = false}) {
        return Container(
          width: blockWidth,
          height: blockHeight,
          decoration: BoxDecoration(
            color: glass.background,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: elevated ? scheme.primary : glass.border,
              width: elevated ? 1.5 : 1.0,
            ),
            boxShadow: elevated
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Column(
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
              // 克制的已调课右上角小标识
              if (c.isLocallyAdjusted)
                Positioned(
                  right: 2.5,
                  top: 6.5,
                  child: Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      color: glass.accentBar.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 9.5,
                      color: glass.titleColor.withValues(alpha: 0.85),
                    ),
                  ),
                ),
            ],
          ),
        );
      }

      final tapTarget = GestureDetector(
        onTap: () => showCourseDetailSheet(
          context: context,
          course: c,
          controller: controller,
          activeWeek: weekNumber,
          readOnly: controller.viewingPartnerInSchedule,
        ),
        child: buildCardVisual(),
      );

      final Widget tileWidget = canDrag
          ? LongPressDraggable<_DragCoursePayload>(
              delay: const Duration(milliseconds: 380),
              hapticFeedbackOnStart: false,
              data: _DragCoursePayload(course: c, originWeek: weekNumber),
              onDragStarted: () => onDragStart(
                _DragCoursePayload(course: c, originWeek: weekNumber),
              ),
              onDraggableCanceled: (_, _) => onDragEnd(),
              onDragEnd: (_) => onDragEnd(),
              feedback: Material(
                color: Colors.transparent,
                child: Transform.scale(
                  scale: 1.04,
                  child: buildCardVisual(elevated: true),
                ),
              ),
              childWhenDragging: Opacity(
                opacity: 0.26,
                child: buildCardVisual(),
              ),
              child: tapTarget,
            )
          : tapTarget;

      widgets.add(
        Positioned(
          left: _timeColWidth + (c.weekday - 1) * dayColWidth + 1.5,
          top: (c.startPeriod - 1) * _rowHeight + 2,
          width: blockWidth,
          height: blockHeight,
          child: tileWidget,
        ),
      );
    }

    return widgets;
  }
}
