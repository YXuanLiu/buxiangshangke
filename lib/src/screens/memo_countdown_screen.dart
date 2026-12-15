import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';

/// 待办备忘录 & 自定义重要日程倒数日（「距离 XXX 还有多少天」）管理页
/// 同步联动主页简略展示与安卓桌面「不想上课 · 待办与倒数」小组件
class MemoCountdownScreen extends StatefulWidget {
  final AppController controller;
  final int initialTab; // 0 = 待办备忘录, 1 = 重要倒数日

  const MemoCountdownScreen({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  @override
  State<MemoCountdownScreen> createState() => _MemoCountdownScreenState();
}

class _MemoCountdownScreenState extends State<MemoCountdownScreen> {
  late int _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  Future<void> _showAddMemoModal(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final dueCtrl = TextEditingController();
    bool pinned = false;

    await showGlassDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => GlassModalCard(
          icon: Icons.edit_note_rounded,
          title: '新建待办备忘',
          subtitle: '同步显示在主页与桌面备忘小组件',
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                final text = titleCtrl.text.trim();
                if (text.isEmpty) return;
                await widget.controller.addMemo(
                  title: text,
                  dueLabel: dueCtrl.text.trim(),
                  isPinned: pinned,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('添加'),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: '待办内容',
                  hintText: '如：交工程测量实习记录表 / 带计算器',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dueCtrl,
                maxLength: 24,
                decoration: const InputDecoration(
                  labelText: '时间或备注标签（选填）',
                  hintText: '如：今天 17:00 / 周三早八',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '优先置顶显示',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                value: pinned,
                onChanged: (v) => setModalState(() => pinned = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddCountdownModal(BuildContext context) async {
    final titleCtrl = TextEditingController();
    DateTime pickedDate = DateTime.now().add(const Duration(days: 14));
    bool pinned = widget.controller.countdowns.isEmpty;

    await showGlassDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final days = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
          ).difference(
            DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
            ),
          ).inDays;

          return GlassModalCard(
            icon: Icons.hourglass_top_rounded,
            title: '新增重要日程倒数',
            subtitle: '格式：距离 XXX 还有多少天',
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  final text = titleCtrl.text.trim();
                  if (text.isEmpty) return;
                  await widget.controller.addCountdown(
                    title: text,
                    targetDate: pickedDate,
                    isPinned: pinned,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('保存日程'),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: '日程名称（XXX）',
                    hintText: '如：英语六级笔试 / 高数期末考 / 回家',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final res = await showDatePicker(
                      context: ctx,
                      initialDate: pickedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2035, 12, 31),
                    );
                    if (res != null) {
                      setModalState(() => pickedDate = res);
                    }
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(
                    '目标日期：${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}（还有 $days 天）',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '置顶在主页与小组件优先展示',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: pinned,
                  onChanged: (v) => setModalState(() => pinned = v),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final cardAlpha = widget.controller.themeSettings.cardOpacity;

        return DynamicBackgroundScaffold(
          settings: widget.controller.themeSettings,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('待办备忘 & 重要日程'),
              actions: [
                if (_tab == 0 &&
                    widget.controller.memos.any((m) => m.isDone))
                  TextButton(
                    onPressed: widget.controller.clearCompletedMemos,
                    child: const Text('清理已完成'),
                  ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _tab == 0
                  ? _showAddMemoModal(context)
                  : _showAddCountdownModal(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab == 0 ? '新建待办' : '新增倒数日'),
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 0,
                        icon: const Icon(Icons.checklist_rounded, size: 18),
                        label: Text(
                          '待办备忘 (${widget.controller.sortedPendingMemos.length})',
                        ),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: const Icon(Icons.hourglass_bottom_rounded, size: 18),
                        label: Text(
                          '重要倒数日 (${widget.controller.mergedActiveCountdowns.length})',
                        ),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.widgets_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '小提示：在手机桌面双指捏合添加「不想上课 · 待办与倒数」小组件，可在桌面直接看倒数日并勾选完成待办~',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _tab == 0
                      ? _buildMemoList(context, cardAlpha, scheme)
                      : _buildCountdownList(context, cardAlpha, scheme),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMemoList(
    BuildContext context,
    double cardAlpha,
    ColorScheme scheme,
  ) {
    final all = [...widget.controller.memos]..sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAtMs.compareTo(a.createdAtMs);
    });

    if (all.isEmpty) {
      return Center(
        child: Text(
          '还没有待办事项，点击右下角随手记一条吧~',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: all.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final item = all[i];
        return GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Checkbox(
                value: item.isDone,
                onChanged: (_) => widget.controller.toggleMemoDone(item.id),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: item.isDone
                            ? TextDecoration.lineThrough
                            : null,
                        color: item.isDone
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                    if (item.dueLabel.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.dueLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: item.isDone
                              ? scheme.outline
                              : scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: item.isPinned ? '取消置顶' : '置顶',
                onPressed: () => widget.controller.toggleMemoPin(item.id),
                icon: Icon(
                  item.isPinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  size: 18,
                  color: item.isPinned ? scheme.primary : scheme.outline,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '删除',
                onPressed: () => widget.controller.deleteMemo(item.id),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: scheme.error.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCountdownList(
    BuildContext context,
    double cardAlpha,
    ColorScheme scheme,
  ) {
    final now = DateTime.now();
    final settings = widget.controller.themeSettings;
    final activeMerged = widget.controller.mergedActiveCountdowns;
    final pastCustom = widget.controller.countdowns
        .where((c) => c.daysRemaining(now) < 0)
        .toList()
      ..sort((a, b) => b.daysRemaining(now).compareTo(a.daysRemaining(now)));
    final list = [...activeMerged, ...pastCustom];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              '自动同步教务考试到倒数日',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '开启后未结束的考试将自动合并显示在主页与倒数日列表',
              style: TextStyle(fontSize: 11.2, color: scheme.onSurfaceVariant),
            ),
            value: settings.autoExamCountdown,
            onChanged: (v) {
              widget.controller.updateThemeSettings(
                settings.copyWith(autoExamCountdown: v),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                '暂无重要日程，点击右下角添加「距离 XXX 还有多少天」~',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
              ),
            ),
          )
        else
          ...list.map((item) {
            final days = item.daysRemaining(now);
            final isPast = days < 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                opacityOverride: cardAlpha,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (item.isAutoExam) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color:
                                        scheme.tertiary.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '教务考试',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.tertiary,
                                    ),
                                  ),
                                ),
                              ] else if (item.isPinned) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color:
                                        scheme.primary.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '主页置顶',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                              Flexible(
                                child: Text(
                                  '距离 ${item.title}',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.subtitle.isNotEmpty
                                ? item.subtitle
                                : '目标日期：${item.formattedDate}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          isPast
                              ? '已过 ${-days} 天'
                              : (days == 0 ? '就在今天！' : '还有 $days 天'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: isPast
                                ? scheme.outline
                                : (item.isAutoExam
                                    ? scheme.tertiary
                                    : scheme.primary),
                          ),
                        ),
                        if (!item.isAutoExam)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: '设为主页置顶',
                                onPressed: () => widget.controller
                                    .toggleCountdownPin(item.id),
                                icon: Icon(
                                  item.isPinned
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 19,
                                  color: item.isPinned
                                      ? Colors.amber
                                      : scheme.outline,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    widget.controller.deleteCountdown(item.id),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: scheme.error.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              item.formattedDate,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
