import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import 'glass_modal.dart';

const List<String> _kDayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String _dayName(int weekday) => _kDayNames[(weekday - 1).clamp(0, 6)];

enum _RescheduleChoice { moveOnce, moveFromWeek, copyOnce, swapOnce }

/// 拖拽松手后或手动调课弹出毛玻璃确认面板
Future<void> showRescheduleConfirmSheet({
  required BuildContext context,
  required AppController controller,
  required CourseItem course,
  required int originWeek,
  required int initialTargetWeek,
  required int initialTargetWeekday,
  required int initialTargetStartPeriod,
}) async {
  final totalWeeks = controller.profile.totalWeeks;
  final span = course.span;
  final maxStart = (11 - span + 1).clamp(1, 11);

  int targetWeek = initialTargetWeek.clamp(1, totalWeeks);
  int targetWeekday = initialTargetWeekday.clamp(1, 7);
  int targetStart = initialTargetStartPeriod.clamp(1, maxStart);
  _RescheduleChoice choice = _RescheduleChoice.moveOnce;
  bool editRoom = false;
  final roomCtrl = TextEditingController(text: course.room);

  await showGlassBottomSheet<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final scheme = Theme.of(ctx).colorScheme;
          final targetEnd = (targetStart + span - 1).clamp(targetStart, 11);
          final startTime = controller.periodOf(targetStart).start;
          final endTime = controller.periodOf(targetEnd).end;

          // 检测目标时段冲突课程（排除被拖动课程自身在原位置的情况）
          final conflicts = controller.courses.where((c) {
            if (c.id == course.id && targetWeek == originWeek) return false;
            if (!c.isInWeek(targetWeek)) return false;
            if (c.weekday != targetWeekday) return false;
            return !(c.endPeriod < targetStart || c.startPeriod > targetEnd);
          }).toList();

          // 满足单门冲突且节次长度适合互换时提供「交换两门课程」选项
          final CourseItem? swappable = conflicts.length == 1 &&
                  (course.startPeriod + conflicts.first.span - 1) <= 11 &&
                  (conflicts.first.startPeriod + span - 1) <= 11
              ? conflicts.first
              : null;

          if (choice == _RescheduleChoice.swapOnce && swappable == null) {
            choice = _RescheduleChoice.moveOnce;
          }

          final sameSlot = targetWeek == originWeek &&
              targetWeekday == course.weekday &&
              targetStart == course.startPeriod &&
              (!editRoom || roomCtrl.text.trim() == course.room);

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 6,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '调整课程',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text(
                    course.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '第$originWeek周 ${_dayName(course.weekday)} 第${course.startPeriod}-${course.endPeriod}节  →  第$targetWeek周 ${_dayName(targetWeekday)} 第$targetStart-$targetEnd节 ($startTime-$endTime)',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 跨周 / 星期 / 节次微调行（兼顾不习惯跨屏拖拽的同学）
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.34,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '目标周次',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: targetWeek > 1
                              ? () => setModalState(() => targetWeek--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline_rounded,
                              size: 20),
                        ),
                        Text(
                          '第 $targetWeek 周',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: targetWeek < totalWeeks
                              ? () => setModalState(() => targetWeek++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              size: 20),
                        ),
                      ],
                    ),
                  ),

                  // 目标时段课程冲突友好提示
                  if (conflicts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: scheme.tertiaryContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.tertiary.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: scheme.onTertiaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '该时间已有课程：${conflicts.first.name}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onTertiaryContainer,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_dayName(conflicts.first.weekday)} 第${conflicts.first.startPeriod}-${conflicts.first.endPeriod}节${conflicts.first.room.isNotEmpty ? ' · ${conflicts.first.room}' : ''}。${swappable != null ? '可选择下方「交换两门课程」，或保留两门课程共存。' : '确认后两门课程将共存显示，也可取消重选时间。'}',
                                  style: TextStyle(
                                    fontSize: 11.4,
                                    height: 1.38,
                                    color: scheme.onTertiaryContainer
                                        .withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  _OptionCard(
                    selected: choice == _RescheduleChoice.moveOnce,
                    title: '仅调整本次课程',
                    subtitle: originWeek == targetWeek
                        ? '只修改第$originWeek周的这一次上课安排'
                        : '将第$originWeek周的本次课移至第$targetWeek周',
                    onTap: () =>
                        setModalState(() => choice = _RescheduleChoice.moveOnce),
                  ),
                  const SizedBox(height: 7),
                  _OptionCard(
                    selected: choice == _RescheduleChoice.moveFromWeek,
                    title: '从本周起调整',
                    subtitle: '修改本学期第$originWeek周及之后符合原周次规则的课程',
                    onTap: () => setModalState(
                      () => choice = _RescheduleChoice.moveFromWeek,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _OptionCard(
                    selected: choice == _RescheduleChoice.copyOnce,
                    title: '复制为一次补课',
                    subtitle: '保留原课程，在第$targetWeek周目标时间新增一次课程',
                    onTap: () =>
                        setModalState(() => choice = _RescheduleChoice.copyOnce),
                  ),
                  if (swappable != null) ...[
                    const SizedBox(height: 7),
                    _OptionCard(
                      selected: choice == _RescheduleChoice.swapOnce,
                      title: '交换两门课程',
                      subtitle:
                          '仅交换「${course.name}」与「${swappable.name}」本次的上课时间',
                      onTap: () => setModalState(
                        () => choice = _RescheduleChoice.swapOnce,
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // 简洁可选的教室修改入口（默认沿用原教室）
                  if (!editRoom)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setModalState(() => editRoom = true),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.edit_location_alt_outlined,
                            size: 16),
                        label: Text(
                          '修改教室（当前沿用：${course.room.isEmpty ? '未指定' : course.room}）',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                  else
                    TextField(
                      controller: roomCtrl,
                      decoration: const InputDecoration(
                        labelText: '目标教室（留空则沿用原教室）',
                        hintText: '例如：博学 7-201',
                      ),
                    ),

                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('取消'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: sameSlot
                              ? null
                              : () async {
                                  final newRoom = editRoom
                                      ? roomCtrl.text.trim()
                                      : '';
                                  if (choice == _RescheduleChoice.swapOnce &&
                                      swappable != null) {
                                    final gid =
                                        await controller.swapTwoCoursesOnce(
                                      first: course,
                                      second: swappable,
                                      firstWeek: originWeek,
                                      secondWeek: targetWeek,
                                      firstNewRoom: newRoom,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (context.mounted) {
                                      showGlassToast(
                                        context,
                                        '已交换「${course.name}」与「${swappable.name}」本次时间',
                                        icon: Icons.swap_horiz_rounded,
                                        actionLabel: '撤销',
                                        onAction: () =>
                                            controller.revertAdjustment(gid),
                                      );
                                    }
                                    return;
                                  }

                                  final adjType = switch (choice) {
                                    _RescheduleChoice.moveOnce =>
                                      CourseAdjustmentType.moveOnce,
                                    _RescheduleChoice.moveFromWeek =>
                                      CourseAdjustmentType.moveFromWeek,
                                    _RescheduleChoice.copyOnce =>
                                      CourseAdjustmentType.copyOnce,
                                    _RescheduleChoice.swapOnce =>
                                      CourseAdjustmentType.moveOnce,
                                  };

                                  final adjId =
                                      await controller.applyCourseAdjustment(
                                    course: course,
                                    type: adjType,
                                    originWeek: originWeek,
                                    targetWeek: targetWeek,
                                    targetWeekday: targetWeekday,
                                    targetStartPeriod: targetStart,
                                    targetEndPeriod: targetEnd,
                                    targetRoom: newRoom,
                                  );
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                  if (context.mounted) {
                                    final desc = adjType ==
                                            CourseAdjustmentType.copyOnce
                                        ? '已为「${course.name}」添加第$targetWeek周 ${_dayName(targetWeekday)} 第$targetStart-$targetEnd节补课'
                                        : '已将「${course.name}」调整至第$targetWeek周 ${_dayName(targetWeekday)} 第$targetStart-$targetEnd节';
                                    showGlassToast(
                                      context,
                                      desc,
                                      icon: Icons.event_available_rounded,
                                      actionLabel: '撤销',
                                      onAction: () =>
                                          controller.revertAdjustment(adjId),
                                    );
                                  }
                                },
                          child: const Text(
                            '确认调整',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// 临时停课确认面板
Future<void> showCancelOnceConfirmSheet({
  required BuildContext context,
  required AppController controller,
  required CourseItem course,
  required int weekNumber,
}) async {
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (ctx) => GlassModalCard(
      icon: Icons.event_busy_rounded,
      title: '本次停课',
      subtitle: '仅取消第$weekNumber周的这一次安排，不影响其他教学周',
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('确认停课'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            course.name,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '第$weekNumber周 · ${_dayName(course.weekday)} 第${course.startPeriod}-${course.endPeriod}节',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '原始教务课表不会被删除，可随时在「调课记录」中恢复。',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  if (confirmed == true) {
    final id = await controller.applyCourseAdjustment(
      course: course,
      type: CourseAdjustmentType.cancelOnce,
      originWeek: weekNumber,
      targetWeek: weekNumber,
      targetWeekday: course.weekday,
      targetStartPeriod: course.startPeriod,
      targetEndPeriod: course.endPeriod,
    );
    if (context.mounted) {
      showGlassToast(
        context,
        '已将第$weekNumber周「${course.name}」设为本次停课',
        icon: Icons.event_busy_rounded,
        actionLabel: '撤销',
        onAction: () => controller.revertAdjustment(id),
      );
    }
  }
}

/// 本学期手动调课与停课记录管理面板（支持单条恢复与二次确认后全部恢复）
Future<void> showAdjustmentHistorySheet({
  required BuildContext context,
  required AppController controller,
}) async {
  await showGlassBottomSheet<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final scheme = Theme.of(ctx).colorScheme;
        final list = controller.currentSemesterAdjustments;
        final orphanedIds =
            controller.orphanedAdjustments.map((e) => e.id).toSet();

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '本学期调课记录 (${list.length})',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (list.isNotEmpty)
                    TextButton(
                      onPressed: () async {
                        final ok = await showGlassDialog<bool>(
                          context: ctx,
                          builder: (dCtx) => GlassModalCard(
                            icon: Icons.restore_rounded,
                            title: '恢复本学期全部调课？',
                            subtitle: '用户自行添加的自定义课程不会被删除',
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(dCtx).pop(false),
                                child: const Text('取消'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.of(dCtx).pop(true),
                                child: const Text('确认全部恢复'),
                              ),
                            ],
                            child: Text(
                              '将撤销本学期全部 ${list.length} 条手动调课与停课记录，恢复为教务原始排课，并同步更新提醒与微件。',
                              style: const TextStyle(fontSize: 13, height: 1.45),
                            ),
                          ),
                        );
                        if (ok == true) {
                          await controller
                              .revertAllCurrentSemesterAdjustments();
                          if (ctx.mounted) {
                            showGlassToast(
                              ctx,
                              '已恢复本学期全部原始课程安排',
                              icon: Icons.restore_rounded,
                            );
                          }
                        }
                      },
                      child: Text(
                        '全部恢复',
                        style: TextStyle(color: scheme.error, fontSize: 12.5),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 38,
                        color: scheme.primary.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '本学期暂无手动调课或停课记录',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '在周课表中长按课程方块拖动即可快速临时调课',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final a = list[idx];
                      final isOrphan = orphanedIds.contains(a.id);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.34,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          a.courseName,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.primary
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          a.scopeDisplay,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    a.type == CourseAdjustmentType.cancelOnce
                                        ? '原安排：${a.originDisplay}（已停课）'
                                        : '${a.originDisplay}  →  ${a.targetDisplay}${a.targetRoom.isNotEmpty ? ' · ${a.targetRoom}' : ''}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (isOrphan)
                                    Text(
                                      '提示：原教务课程变动后未匹配到，建议点右侧移除',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: scheme.error,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                await controller.revertAdjustment(a.id);
                                if (ctx.mounted) {
                                  showGlassToast(
                                    ctx,
                                    '已恢复「${a.courseName}」原安排',
                                    icon: Icons.restore_rounded,
                                  );
                                }
                              },
                              child: const Text('恢复'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _OptionCard extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _OptionCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary.withValues(alpha: 0.14)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.24),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.30),
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 19,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.2,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
