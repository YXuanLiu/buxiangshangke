import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../utils/room_shortener.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';

/// 精细化课前提醒配置页
/// 支持：
/// 1. 自主选择提前提醒分钟数（5 / 10 / 15 / 20 / 30 分钟或自定义输入）
/// 2. 独立开关是否响铃发声（响铃+震动 vs 静音通知栏提醒）
/// 3. 按「整门课程」勾选，或展开单独勾选「某一节课（星期几第几节）」
class ClassReminderScreen extends StatefulWidget {
  final AppController controller;

  const ClassReminderScreen({super.key, required this.controller});

  @override
  State<ClassReminderScreen> createState() => _ClassReminderScreenState();
}

class _ClassReminderScreenState extends State<ClassReminderScreen> {
  final Set<String> _expandedCourseNames = {};

  static const List<String> _weekNames = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  static const List<int> _presetMinutes = [5, 10, 15, 20, 30];

  Future<void> _pickCustomMinutes(BuildContext context, int current) async {
    final ctrl = TextEditingController(text: current.toString());
    await showGlassDialog<void>(
      context: context,
      builder: (ctx) => GlassModalCard(
        icon: Icons.timer_outlined,
        title: '自定义提前分钟数',
        subtitle: '可输入 1 ~ 120 分钟内的任意整数',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final v = int.tryParse(ctrl.text.trim());
              if (v != null && v >= 1 && v <= 120) {
                await widget.controller.updateThemeSettings(
                  widget.controller.themeSettings.copyWith(
                    classRemindMinutes: v,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              }
            },
            child: const Text('确定'),
          ),
        ],
        child: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            suffixText: '分钟',
            hintText: '例如：25',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final settings = widget.controller.themeSettings;
        final cardAlpha = settings.cardOpacity;
        final courses = widget.controller.courses;
        final muted = settings.mutedRemindCourseIds;

        // 按课程名分组，内部按星期与节次排序
        final Map<String, List<CourseItem>> grouped = {};
        for (final c in courses) {
          grouped.putIfAbsent(c.name, () => []).add(c);
        }
        for (final list in grouped.values) {
          list.sort((a, b) {
            if (a.weekday != b.weekday) return a.weekday.compareTo(b.weekday);
            return a.startPeriod.compareTo(b.startPeriod);
          });
        }
        final sortedNames = grouped.keys.toList()..sort();

        return DynamicBackgroundScaffold(
          settings: settings,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('课前精准提醒定制'),
              actions: [
                TextButton.icon(
                  onPressed: () => widget.controller.notifyWidget
                      .sendTestNotification(playSound: settings.classRemindRing),
                  icon: const Icon(Icons.notifications_active_outlined, size: 17),
                  label: const Text('发测试提醒'),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
              children: [
                // 1. 总开关 + 提前时间 + 是否响铃
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '开启课前自动提醒',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          settings.notifyUpcomingClass
                              ? '已启用 · 自动按单双周与下方勾选课程排程'
                              : '开启后将在所选课程上课前自动发出提醒',
                          style: const TextStyle(fontSize: 12),
                        ),
                        value: settings.notifyUpcomingClass,
                        onChanged: (v) async {
                          if (v) {
                            await widget.controller.notifyWidget
                                .requestPermissionIfNeeded();
                          }
                          await widget.controller.updateThemeSettings(
                            settings.copyWith(notifyUpcomingClass: v),
                          );
                        },
                      ),
                      const Divider(height: 18),
                      Text(
                        '提前提醒时间（当前：提前 ${settings.classRemindMinutes} 分钟）',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ..._presetMinutes.map((m) {
                            final selected = settings.classRemindMinutes == m;
                            return ChoiceChip(
                              label: Text('$m 分钟'),
                              selected: selected,
                              showCheckmark: false,
                              onSelected: (_) => widget.controller
                                  .updateThemeSettings(
                                    settings.copyWith(classRemindMinutes: m),
                                  ),
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(Icons.edit_outlined, size: 15),
                            label: Text(
                              _presetMinutes.contains(
                                    settings.classRemindMinutes,
                                  )
                                  ? '自定义'
                                  : '自定义 (${settings.classRemindMinutes}分)',
                            ),
                            onPressed: () => _pickCustomMinutes(
                              context,
                              settings.classRemindMinutes,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          settings.classRemindRing
                              ? Icons.volume_up_rounded
                              : Icons.notifications_off_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text(
                          '提醒时响铃与震动',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          settings.classRemindRing
                              ? '当前：响铃 + 震动（适合早八防睡过）'
                              : '当前：静音通知（仅显示任务栏通知，图书馆不打扰）',
                          style: const TextStyle(fontSize: 11.8),
                        ),
                        value: settings.classRemindRing,
                        onChanged: (v) => widget.controller.updateThemeSettings(
                          settings.copyWith(classRemindRing: v),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 2. 选择需要提醒的课程 / 单节课
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '选择需要提醒的课程 / 单节课',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (courses.isNotEmpty)
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => widget.controller
                                .updateThemeSettings(
                                  settings.copyWith(mutedRemindCourseIds: {}),
                                ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('全选', style: TextStyle(fontSize: 12)),
                          ),
                          TextButton(
                            onPressed: () => widget.controller
                                .updateThemeSettings(
                                  settings.copyWith(
                                    mutedRemindCourseIds: courses
                                        .map((c) => c.id)
                                        .toSet(),
                                  ),
                                ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('全不选', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (courses.isEmpty)
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        '导入课表后即可在此按整门课或单节课勾选提醒~',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                else
                  ...sortedNames.map((courseName) {
                    final sessions = grouped[courseName]!;
                    final enabledCount = sessions
                        .where((s) => !muted.contains(s.id))
                        .length;
                    final allOn = enabledCount == sessions.length;
                    final noneOn = enabledCount == 0;
                    final expanded = _expandedCourseNames.contains(courseName);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        opacityOverride: cardAlpha,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Checkbox(
                                  tristate: true,
                                  value: allOn ? true : (noneOn ? false : null),
                                  onChanged: (_) {
                                    final nextMuted = {...muted};
                                    if (allOn) {
                                      for (final s in sessions) {
                                        nextMuted.add(s.id);
                                      }
                                    } else {
                                      for (final s in sessions) {
                                        nextMuted.remove(s.id);
                                      }
                                    }
                                    widget.controller.updateThemeSettings(
                                      settings.copyWith(
                                        mutedRemindCourseIds: nextMuted,
                                      ),
                                    );
                                  },
                                ),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      setState(() {
                                        if (expanded) {
                                          _expandedCourseNames.remove(
                                            courseName,
                                          );
                                        } else {
                                          _expandedCourseNames.add(courseName);
                                        }
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            courseName,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            '已开启 $enabledCount/${sessions.length} 个上课时段 · 点此可单独选某节课',
                                            style: TextStyle(
                                              fontSize: 11.2,
                                              color: enabledCount > 0
                                                  ? scheme.primary
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setState(() {
                                      if (expanded) {
                                        _expandedCourseNames.remove(courseName);
                                      } else {
                                        _expandedCourseNames.add(courseName);
                                      }
                                    });
                                  },
                                  icon: Icon(
                                    expanded
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                  ),
                                ),
                              ],
                            ),
                            if (expanded) ...[
                              const Divider(height: 8),
                              ...sessions.map((s) {
                                final isOn = !muted.contains(s.id);
                                final pTime = widget.controller.periodOf(
                                  s.startPeriod,
                                );
                                final roomStr = RoomShortener.shorten(s.room);
                                return CheckboxListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.only(
                                    left: 24,
                                    right: 6,
                                  ),
                                  controlAffinity:
                                      ListTileControlAffinity.trailing,
                                  value: isOn,
                                  title: Text(
                                    '${_weekNames[(s.weekday - 1).clamp(0, 6)]} 第${s.startPeriod}-${s.endPeriod}节 (${pTime.start})',
                                    style: TextStyle(
                                      fontSize: 12.8,
                                      fontWeight: isOn
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      if (roomStr.isNotEmpty) '@$roomStr',
                                      if (s.weeksText.isNotEmpty) s.weeksText,
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onChanged: (val) {
                                    final nextMuted = {...muted};
                                    if (val == true) {
                                      nextMuted.remove(s.id);
                                    } else {
                                      nextMuted.add(s.id);
                                    }
                                    widget.controller.updateThemeSettings(
                                      settings.copyWith(
                                        mutedRemindCourseIds: nextMuted,
                                      ),
                                    );
                                  },
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}
