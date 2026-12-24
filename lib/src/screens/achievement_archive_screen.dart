import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../utils/docx_export_helper.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';

/// 证书与荣誉档案库（本地持久化存储，支持按学年筛选并一键导出标准 Word .docx 文档）
class AchievementArchiveScreen extends StatefulWidget {
  final AppController controller;

  const AchievementArchiveScreen({super.key, required this.controller});

  @override
  State<AchievementArchiveScreen> createState() =>
      _AchievementArchiveScreenState();
}

class _AchievementArchiveScreenState extends State<AchievementArchiveScreen> {
  String _selectedYear = 'ALL';
  bool _exporting = false;

  Future<void> _openEditorSheet({AchievementItem? editing}) async {
    final titleCtrl = TextEditingController(text: editing?.title ?? '');
    final noteCtrl = TextEditingController(text: editing?.note ?? '');
    String category = editing?.category ?? AchievementItem.categories.first;
    String level = editing?.level ?? '校级';
    DateTime pickedDate = editing?.date ?? DateTime.now();
    String academicYear =
        editing?.academicYear ?? AchievementItem.inferAcademicYear(pickedDate);
    final List<String> imagePaths = List<String>.from(
      editing?.imagePaths ?? const [],
    );

    final picker = ImagePicker();

    await showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final scheme = Theme.of(ctx).colorScheme;

            Future<void> addImage(ImageSource source) async {
              try {
                if (source == ImageSource.gallery) {
                  final list = await picker.pickMultiImage(imageQuality: 92);
                  if (list.isEmpty) return;
                  for (final x in list) {
                    final saved = await widget.controller
                        .copyAchievementImageToSandbox(x.path);
                    setModalState(() => imagePaths.add(saved));
                  }
                } else {
                  final x = await picker.pickImage(
                    source: ImageSource.camera,
                    imageQuality: 92,
                  );
                  if (x == null) return;
                  final saved = await widget.controller
                      .copyAchievementImageToSandbox(x.path);
                  setModalState(() => imagePaths.add(saved));
                }
              } catch (e) {
                if (ctx.mounted) {
                  showGlassToast(
                    ctx,
                    '选取证明照片失败：$e',
                    icon: Icons.error_outline_rounded,
                  );
                }
              }
            }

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
                        Text(
                          editing == null ? '记录新荣誉 / 证书' : '编辑荣誉 / 证书',
                          style: const TextStyle(
                            fontSize: 17,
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
                    const SizedBox(height: 8),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: '荣誉或证书名称 *',
                        hintText: '例如：蓝桥杯省级二等奖 / 大学英语六级证书',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: AchievementItem.categories
                                    .contains(category)
                                ? category
                                : AchievementItem.categories.first,
                            decoration: const InputDecoration(labelText: '类别'),
                            items: AchievementItem.categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => category = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: AchievementItem.levels.contains(level)
                                ? level
                                : '校级',
                            decoration: const InputDecoration(labelText: '级别'),
                            items: AchievementItem.levels
                                .map(
                                  (l) => DropdownMenuItem(
                                    value: l,
                                    child: Text(l),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => level = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final chosen = await showDatePicker(
                          context: ctx,
                          initialDate: pickedDate,
                          firstDate: DateTime(2020, 1, 1),
                          lastDate: DateTime(2035, 12, 31),
                          helpText: '选择获得日期（自动归类至对应学年）',
                        );
                        if (chosen != null) {
                          setModalState(() {
                            pickedDate = chosen;
                            academicYear =
                                AchievementItem.inferAcademicYear(chosen);
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.36,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}  ·  自动归属：$academicYear',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.edit_calendar_rounded,
                              size: 16,
                              color: scheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: '证书编号 / 备注说明（选填）',
                        hintText: '可填主办单位、证书编号、综评对应加分项等',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '证明材料照片（已选 ${imagePaths.length} 张 · 原图本地保存）',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => addImage(ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: const Text('相册选图'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => addImage(ImageSource.camera),
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                            ),
                            label: const Text('拍照上传'),
                          ),
                        ),
                      ],
                    ),
                    if (imagePaths.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: imagePaths.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final p = imagePaths[idx];
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: File(p).existsSync()
                                      ? Image.file(
                                          File(p),
                                          width: 82,
                                          height: 82,
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          width: 82,
                                          height: 82,
                                          color: scheme.surfaceContainerHighest,
                                          child: const Icon(
                                            Icons.broken_image_outlined,
                                          ),
                                        ),
                                ),
                                Positioned(
                                  right: 2,
                                  top: 2,
                                  child: GestureDetector(
                                    onTap: () => setModalState(
                                      () => imagePaths.removeAt(idx),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(2.5),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () async {
                        final t = titleCtrl.text.trim();
                        if (t.isEmpty) {
                          showGlassToast(
                            ctx,
                            '请先填写荣誉或证书名称',
                            icon: Icons.warning_amber_rounded,
                          );
                          return;
                        }
                        final item = AchievementItem(
                          id: editing?.id ??
                              'ach_${DateTime.now().microsecondsSinceEpoch}',
                          title: t,
                          category: category,
                          level: level,
                          date: pickedDate,
                          academicYear: academicYear,
                          note: noteCtrl.text.trim(),
                          imagePaths: imagePaths,
                          createdAtMs: editing?.createdAtMs ??
                              DateTime.now().millisecondsSinceEpoch,
                        );
                        await widget.controller.upsertAchievement(item);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          showGlassToast(
                            context,
                            editing == null
                                ? '已保存至「$academicYear」荣誉库'
                                : '荣誉档案已更新',
                            icon: Icons.check_circle_outline_rounded,
                          );
                        }
                      },
                      child: Text(
                        editing == null ? '保存到档案库' : '保存修改',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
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

  Future<void> _exportWord(List<AchievementItem> targetItems) async {
    if (targetItems.isEmpty) {
      showGlassToast(
        context,
        '当前筛选下暂无可导出的荣誉记录',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    setState(() => _exporting = true);
    try {
      final scopeTitle = _selectedYear == 'ALL' ? '全部学年' : _selectedYear;
      await DocxExportHelper.exportAndShareDocx(
        profile: widget.controller.profile,
        scopeTitle: scopeTitle,
        items: targetItems,
      );
      if (mounted) {
        showGlassToast(
          context,
          'Word (.docx) 证明材料已生成，可直接发送或保存',
          icon: Icons.description_rounded,
        );
      }
    } catch (e) {
      if (mounted) {
        showGlassToast(
          context,
          '生成 Word 文档失败：$e',
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _previewPhoto(String path) {
    if (!File(path).existsSync()) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            title: const Text('证明材料原图', style: TextStyle(fontSize: 16)),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Image.file(File(path), fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(AchievementItem item) async {
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (ctx) => GlassModalCard(
        icon: Icons.delete_outline_rounded,
        title: '删除该荣誉记录？',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
        child: Text(
          '确定删除「${item.title}」及其关联的本地证明照片吗？',
          style: const TextStyle(fontSize: 13.2, height: 1.45),
        ),
      ),
    );
    if (ok == true) {
      await widget.controller.deleteAchievement(item.id);
      if (mounted) {
        showGlassToast(context, '已删除「${item.title}」');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final settings = widget.controller.themeSettings;
        final cardAlpha = settings.cardOpacity;
        final allItems = [...widget.controller.achievements]
          ..sort((a, b) => b.date.compareTo(a.date));

        final years = allItems.map((e) => e.academicYear).toSet().toList()
          ..sort((a, b) => b.compareTo(a));
        if (_selectedYear != 'ALL' && !years.contains(_selectedYear)) {
          _selectedYear = 'ALL';
        }

        final visibleItems = _selectedYear == 'ALL'
            ? allItems
            : allItems.where((e) => e.academicYear == _selectedYear).toList();

        return DynamicBackgroundScaffold(
          settings: settings,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: const Text('证书与荣誉档案'),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton.tonalIcon(
                    onPressed:
                        _exporting ? null : () => _exportWord(visibleItems),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    icon: _exporting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.description_outlined, size: 17),
                    label: Text(
                      _exporting ? '生成中...' : '导出 Word',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _openEditorSheet(),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                '记录荣誉',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
              children: [
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          color: scheme.primary,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '平时随手存，年底一键导出 Word 交综评',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '纯本地离线保存 · 已归档 ${allItems.length} 项荣誉证书',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (years.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: _selectedYear == 'ALL',
                            showCheckmark: false,
                            label: Text('全部学年 (${allItems.length})'),
                            onSelected: (_) =>
                                setState(() => _selectedYear = 'ALL'),
                          ),
                        ),
                        ...years.map((yr) {
                          final cnt = allItems
                              .where((e) => e.academicYear == yr)
                              .length;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: _selectedYear == yr,
                              showCheckmark: false,
                              label: Text('$yr ($cnt)'),
                              onSelected: (_) =>
                                  setState(() => _selectedYear = yr),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (visibleItems.isEmpty)
                  GlassCard(
                    opacityOverride: cardAlpha,
                    padding: const EdgeInsets.symmetric(
                      vertical: 38,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.folder_special_outlined,
                          size: 46,
                          color: scheme.primary.withValues(alpha: 0.72),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '还没有录入荣誉或证书',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '点击右下角「记录荣誉」，随时拍下奖状与证明材料',
                          style: TextStyle(
                            fontSize: 12.2,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...visibleItems.map((item) {
                    return GlassCard(
                      opacityOverride: cardAlpha,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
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
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 15.2,
                                        fontWeight: FontWeight.w800,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        _BadgeTag(
                                          text: item.level,
                                          color: scheme.primary,
                                        ),
                                        _BadgeTag(
                                          text: item.category,
                                          color: scheme.secondary,
                                        ),
                                        _BadgeTag(
                                          text: item.academicYear,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                        _BadgeTag(
                                          text: item.formattedDate,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                iconSize: 20,
                                onSelected: (v) {
                                  if (v == 'edit') {
                                    _openEditorSheet(editing: item);
                                  } else if (v == 'del') {
                                    _confirmDelete(item);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('编辑记录'),
                                  ),
                                  PopupMenuItem(
                                    value: 'del',
                                    child: Text('删除记录'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (item.note.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.note.trim(),
                              style: TextStyle(
                                fontSize: 12.2,
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (item.imagePaths.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 76,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: item.imagePaths.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, idx) {
                                  final p = item.imagePaths[idx];
                                  return GestureDetector(
                                    onTap: () => _previewPhoto(p),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(11),
                                      child: File(p).existsSync()
                                          ? Image.file(
                                              File(p),
                                              width: 96,
                                              height: 76,
                                              fit: BoxFit.cover,
                                            )
                                          : Container(
                                              width: 96,
                                              height: 76,
                                              color:
                                                  scheme.surfaceContainerHighest,
                                              child: const Icon(
                                                Icons.broken_image_outlined,
                                              ),
                                            ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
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

class _BadgeTag extends StatelessWidget {
  final String text;
  final Color color;

  const _BadgeTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
