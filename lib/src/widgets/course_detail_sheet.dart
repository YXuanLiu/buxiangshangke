import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../utils/campus_location_helper.dart';
import '../utils/week_parser.dart';
import 'course_reschedule_sheets.dart';
import 'glass_modal.dart';

Future<void> showCourseDetailSheet({
  required BuildContext context,
  required CourseItem course,
  required AppController controller,
  int? activeWeek,
  bool readOnly = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final startP = controller.periodOf(course.startPeriod);
  final endP = controller.periodOf(course.endPeriod);
  const weekNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  final effectiveWeek = activeWeek ?? controller.selectedWeek;
  final adj = controller.findAdjustmentById(course.adjustmentId);

  await showGlassBottomSheet<void>(
    context: context,
    builder: (ctx) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    course.name,
                    style: TextStyle(
                      fontSize: 19.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                if (course.isLocallyAdjusted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '已调课',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  )
                else if (course.isCustom)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '自定义',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // 点击上课地点可直接查教学楼位置并调起地图导航
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: course.room.trim().isEmpty
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      CampusLocationHelper.showRoomLocationSheet(
                        context,
                        room: course.room,
                        campus: course.campus,
                      );
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.place_outlined, size: 19, color: scheme.primary),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 66,
                      child: Text(
                        '上课地点',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        [
                          if (course.room.isNotEmpty) course.room else '未指定教室',
                          if (course.campus.isNotEmpty) '(${course.campus})',
                        ].join(' '),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    if (course.room.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.navigation_outlined,
                              size: 13,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '位置导航',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            _InfoRow(
              icon: Icons.person_outline_rounded,
              label: '任课教师',
              value: course.teacher.isEmpty ? '未填写' : course.teacher,
            ),
            _InfoRow(
              icon: Icons.schedule_rounded,
              label: '上课节次',
              value:
                  '${weekNames[(course.weekday - 1).clamp(0, 6)]} 第${course.startPeriod}-${course.endPeriod}节 (${startP.start} - ${endP.end})',
            ),
            _InfoRow(
              icon: Icons.date_range_outlined,
              label: '教学周次',
              value: course.weeksText.isEmpty ? '全学期' : course.weeksText,
            ),
            if (course.credit.isNotEmpty || course.category.isNotEmpty)
              _InfoRow(
                icon: Icons.school_outlined,
                label: '课程信息',
                value: [
                  if (course.category.isNotEmpty) course.category,
                  if (course.credit.isNotEmpty) '${course.credit} 学分',
                  if (course.courseCode.isNotEmpty) '代码 ${course.courseCode}',
                ].join(' · '),
              ),

            // 已调整课程详情对比卡片与一键恢复
            if (course.isLocallyAdjusted && adj != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.36),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '原安排：${adj.originDisplay}',
                      style: TextStyle(
                        fontSize: 12.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '现安排：${adj.targetDisplay}${adj.targetRoom.isNotEmpty ? ' · ${adj.targetRoom}' : ''}',
                      style: TextStyle(
                        fontSize: 12.6,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '调整范围：${adj.scopeDisplay}',
                      style: TextStyle(
                        fontSize: 11.8,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!readOnly) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await controller.revertAdjustment(adj.id);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (context.mounted) {
                              showGlassToast(
                                context,
                                '已恢复「${course.name}」原安排',
                                icon: Icons.restore_rounded,
                              );
                            }
                          },
                          icon: const Icon(Icons.restore_rounded, size: 17),
                          label: const Text('恢复原安排'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            if (!readOnly && !course.isCustom) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        showRescheduleConfirmSheet(
                          context: context,
                          controller: controller,
                          course: course,
                          originWeek: effectiveWeek,
                          initialTargetWeek: effectiveWeek,
                          initialTargetWeekday: course.weekday,
                          initialTargetStartPeriod: course.startPeriod,
                        );
                      },
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('调课 / 补课', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        showCancelOnceConfirmSheet(
                          context: context,
                          controller: controller,
                          course: course,
                          weekNumber: effectiveWeek,
                        );
                      },
                      icon: Icon(
                        Icons.event_busy_rounded,
                        size: 17,
                        color: scheme.tertiary,
                      ),
                      label: Text(
                        '本次停课',
                        style: TextStyle(fontSize: 13, color: scheme.tertiary),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            if (!readOnly && course.isCustom) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await controller.removeCourse(course.id);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      showGlassToast(context, '已删除「${course.name}」');
                    }
                  },
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  label: Text(
                    '删除该自定义日程',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: scheme.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 66,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showAddCustomCourseDialog({
  required BuildContext context,
  required AppController controller,
}) async {
  final nameCtrl = TextEditingController();
  final roomCtrl = TextEditingController();
  final teacherCtrl = TextEditingController();
  final weeksCtrl = TextEditingController(text: '1-${controller.profile.totalWeeks}周');
  int weekday = DateTime.now().weekday;
  int startP = 1;
  int endP = 2;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          const weekNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 4,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '添加自定义课程 / 日程',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '课程 / 事项名称 *',
                      hintText: '如：水处理实验补课 / 雅思口语练习',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: roomCtrl,
                          decoration: const InputDecoration(
                            labelText: '地点 / 教室',
                            hintText: '如：明理楼 308',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: teacherCtrl,
                          decoration: const InputDecoration(
                            labelText: '教师 / 备注',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: weeksCtrl,
                    decoration: const InputDecoration(
                      labelText: '周次范围',
                      hintText: '如：1-16周 或 5-13周(单),15周',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: weekday,
                          decoration: const InputDecoration(labelText: '星期'),
                          items: List.generate(
                            7,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(weekNames[i]),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setModalState(() => weekday = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: startP,
                          decoration: const InputDecoration(labelText: '起始节'),
                          items: List.generate(
                            11,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('第${i + 1}节'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) {
                              setModalState(() {
                                startP = v;
                                if (endP < startP) endP = startP;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: endP,
                          decoration: const InputDecoration(labelText: '结束节'),
                          items: List.generate(
                            11,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('第${i + 1}节'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null && v >= startP) {
                              setModalState(() => endP = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () async {
                      final title = nameCtrl.text.trim();
                      if (title.isEmpty) return;
                      final wText = weeksCtrl.text.trim();
                      final weeks = WeekParser.parseWeeks(wText);
                      final item = CourseItem(
                        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                        name: title,
                        room: roomCtrl.text.trim(),
                        teacher: teacherCtrl.text.trim(),
                        weekday: weekday,
                        startPeriod: startP,
                        endPeriod: endP,
                        weeksText: wText,
                        weeks: weeks.isEmpty
                            ? List.generate(
                                controller.profile.totalWeeks,
                                (i) => i + 1,
                              )
                            : weeks,
                        xnm: controller.profile.currentXnm,
                        xqm: controller.profile.currentXqm,
                        isCustom: true,
                      );
                      await controller.addCustomCourse(item);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('保存到课表'),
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
