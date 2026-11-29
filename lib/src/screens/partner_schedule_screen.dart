import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_controller.dart';
import '../utils/export_share_helper.dart';
import '../widgets/dynamic_background.dart';

/// 好友 / 室友课表口令互传与空闲时间段对比页（约饭 / 约自习 / 蹭课神器）
class PartnerScheduleScreen extends StatefulWidget {
  final AppController controller;

  const PartnerScheduleScreen({super.key, required this.controller});

  @override
  State<PartnerScheduleScreen> createState() => _PartnerScheduleScreenState();
}

class _PartnerScheduleScreenState extends State<PartnerScheduleScreen> {
  final TextEditingController _pasteCtrl = TextEditingController();
  late int _compareWeekday;

  @override
  void initState() {
    super.initState();
    _compareWeekday = DateTime.now().weekday;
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
      const SnackBar(content: Text('已复制您的课表口令！直接粘贴发给同学即可')),
    );
  }

  Future<void> _importToken() async {
    final text = _pasteCtrl.text.trim();
    if (text.isEmpty) return;
    try {
      final bundle = ExportAndShareHelper.decodePartnerToken(text);
      await widget.controller.savePartnerSchedule(bundle);
      _pasteCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '成功导入「${bundle.nickname}」的课表（共 ${bundle.courses.length} 条记录）！',
            ),
          ),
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
        final partner = widget.controller.partnerBundle;
        final curWeek = widget.controller.currentWeek;

        return DynamicBackgroundScaffold(
          settings: widget.controller.themeSettings,
          child: Scaffold(
            appBar: AppBar(title: const Text('双人课表与共同空闲')),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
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
                            Icons.qr_code_2_rounded,
                            color: scheme.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              '免服务器 · 口令互传课表',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _copyMyToken,
                            icon: const Icon(Icons.copy_rounded, size: 16),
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
                          hintText: '在此粘贴同学发来的【不想上课课表口令】',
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
                        child: const Text('导入好友 / 室友课表'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                if (partner == null)
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 42,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '导入同学的课表口令后，这里会自动对比两人本周哪几节课同时没课，约饭约自习一目了然~',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  )
                else ...[
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(15),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          child: Text(
                            partner.nickname.characters.first,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '已绑定好友：${partner.nickname}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '可在“周课表”右上角菜单随时切换查看对方整周课表',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '移除好友课表',
                          onPressed: () =>
                              widget.controller.clearPartnerSchedule(),
                          icon: Icon(
                            Icons.delete_outline,
                            color: scheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '第 $curWeek 周 · 双人空闲与课程对比',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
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
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: List.generate(11, (idx) {
                        final p = idx + 1;
                        final pt = widget.controller.periodOf(p);
                        final myCourse = widget.controller.courses
                            .where(
                              (c) =>
                                  c.isInWeek(curWeek) &&
                                  c.weekday == _compareWeekday &&
                                  p >= c.startPeriod &&
                                  p <= c.endPeriod,
                            )
                            .firstOrNull;
                        final taCourse = partner.courses
                            .where(
                              (c) =>
                                  c.isInWeek(curWeek) &&
                                  c.weekday == _compareWeekday &&
                                  p >= c.startPeriod &&
                                  p <= c.endPeriod,
                            )
                            .firstOrNull;
                        final bothFree = myCourse == null && taCourse == null;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: bothFree
                                ? scheme.primary.withValues(alpha: 0.12)
                                : scheme.surfaceContainerHighest.withValues(
                                    alpha: 0.35,
                                  ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 58,
                                child: Text(
                                  '第$p节\n${pt.start}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: bothFree
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  myCourse != null ? '我：${myCourse.name}' : '我：空闲',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: myCourse == null
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  taCourse != null
                                      ? 'TA：${taCourse.name}'
                                      : 'TA：空闲',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: taCourse == null
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (bothFree)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '同空',
                                    style: TextStyle(
                                      fontSize: 10,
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
