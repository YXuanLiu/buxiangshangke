import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';
import 'course_selection_screen.dart';

enum GradeCalcMode {
  all('全部课程'),
  requiredOnly('必修课程');

  final String label;
  const GradeCalcMode(this.label);
}

class GradesScreen extends StatefulWidget {
  final AppController controller;

  const GradesScreen({super.key, required this.controller});

  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  /// 取值：'ALL'、'YEAR:学年' 或 'SEM:学年_学期'
  String _selectedScopeKey = 'ALL';
  GradeCalcMode _calcMode = GradeCalcMode.all;

  static bool _isPublicElective(GradeItem g) {
    final cat = g.category.trim();
    if (cat.isEmpty) return false;
    // 明确保留专业选修/限选，仅排除公选与通识选修/任选课
    if (cat.contains('专业选修') || cat.contains('专业限选') || cat.contains('专选')) {
      return false;
    }
    return cat.contains('公选') ||
        cat.contains('公共选修') ||
        cat.contains('通识选修') ||
        cat.contains('通识教育选修') ||
        cat.contains('公共任选') ||
        cat.contains('全校任选') ||
        cat.contains('任意选修') ||
        cat.contains('校选');
  }

  static bool _isRetake(GradeItem g) {
    return g.examNature.contains('重修');
  }

  /// 在「必修课程」计算方式下返回排除原因（null 表示计入）
  static String? _excludedReason(GradeItem g, GradeCalcMode mode) {
    if (mode == GradeCalcMode.all) return null;
    if (_isRetake(g)) return '重修不计';
    if (_isPublicElective(g)) return '公选不计';
    return null;
  }

  static String _academicYearLabel(GradeItem g) {
    if (g.xnmmc.trim().isNotEmpty) {
      final t = g.xnmmc.trim();
      return t.endsWith('学年') ? t : '$t 学年';
    }
    final yr = int.tryParse(g.xnm);
    if (yr != null) return '$yr-${yr + 1} 学年';
    return '${g.xnm} 学年';
  }

  Future<void> _editGraduationTarget(BuildContext context) async {
    final current = widget.controller.themeSettings.graduationTargetCredits;
    final ctrl = TextEditingController(text: current.toStringAsFixed(1));
    await showGlassDialog<void>(
      context: context,
      builder: (ctx) => GlassModalCard(
        icon: Icons.school_rounded,
        title: '设置毕业目标总学分',
        subtitle: '不同专业毕业学分要求略有差异（如 165 ~ 185 学分）',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final parsed = double.tryParse(ctrl.text.trim());
              if (parsed == null || parsed < 30 || parsed > 400) return;
              await widget.controller.updateThemeSettings(
                widget.controller.themeSettings.copyWith(
                  graduationTargetCredits: parsed,
                ),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('保存'),
          ),
        ],
        child: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: '目标毕业学分',
            hintText: '例如：183.0',
            suffixText: '学分',
          ),
        ),
      ),
    );
  }

  Widget _buildGraduationProgressCard(
    BuildContext context, {
    required List<GradeItem> allGrades,
    required double totalEarnedCredits,
    required double cardAlpha,
    required ColorScheme scheme,
  }) {
    final target = widget.controller.themeSettings.graduationTargetCredits;
    final ratio = (totalEarnedCredits / target).clamp(0.0, 1.0);
    final remaining = (target - totalEarnedCredits).clamp(0.0, target);

    final Map<String, double> byCategory = {};
    for (final g in allGrades) {
      if (g.credit <= 0) continue;
      final passed = (g.gpa ?? 0) > 0 || (g.numericScore ?? 0) >= 60;
      if (!passed) continue;
      final cat = g.category.trim().isNotEmpty ? g.category.trim() : '其他课程';
      byCategory[cat] = (byCategory[cat] ?? 0) + g.credit;
    }
    final sortedCats = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return GlassCard(
      opacityOverride: cardAlpha,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_outlined, size: 17, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                '毕业学分进度',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _editGraduationTarget(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    '目标 ${target.toStringAsFixed(1)} · 修改',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '已修 ${totalEarnedCredits.toStringAsFixed(1)} / ${target.toStringAsFixed(1)} 学分',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              Text(
                remaining <= 0
                    ? '已达毕业学分目标！'
                    : '${(ratio * 100).toStringAsFixed(1)}% · 还差 ${remaining.toStringAsFixed(1)} 分',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: scheme.primary.withValues(alpha: 0.14),
            ),
          ),
          if (sortedCats.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: sortedCats.map((e) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${e.key} ${e.value.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardAlpha = widget.controller.themeSettings.cardOpacity;
    final allGrades = widget.controller.grades
        .where((g) => !g.isInvalid)
        .toList();

    // 提取所有出现过的学年与学期标签，并按时间倒序排列
    final Map<String, String> yearMap = {};
    final Map<String, String> semMap = {};
    for (final g in allGrades) {
      if (g.xnm.isNotEmpty) {
        yearMap['YEAR:${g.xnm}'] = _academicYearLabel(g);
      }
      semMap['SEM:${g.semesterKey}'] = g.semesterLabel;
    }
    final yearKeys = yearMap.keys.toList()..sort((a, b) => b.compareTo(a));
    final semKeys = semMap.keys.toList()..sort((a, b) => b.compareTo(a));

    final List<GradeItem> scopedGrades;
    if (_selectedScopeKey == 'ALL') {
      scopedGrades = allGrades;
    } else if (_selectedScopeKey.startsWith('YEAR:')) {
      final targetXnm = _selectedScopeKey.substring(5);
      scopedGrades = allGrades.where((g) => g.xnm == targetXnm).toList();
    } else if (_selectedScopeKey.startsWith('SEM:')) {
      final targetSem = _selectedScopeKey.substring(4);
      scopedGrades =
          allGrades.where((g) => g.semesterKey == targetSem).toList();
    } else {
      scopedGrades = allGrades;
    }

    // 毕业总学分始终按全部有效通过课程计算（不受当前口径切换影响）
    double allEarnedCreditsForGrad = 0;
    for (final g in allGrades) {
      if (g.credit > 0 && ((g.gpa ?? 0) > 0 || (g.numericScore ?? 0) >= 60)) {
        allEarnedCreditsForGrad += g.credit;
      }
    }

    // 按所选计算方式（全部课程 / 必修课程）计算加权 GPA、加权均分与已获学分
    final countedGrades = scopedGrades
        .where((g) => _excludedReason(g, _calcMode) == null)
        .toList();

    double gpaWeightedSum = 0;
    double gpaCredits = 0;
    double scoreWeightedSum = 0;
    double scoreCredits = 0;
    double totalEarnedCredits = 0;

    for (final g in countedGrades) {
      if (g.credit > 0) {
        if (g.gpa != null) {
          gpaWeightedSum += g.gpa! * g.credit;
          gpaCredits += g.credit;
        }
        if (g.numericScore != null) {
          scoreWeightedSum += g.numericScore! * g.credit;
          scoreCredits += g.credit;
        }
        if ((g.gpa ?? 0) > 0 || (g.numericScore ?? 0) >= 60) {
          totalEarnedCredits += g.credit;
        }
      }
    }

    final avgGpa = gpaCredits > 0 ? (gpaWeightedSum / gpaCredits) : 0.0;
    final avgScore = scoreCredits > 0 ? (scoreWeightedSum / scoreCredits) : 0.0;
    final scopeBadgeLabel = _selectedScopeKey == 'ALL'
        ? '全部学期'
        : (yearMap[_selectedScopeKey] ?? semMap[_selectedScopeKey] ?? '');

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await widget.controller.refreshData();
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
          // 标题栏 + 学校选课快捷入口
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '学业成绩',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (widget.controller.profile.major.isNotEmpty)
                    Text(
                      widget.controller.profile.major,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              GlassCard(
                opacityOverride: cardAlpha,
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CourseSelectionScreen(
                        controller: widget.controller,
                      ),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.touch_app_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '学校选课 ›',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // GPA 与加权分主卡片
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primary,
                  HSLColor.fromColor(scheme.primary)
                      .withHue((HSLColor.fromColor(scheme.primary).hue + 18) % 360)
                      .withLightness(0.38)
                      .toColor(),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '平均学分绩点 (GPA)',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        scopeBadgeLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      avgGpa.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const Spacer(),
                    // 全部课程 / 必修课程 两档切换胶囊
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: GradeCalcMode.values.map((mode) {
                          final active = _calcMode == mode;
                          return GestureDetector(
                            onTap: () => setState(() => _calcMode = mode),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Text(
                                mode.label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? scheme.primary
                                      : Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
                if (_calcMode == GradeCalcMode.requiredOnly) ...[
                  const SizedBox(height: 4),
                  Text(
                    '含必修与专业选修，自动排除公选课与重修记录',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatColumn(
                        value: avgScore.toStringAsFixed(1),
                        label: '加权平均分',
                      ),
                      _StatColumn(
                        value: totalEarnedCredits.toStringAsFixed(1),
                        label: '计入学分',
                      ),
                      _StatColumn(
                        value: '${countedGrades.length} 门',
                        label: '统计课程',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (_selectedScopeKey == 'ALL' && allGrades.isNotEmpty) ...[
            _buildGraduationProgressCard(
              context,
              allGrades: allGrades,
              totalEarnedCredits: allEarnedCreditsForGrad,
              cardAlpha: cardAlpha,
              scheme: scheme,
            ),
            const SizedBox(height: 12),
          ],

          // 全部 / 按学年 / 单学期 筛选胶囊条
          if (yearKeys.isNotEmpty || semKeys.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: _selectedScopeKey == 'ALL',
                      showCheckmark: false,
                      label: const Text('全部'),
                      onSelected: (_) =>
                          setState(() => _selectedScopeKey = 'ALL'),
                    ),
                  ),
                  ...yearKeys.map((k) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _selectedScopeKey == k,
                        showCheckmark: false,
                        avatar: Icon(
                          Icons.calendar_today_rounded,
                          size: 13.5,
                          color: _selectedScopeKey == k
                              ? scheme.onSecondaryContainer
                              : scheme.primary,
                        ),
                        label: Text(yearMap[k] ?? k),
                        onSelected: (_) =>
                            setState(() => _selectedScopeKey = k),
                      ),
                    );
                  }),
                  ...semKeys.map((k) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _selectedScopeKey == k,
                        showCheckmark: false,
                        label: Text(semMap[k] ?? k),
                        onSelected: (_) =>
                            setState(() => _selectedScopeKey = k),
                      ),
                    );
                  }),
                ],
              ),
            ),

          const SizedBox(height: 12),

          if (scopedGrades.isEmpty)
            GlassCard(
              opacityOverride: cardAlpha,
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.workspace_premium_outlined,
                    size: 44,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '暂无成绩数据，下拉页面即可从教务同步',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            ...scopedGrades.map(
              (g) => _GradeRowCard(
                grade: g,
                cardOpacity: cardAlpha,
                excludedReason: _excludedReason(g, _calcMode),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;

  const _StatColumn({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }
}

class _GradeRowCard extends StatelessWidget {
  final GradeItem grade;
  final double cardOpacity;
  final String? excludedReason;

  const _GradeRowCard({
    required this.grade,
    required this.cardOpacity,
    this.excludedReason,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool failed =
        (grade.numericScore != null && grade.numericScore! < 60) ||
        grade.score == '不及格';
    final bool excluded = excludedReason != null;

    return Opacity(
      opacity: excluded ? 0.54 : 1.0,
      child: GlassCard(
        opacityOverride: cardOpacity,
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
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
                          grade.courseName,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (excluded) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.75,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            excludedReason!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (grade.category.isNotEmpty) grade.category,
                      '${grade.credit} 学分',
                      if (grade.gpa != null)
                        '绩点 ${grade.gpa!.toStringAsFixed(2)}',
                      if (grade.teacher.isNotEmpty) grade.teacher,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  grade.score,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: failed ? scheme.error : scheme.primary,
                  ),
                ),
                Text(
                  grade.examNature,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: grade.examNature == '正常考试'
                        ? scheme.onSurfaceVariant
                        : scheme.tertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
