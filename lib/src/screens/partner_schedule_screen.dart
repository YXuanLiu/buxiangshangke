import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_controller.dart';
import '../utils/export_share_helper.dart';
import '../widgets/dynamic_background.dart';

/// 多人课表导入与小组共同空闲节次对比页（支持最多保存 8 位同学课表，自由勾选参与对比成员，小组开会/约自习神器）
class PartnerScheduleScreen extends StatefulWidget {
  final AppController controller;

  const PartnerScheduleScreen({super.key, required this.controller});

  @override
  State<PartnerScheduleScreen> createState() => _PartnerScheduleScreenState();
}

class _PartnerScheduleScreenState extends State<PartnerScheduleScreen> {
  final TextEditingController _pasteCtrl = TextEditingController();
  final Set<int> _selectedIndices = {0, 1}; // -1 代表不包含自己；下面用 bool _includeSelf
  bool _includeSelf = true;
  late int _compareWeek;
  late int _compareWeekday;

  @override
  void initState() {
    super.initState();
    _compareWeek = widget.controller.currentWeek;
    _compareWeekday = DateTime.now().weekday;
    _selectedIndices
      ..clear()
      ..addAll(List.generate(widget.controller.partnerList.length, (i) => i));
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  void _copyMyToken() {
    if (widget.controller.courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('您还没有导入自己的课表哦')),
      );
      return;
    }
    final token = ExportAndShareHelper.encodePartnerToken(
      nickname: widget.controller.profile.name,
      semesterStartMonday: widget.controller.profile.semesterStartMonday,
      courses: widget.controller.courses,
    );
    Clipboard.setData(ClipboardData(text: token));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制您的课表口令！发给组员即可导入')),
    );
  }

  Future<void> _importToken() async {
    final text = _pasteCtrl.text.trim();
    if (text.isEmpty) return;
    if (widget.controller.partnerList.length >= 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多同时保存 8 位组员课表，请先移除不常用的成员')),
      );
      return;
    }
    try {
      final bundle = ExportAndShareHelper.decodePartnerToken(text);
      await widget.controller.addPartnerSchedule(bundle);
      setState(() {
        _selectedIndices.add(widget.controller.partnerList.length - 1);
      });
      _pasteCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已加入「${bundle.nickname}」的课表！')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('口令格式无法识别，请确认完整复制了【不想上课课表口令】')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardAlpha = widget.controller.themeSettings.cardOpacity;
    const weekDays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final partners = widget.controller.partnerList;

        return DynamicBackgroundScaffold(
          settings: widget.controller.themeSettings,
          child: Scaffold(
            appBar: AppBar(title: const Text('多人课表与小组约会议')),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 44),
              children: [
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.groups_2_rounded,
                            color: scheme.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '支持最多 8 位组员对比（已加 ${partners.length}/8）',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _copyMyToken,
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text(
                              '复制我的口令',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pasteCtrl,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: '粘贴组员/室友发来的【不想上课课表口令】',
                          suffixIcon: IconButton(
                            tooltip: '从剪贴板粘贴',
                            onPressed: () async {
                              final data = await Clipboard.getData('text/plain');
                              if (data?.text != null) {
                                _pasteCtrl.text = data!.text!;
                              }
                            },
                            icon: const Icon(Icons.content_paste_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _importToken,
                        child: const Text('添加该成员课表'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                if (partners.isEmpty)
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.diversity_3_rounded,
                          size: 42,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '把小组讨论或社团成员的课表口令依次粘贴添加进来，勾选参与人员即可秒查“全员没课”的共同空闲时间段~',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // 参与对比成员勾选区
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '勾选本次需要一起开会/约空课的成员：',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              selected: _includeSelf,
                              label: Text(
                                widget.controller.profile.name.isNotEmpty
                                    ? '我 (${widget.controller.profile.name})'
                                    : '我自己',
                              ),
                              onSelected: (v) =>
                                  setState(() => _includeSelf = v),
                            ),
                            ...List.generate(partners.length, (i) {
                              final p = partners[i];
                              final sel = _selectedIndices.contains(i);
                              return InputChip(
                                selected: sel,
                                label: Text(p.nickname),
                                onSelected: (v) {
                                  setState(() {
                                    if (v) {
                                      _selectedIndices.add(i);
                                    } else {
                                      _selectedIndices.remove(i);
                                    }
                                  });
                                },
                                onDeleted: () async {
                                  await widget.controller
                                      .removePartnerScheduleAt(i);
                                  setState(() {
                                    _selectedIndices.remove(i);
                                  });
                                },
                              );
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 选择对比周次与星期
                  Row(
                    children: [
                      Text(
                        '共同空闲扫描',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const Spacer(),
                      DropdownButton<int>(
                        value: _compareWeek,
                        underline: const SizedBox.shrink(),
                        items: List.generate(
                          widget.controller.profile.totalWeeks,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(
                              '第 ${i + 1} 周',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setState(() => _compareWeek = v);
                        },
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 7,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (ctx, i) {
                        final wd = i + 1;
                        return ChoiceChip(
                          selected: _compareWeekday == wd,
                          showCheckmark: false,
                          label: Text(weekDays[i]),
                          onSelected: (_) =>
                              setState(() => _compareWeekday = wd),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 11 节课全员空闲矩阵
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: List.generate(11, (idx) {
                        final period = idx + 1;
                        final pt = widget.controller.periodOf(period);
                        final List<String> busyPeople = [];

                        if (_includeSelf) {
                          final myC = widget.controller.courses
                              .where(
                                (c) =>
                                    c.isInWeek(_compareWeek) &&
                                    c.weekday == _compareWeekday &&
                                    period >= c.startPeriod &&
                                    period <= c.endPeriod,
                              )
                              .firstOrNull;
                          if (myC != null) {
                            busyPeople.add('我(${myC.name})');
                          }
                        }

                        for (final idxMember in _selectedIndices) {
                          if (idxMember < 0 || idxMember >= partners.length) {
                            continue;
                          }
                          final member = partners[idxMember];
                          final mc = member.courses
                              .where(
                                (c) =>
                                    c.isInWeek(_compareWeek) &&
                                    c.weekday == _compareWeekday &&
                                    period >= c.startPeriod &&
                                    period <= c.endPeriod,
                              )
                              .firstOrNull;
                          if (mc != null) {
                            busyPeople.add('${member.nickname}(${mc.name})');
                          }
                        }

                        final int totalChecked =
                            (_includeSelf ? 1 : 0) +
                            _selectedIndices
                                .where((x) => x >= 0 && x < partners.length)
                                .length;
                        final bool allFree =
                            totalChecked > 0 && busyPeople.isEmpty;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8.5,
                          ),
                          decoration: BoxDecoration(
                            color: allFree
                                ? scheme.primary.withValues(alpha: 0.13)
                                : scheme.surfaceContainerHighest.withValues(
                                    alpha: 0.34,
                                  ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 64,
                                child: Text(
                                  '第$period节\n${pt.start}-${pt.end}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: allFree
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  totalChecked == 0
                                      ? '请先勾选参与对比的成员'
                                      : (allFree
                                            ? '全员空闲（共 $totalChecked 人均无课）'
                                            : '有课：${busyPeople.join('、')}'),
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: allFree
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: allFree
                                        ? scheme.primary
                                        : scheme.onSurface,
                                  ),
                                ),
                              ),
                              if (allFree)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '可约',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
