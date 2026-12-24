import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../utils/campus_location_helper.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';

class ExamsScreen extends StatelessWidget {
  final AppController controller;

  const ExamsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    final cardAlpha = controller.themeSettings.cardOpacity;

    final upcoming = controller.exams.where((e) => !e.isFinished(now)).toList()
      ..sort((a, b) {
        final da = a.startDateTime ?? DateTime(2099);
        final db = b.startDateTime ?? DateTime(2099);
        return da.compareTo(db);
      });

    final finished = controller.exams.where((e) => e.isFinished(now)).toList()
      ..sort((a, b) {
        final da = a.startDateTime ?? DateTime(1970);
        final db = b.startDateTime ?? DateTime(1970);
        return db.compareTo(da);
      });

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await controller.refreshData();
        } catch (e) {
          if (context.mounted) {
            showGlassToast(
              context,
              e.toString().replaceFirst('Exception: ', ''),
              icon: Icons.error_outline_rounded,
            );
          }
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Text(
            '考试安排',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '共查询到 ${controller.exams.length} 场考试记录，下拉可实时同步',
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),

          if (controller.exams.isEmpty)
            GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 46,
                    color: scheme.primary.withValues(alpha: 0.75),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '当前暂无考试排期记录',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '学校发布考场与座位号后下拉即可查看',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

          if (upcoming.isNotEmpty) ...[
            _SectionHeader(
              title: '待考科目（${upcoming.length}）',
              color: scheme.primary,
            ),
            const SizedBox(height: 8),
            ...upcoming.map(
              (exam) => _ExamCard(
                exam: exam,
                now: now,
                isFinished: false,
                cardOpacity: cardAlpha,
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (finished.isNotEmpty) ...[
            _SectionHeader(
              title: '已结束考试（${finished.length}）',
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            ...finished.map(
              (exam) => _ExamCard(
                exam: exam,
                now: now,
                isFinished: true,
                cardOpacity: cardAlpha,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _SectionHeader({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 15,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _ExamCard extends StatelessWidget {
  final ExamItem exam;
  final DateTime now;
  final bool isFinished;
  final double cardOpacity;

  const _ExamCard({
    required this.exam,
    required this.now,
    required this.isFinished,
    required this.cardOpacity,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = exam.daysUntil(now);

    return GlassCard(
      opacityOverride: cardOpacity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      child: Opacity(
        opacity: isFinished ? 0.65 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.courseName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          exam.semesterLabel,
                          if (exam.method.isNotEmpty) exam.method,
                          if (exam.credit.isNotEmpty) '${exam.credit} 学分',
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isFinished && days != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (days <= 7 ? scheme.error : scheme.primary)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      days == 0 ? '今天开考' : '剩 $days 天',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: days <= 7 ? scheme.error : scheme.primary,
                      ),
                    ),
                  )
                else if (isFinished)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '已结束',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _MetaChip(
                  icon: Icons.access_time_rounded,
                  text: exam.rawTime,
                ),
                GestureDetector(
                  onTap: exam.location.isEmpty || exam.location == '地点待定'
                      ? null
                      : () => CampusLocationHelper.showRoomLocationSheet(
                          context,
                          room: exam.location,
                          campus: exam.campus,
                        ),
                  child: _MetaChip(
                    icon: Icons.meeting_room_outlined,
                    text: [
                      exam.location,
                      if (exam.campus.isNotEmpty) '(${exam.campus})',
                      if (exam.location.isNotEmpty && exam.location != '地点待定')
                        '· 导航 ›',
                    ].join(' '),
                    highlight:
                        exam.location.isNotEmpty && exam.location != '地点待定',
                  ),
                ),
                if (exam.seatNumber.isNotEmpty)
                  _MetaChip(
                    icon: Icons.event_seat_outlined,
                    text: '座位号 ${exam.seatNumber}',
                  ),
                if (exam.teacher.isNotEmpty)
                  _MetaChip(
                    icon: Icons.person_outline_rounded,
                    text: exam.teacher,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool highlight;

  const _MetaChip({
    required this.icon,
    required this.text,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14.5, color: scheme.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              color: highlight ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
