import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/vocab_data.dart';
import '../services/update_changelog_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/app_guide_and_share_sheet.dart';
import '../widgets/course_reschedule_sheets.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/feedback_dialog.dart';
import '../widgets/glass_modal.dart';
import '../widgets/image_crop_page.dart';
import '../widgets/splash_overlay.dart';
import 'academic_plan_screen.dart';
import 'achievement_archive_screen.dart';
import 'class_reminder_screen.dart';
import 'course_selection_screen.dart';
import 'empty_classroom_screen.dart';
import 'evaluation_helper_screen.dart';
import 'lockscreen_card_screen.dart';
import 'login_screen.dart';
import 'memo_countdown_screen.dart';
import 'partner_schedule_screen.dart';
import 'school_calendar_screen.dart';

/// 清爽模块化去臃肿版「我的」页面 (v1.2.0)
/// 采用「一屏紧凑总览 + 毛玻璃二级半屏定制面板」架构，消除所有图标空白与纵向冗余
class SettingsThemeScreen extends StatelessWidget {
  final AppController controller;

  const SettingsThemeScreen({super.key, required this.controller});

  static const List<(String key, String label, String asset)> _launcherIcons = [
    ('icon_default', '福理娘·眨眼', 'assets/images/icons/icon_default.png'),
    ('icon_pout', '福理娘·抱书', 'assets/images/icons/icon_pout.png'),
    ('icon_sleepy', '福理娘·打盹', 'assets/images/icons/icon_sleepy.png'),
    ('icon_tower', '苍霞高塔', 'assets/images/icons/icon_tower.png'),
    ('icon_calendar', '薄荷日历', 'assets/images/icons/icon_calendar.png'),
    ('icon_aurora', '暗夜极光', 'assets/images/icons/icon_aurora.png'),
  ];

  Future<void> _pickMedia(BuildContext context, {required bool isVideo}) async {
    final picker = ImagePicker();
    try {
      if (isVideo) {
        final XFile? picked = await picker.pickVideo(
          source: ImageSource.gallery,
        );
        if (picked == null) return;
        await controller.applyCustomBackgroundFile(picked.path, isVideo: true);
        if (context.mounted) {
          showGlassToast(
            context,
            '已切换为自定义视频动态背景',
            icon: Icons.movie_creation_outlined,
          );
        }
      } else {
        final XFile? picked = await picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 95,
        );
        if (picked == null || !context.mounted) return;
        final mq = MediaQuery.of(context).size;
        final ratio = (mq.width / mq.height).clamp(0.42, 2.2);
        final croppedPath = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => ImageCropPage(
              sourcePath: picked.path,
              aspectRatio: ratio,
              title: '裁切图片壁纸区域',
            ),
          ),
        );
        if (croppedPath == null) return;
        await controller.applyCustomBackgroundFile(croppedPath, isVideo: false);
        if (context.mounted) {
          showGlassToast(
            context,
            '已裁切并应用自定义图片背景',
            icon: Icons.wallpaper_rounded,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showGlassToast(
          context,
          '选取媒体文件失败：$e',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  Future<void> _customizeTopAvatar(BuildContext context) async {
    final choice = await showGlassBottomSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.crop_original_rounded),
              title: const Text(
                '从相册选图并无损裁切头像',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                '完整保留原始长方形照片比例，自由拖动选取区域',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () => Navigator.of(ctx).pop('pick'),
            ),
            if (controller.themeSettings.customAvatarPath != null)
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: const Text('恢复跟随当前应用图标'),
                onTap: () => Navigator.of(ctx).pop('reset'),
              ),
          ],
        ),
      ),
    );

    if (choice == 'reset') {
      await controller.resetCustomAvatar();
      return;
    }
    if (choice == 'pick' && context.mounted) {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (picked == null || !context.mounted) return;
      final cropped = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => ImageCropPage(
            sourcePath: picked.path,
            aspectRatio: 1.0,
            title: '裁切个人头像（原图完整比例）',
          ),
        ),
      );
      if (cropped != null) {
        await controller.applyCustomAvatarFile(cropped);
      }
    }
  }

  /// 去原生化毛玻璃退出二次确认框
  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (ctx) => GlassModalCard(
        icon: Icons.logout_rounded,
        title: '确认退出登录？',
        subtitle: '已缓存的离线课表与成绩仍会安全保留',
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
            child: const Text('确认退出'),
          ),
        ],
        child: const Text(
          '退出后将清除本机加密保存的登录密码与 WebVPN 会话。确定要退出吗？',
          style: TextStyle(fontSize: 13.2, height: 1.48),
        ),
      ),
    );

    if (confirmed == true) {
      await controller.logout(clearCache: false);
      if (context.mounted) {
        showGlassToast(
          context,
          '已安全退出账号，离线课表缓存仍保留',
          icon: Icons.logout_rounded,
        );
      }
    }
  }

  Future<void> _pickSemesterStartMonday(BuildContext context) async {
    final initial = controller.profile.semesterStartMonday;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(2032, 12, 31),
      helpText: '选择本学期第 1 周的日期（自动对齐至周一）',
    );
    if (picked != null) {
      await controller.updateSemesterStartDate(picked);
    }
  }

  /// 二级毛玻璃抽屉 0：主页每日卡片（每日一句 / 每日单词 / 关闭）与词库词数定制
  void _openDailyCardSheet(BuildContext context) {
    showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final scheme = Theme.of(ctx).colorScheme;
          final settings = controller.themeSettings;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '主页每日卡片设置',
                      style: TextStyle(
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
                Text(
                  '自由切换每日一句、每日单词或关闭卡片，并同步联动桌面课表小组件底部栏',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<DailyCardMode>(
                  showSelectedIcon: false,
                  segments: DailyCardMode.values
                      .map(
                        (m) => ButtonSegment(
                          value: m,
                          label: Text(
                            m.label,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  selected: {settings.dailyCardMode},
                  onSelectionChanged: (s) {
                    controller.updateThemeSettings(
                      settings.copyWith(dailyCardMode: s.first),
                    );
                  },
                ),
                if (settings.dailyCardMode == DailyCardMode.word) ...[
                  const SizedBox(height: 16),
                  Text(
                    '选择词库（纯离线完整大词库 · 共 ${VocabRepository.totalKnownCount} 词）',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: WordBookType.values.map((book) {
                      final cnt = VocabRepository.totalCountFor(book);
                      return ChoiceChip(
                        selected: settings.wordBook == book,
                        showCheckmark: false,
                        label: Text('${book.label} ${book.shortCode} · $cnt词'),
                        onSelected: (_) {
                          controller.updateThemeSettings(
                            settings.copyWith(wordBook: book),
                          );
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '每日推送词数',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: const [1, 3, 5, 10].map((cnt) {
                      return ChoiceChip(
                        selected: settings.dailyWordCount == cnt,
                        showCheckmark: false,
                        label: Text('每天 $cnt 词'),
                        onSelected: (_) {
                          controller.updateThemeSettings(
                            settings.copyWith(dailyWordCount: cnt),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  /// 二级毛玻璃抽屉 1：紧凑无留白 6 款桌面图标 + 5 款开屏动效切换与实时预览
  void _openIconsAndSplashSheet(BuildContext context) {
    showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final scheme = Theme.of(ctx).colorScheme;
          final settings = controller.themeSettings;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '桌面图标 & 开屏动画定制',
                      style: TextStyle(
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
                Text(
                  '桌面应用图标（3 款福理娘 + 3 款极简工具 Logo）',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                // 显式指定 padding: EdgeInsets.zero 彻底消除底部安全区继承留白！
                GridView.count(
                  padding: EdgeInsets.zero,
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.18,
                  children: _launcherIcons.map((item) {
                    final selected = settings.launcherIconKey == item.$1;
                    return GestureDetector(
                      onTap: () async {
                        await controller.updateThemeSettings(
                          settings.copyWith(launcherIconKey: item.$1),
                        );
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text('已切换桌面图标为「${item.$2}」，返回桌面数秒内刷新'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primary.withValues(alpha: 0.15)
                              : scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.28,
                                ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant.withValues(alpha: 0.32),
                            width: selected ? 1.8 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                item.$3,
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: selected
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '启动开屏过渡动画（共 5 套方案）',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (settings.splashStyle != SplashAnimStyle.none)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Future<void>.delayed(
                            const Duration(milliseconds: 180),
                            () => SplashTransitionHost.replayPreview(),
                          );
                        },
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.play_circle_outline, size: 16),
                        label: const Text(
                          '实机预览开屏',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ...SplashAnimStyle.values.map((style) {
                  final active = settings.splashStyle == style;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => controller.updateThemeSettings(
                        settings.copyWith(splashStyle: style),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? scheme.primary.withValues(alpha: 0.14)
                              : scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.25,
                                ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: active
                                ? scheme.primary
                                : scheme.outlineVariant.withValues(alpha: 0.30),
                            width: active ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    style.label,
                                    style: TextStyle(
                                      fontSize: 13.2,
                                      fontWeight: FontWeight.w800,
                                      color: active
                                          ? scheme.primary
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 1.5),
                                  Text(
                                    style.subtitle,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (active)
                              Icon(
                                Icons.check_circle_rounded,
                                color: scheme.primary,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 二级毛玻璃抽屉 2：主题色盘、课表方块三滑块融合微调与深浅色模式
  void _openColorAndPaletteSheet(BuildContext context) {
    const previewCourses = ['水处理生物', '高等数学A', '物理化学', '大学英语'];
    showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final scheme = Theme.of(ctx).colorScheme;
          final brightness = Theme.of(ctx).brightness;
          final settings = controller.themeSettings;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '主题配色与课表方块融合',
                      style: TextStyle(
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
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    ...AppThemes.presets.map((preset) {
                      final selected =
                          settings.customSeedValue == null &&
                          settings.presetKey == preset.key;
                      return GestureDetector(
                        onTap: () => controller.updateThemeSettings(
                          settings.copyWith(
                            presetKey: preset.key,
                            clearCustomSeed: true,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    preset.seedColor,
                                    preset.secondaryColor,
                                  ],
                                ),
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: scheme.onSurface,
                                        width: 2.4,
                                      )
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              preset.name.replaceAll('（默认）', ''),
                              style: const TextStyle(fontSize: 10.5),
                            ),
                          ],
                        ),
                      );
                    }),
                    GestureDetector(
                      onTap: () => _showCustomColorDialog(ctx),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: settings.customSeedValue != null
                                  ? Color(settings.customSeedValue!)
                                  : scheme.surfaceContainerHighest,
                              border: settings.customSeedValue != null
                                  ? Border.all(
                                      color: scheme.onSurface,
                                      width: 2.4,
                                    )
                                  : null,
                            ),
                            child: Icon(
                              Icons.color_lens_outlined,
                              size: 18,
                              color: settings.customSeedValue != null
                                  ? Colors.white
                                  : scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text('自选色', style: TextStyle(fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '课表方块清透融合调节（实时预览）',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: () => controller.updateThemeSettings(
                        settings.copyWith(
                          courseBlockOpacity: 0.36,
                          courseBlockSaturation: 0.28,
                          courseHueSpread: 0.20,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        '恢复清透默认',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: previewCourses.map((cName) {
                    final g = AppThemes.courseGlassStyle(
                      courseName: cName,
                      settings: settings,
                      brightness: brightness,
                    );
                    return Expanded(
                      child: Container(
                        height: 48,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: g.background,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: g.border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                cName,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: g.titleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                _LabeledSlider(
                  label: '课程方块不透明度',
                  valueText: '${(settings.courseBlockOpacity * 100).round()}%',
                  value: settings.courseBlockOpacity.clamp(0.12, 0.90),
                  min: 0.12,
                  max: 0.90,
                  onChanged: (v) => controller.updateThemeSettings(
                    settings.copyWith(courseBlockOpacity: v),
                  ),
                ),
                _LabeledSlider(
                  label: '课程色彩饱和度',
                  valueText:
                      '${(settings.courseBlockSaturation * 100).round()}%',
                  value: settings.courseBlockSaturation.clamp(0.0, 0.85),
                  min: 0.0,
                  max: 0.85,
                  onChanged: (v) => controller.updateThemeSettings(
                    settings.copyWith(courseBlockSaturation: v),
                  ),
                ),
                _LabeledSlider(
                  label: '不同课程色差跨度',
                  valueText: '${(settings.courseHueSpread * 100).round()}%',
                  value: settings.courseHueSpread.clamp(0.0, 1.0),
                  min: 0.0,
                  max: 1.0,
                  onChanged: (v) => controller.updateThemeSettings(
                    settings.copyWith(courseHueSpread: v),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('跟随系统', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('浅色模式', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('深色模式', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (s) => controller.updateThemeSettings(
                      settings.copyWith(themeMode: s.first),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 二级毛玻璃抽屉 3：动态背景与自定义图片/视频壁纸面板
  void _openBackgroundSheet(BuildContext context) {
    final builtInBgTypes = [
      DynamicBgType.wave,
      DynamicBgType.particles,
      DynamicBgType.aurora,
      DynamicBgType.sakura,
      DynamicBgType.starfield,
      DynamicBgType.solid,
    ];
    showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final scheme = Theme.of(ctx).colorScheme;
          final settings = controller.themeSettings;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '动态背景与自定义壁纸',
                      style: TextStyle(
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: builtInBgTypes.map((bg) {
                    final active = settings.bgType == bg;
                    return ChoiceChip(
                      selected: active,
                      showCheckmark: false,
                      avatar: Icon(
                        bg.icon,
                        size: 16,
                        color: active
                            ? scheme.onSecondaryContainer
                            : scheme.primary,
                      ),
                      label: Text(
                        bg.label,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onSelected: (_) => controller.updateThemeSettings(
                        settings.copyWith(bgType: bg),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickMedia(context, isVideo: false),
                        icon: const Icon(Icons.crop_rounded, size: 18),
                        label: Text(
                          settings.bgType == DynamicBgType.customImage
                              ? '更换并裁切图片'
                              : '选图裁切壁纸',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickMedia(context, isVideo: true),
                        icon: const Icon(
                          Icons.video_library_outlined,
                          size: 18,
                        ),
                        label: Text(
                          settings.bgType == DynamicBgType.customVideo
                              ? '更换视频壁纸'
                              : '自选视频壁纸',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _LabeledSlider(
                  label: '全局卡片通透度',
                  valueText: '${(settings.cardOpacity * 100).round()}%',
                  value: settings.cardOpacity.clamp(0.50, 0.96),
                  min: 0.50,
                  max: 0.96,
                  onChanged: (v) => controller.updateThemeSettings(
                    settings.copyWith(cardOpacity: v),
                  ),
                ),
                _LabeledSlider(
                  label: '背景柔和遮罩浓度',
                  valueText: '${(settings.bgDimOpacity * 100).round()}%',
                  value: settings.bgDimOpacity.clamp(0.0, 0.65),
                  min: 0.0,
                  max: 0.65,
                  onChanged: (v) => controller.updateThemeSettings(
                    settings.copyWith(bgDimOpacity: v),
                  ),
                ),
                if (settings.bgType == DynamicBgType.customImage ||
                    settings.bgType == DynamicBgType.customVideo)
                  _LabeledSlider(
                    label: '自定义壁纸模糊度',
                    valueText: settings.bgBlurSigma.toStringAsFixed(1),
                    value: settings.bgBlurSigma.clamp(0.0, 18.0),
                    min: 0.0,
                    max: 18.0,
                    onChanged: (v) => controller.updateThemeSettings(
                      settings.copyWith(bgBlurSigma: v),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCustomColorDialog(BuildContext context) async {
    final currentSeed = controller.themeSettings.effectiveSeedColor;
    double hue = HSLColor.fromColor(currentSeed).hue;
    double sat = HSLColor.fromColor(currentSeed).saturation.clamp(0.35, 0.95);

    await showGlassDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final previewColor = HSLColor.fromAHSL(1, hue, sat, 0.45).toColor();
          return GlassModalCard(
            icon: Icons.palette_rounded,
            title: '自由定制专属主题主色',
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: previewColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  await controller.updateThemeSettings(
                    controller.themeSettings.copyWith(
                      customSeedValue: previewColor.toARGB32(),
                    ),
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('应用该主题色'),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('色相（Hue）', style: TextStyle(fontSize: 12.5)),
                Slider(
                  value: hue,
                  min: 0,
                  max: 360,
                  activeColor: previewColor,
                  onChanged: (v) => setModalState(() => hue = v),
                ),
                const Text('鲜艳度（Saturation）', style: TextStyle(fontSize: 12.5)),
                Slider(
                  value: sat,
                  min: 0.25,
                  max: 0.95,
                  activeColor: previewColor,
                  onChanged: (v) => setModalState(() => sat = v),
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
    final scheme = Theme.of(context).colorScheme;
    final settings = controller.themeSettings;
    final cardAlpha = settings.cardOpacity;
    final profile = controller.profile;

    final currentIcon = _launcherIcons.firstWhere(
      (e) => e.$1 == settings.launcherIconKey,
      orElse: () => _launcherIcons.first,
    );
    final bool hasCustomAvatar =
        settings.customAvatarPath != null &&
        File(settings.customAvatarPath!).existsSync();

    final pendingMemoCount = controller.sortedPendingMemos.length;
    final activeCds = controller.sortedActiveCountdowns;
    final topCdBadge = activeCds.isNotEmpty
        ? '${activeCds.first.daysRemaining(DateTime.now())}天'
        : null;

    final presetLabel = settings.customSeedValue != null
        ? '自定义主色'
        : AppThemes.byKey(settings.presetKey).name.replaceAll('（默认）', '');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        // 1. 顶部个人名片卡（点击头像进入无损长方形原图裁切）
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _customizeTopAvatar(context),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: hasCustomAvatar
                          ? Image.file(
                              File(settings.customAvatarPath!),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            )
                          : Image.asset(
                              currentIcon.$3,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          size: 11,
                          color: scheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name.isNotEmpty ? profile.name : '未登录教务账号',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (profile.studentId.isNotEmpty) profile.studentId,
                        if (profile.className.isNotEmpty) profile.className,
                        if (profile.major.isNotEmpty) profile.major,
                      ].join(' · ').isNotEmpty
                          ? [
                              if (profile.studentId.isNotEmpty)
                                profile.studentId,
                              if (profile.className.isNotEmpty)
                                profile.className,
                              if (profile.major.isNotEmpty) profile.major,
                            ].join(' · ')
                          : '点头像可自由裁切 · 连接 WebVPN 导课表',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.8,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DynamicBackgroundScaffold(
                        settings: settings,
                        child: LoginScreen(
                          controller: controller,
                          isModal: true,
                        ),
                      ),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                ),
                child: Text(
                  controller.hasCredentials ? '账号/重登' : '立即登录',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. 效率与校园百宝箱（紧凑 4x2 八宫格，零留白）
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.96,
          children: [
            _CompactHubTile(
              icon: Icons.checklist_rounded,
              title: '待办备忘',
              subtitle: '桌面微件',
              badge: pendingMemoCount > 0 ? '$pendingMemoCount项' : null,
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      MemoCountdownScreen(controller: controller, initialTab: 0),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.hourglass_bottom_rounded,
              title: '重要日程',
              subtitle: '倒数提醒',
              badge: controller.mergedActiveCountdowns.isNotEmpty
                  ? '${controller.mergedActiveCountdowns.first.daysRemaining(DateTime.now())}天'
                  : topCdBadge,
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      MemoCountdownScreen(controller: controller, initialTab: 1),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.calendar_month_rounded,
              title: '学校校历',
              subtitle: '逐周月历',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SchoolCalendarScreen(controller: controller),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.account_tree_outlined,
              title: '培养计划',
              subtitle: '下学期课',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AcademicPlanScreen(controller: controller),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.groups_2_outlined,
              title: '多人空课',
              subtitle: '8人对比',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PartnerScheduleScreen(controller: controller),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.meeting_room_outlined,
              title: '空闲教室',
              subtitle: '自习速查',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EmptyClassroomScreen(controller: controller),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.auto_fix_high_rounded,
              title: '一键评教',
              subtitle: '自动好评',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EvaluationHelperScreen(controller: controller),
                ),
              ),
            ),
            _CompactHubTile(
              icon: Icons.fact_check_outlined,
              title: '学校选课',
              subtitle: '预选正选',
              cardOpacity: cardAlpha,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CourseSelectionScreen(controller: controller),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // 2.5 证书与荣誉档案（独立紧凑横卡，不破坏 4×2 网格整齐度）
        GlassCard(
          opacityOverride: cardAlpha,
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AchievementArchiveScreen(controller: controller),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.workspace_premium_outlined,
                  color: scheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '证书与荣誉档案',
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      controller.achievements.isEmpty
                          ? '按学年保存获奖证明 · 一键导出 Word 交综评'
                          : '已归档 ${controller.achievements.length} 项荣誉 · 支持一键导出 Word (.docx)',
                      style: TextStyle(
                        fontSize: 11.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 3. 外观与开屏工坊（收纳为清爽摘要行，点击弹出精致毛玻璃半屏面板）
        Text(
          '外观与开屏定制',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 7),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.rocket_launch_outlined,
                  color: scheme.primary,
                ),
                title: const Text(
                  '桌面图标 & 开屏动画',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${currentIcon.$2} · ${settings.splashStyle.label}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _openIconsAndSplashSheet(context),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.palette_outlined, color: scheme.primary),
                title: const Text(
                  '主题配色与课表方块融合',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '$presetLabel · 方块不透明度 ${(settings.courseBlockOpacity * 100).round()}%',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: settings.effectiveSeedColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                onTap: () => _openColorAndPaletteSheet(context),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.wallpaper_rounded, color: scheme.primary),
                title: const Text(
                  '动态背景与自定义壁纸',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${settings.bgType.label} · 卡片通透 ${(settings.cardOpacity * 100).round()}%',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _openBackgroundSheet(context),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.translate_rounded, color: scheme.primary),
                title: const Text(
                  '主页每日卡片（名言 / 单词 / 关闭）',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  settings.dailyCardMode == DailyCardMode.word
                      ? '每日单词 · ${settings.wordBook.shortCode} · 每天 ${settings.dailyWordCount} 词'
                      : settings.dailyCardMode.label,
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _openDailyCardSheet(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 4. 智能提醒与课表偏好
        Text(
          '提醒与课表偏好',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 7),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.notifications_active_outlined,
                  color: scheme.primary,
                ),
                title: const Text(
                  '课前精准提醒（选课 / 单节 / 响铃）',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  settings.notifyUpcomingClass
                      ? '已开启 · 提前 ${settings.classRemindMinutes} 分钟 · ${settings.classRemindRing ? "响铃+震动" : "静音通知"}'
                      : '未开启 · 点击自主选择提醒课程与时间',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: settings.notifyUpcomingClass
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ClassReminderScreen(controller: controller),
                  ),
                ),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.lock_clock_outlined,
                  color: scheme.primary,
                ),
                title: const Text(
                  '锁屏课程卡片（主题联动 / 实机预览）',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  settings.lockscreenCardEnabled
                      ? '已开启 · 课前 ${settings.lockscreenLeadMinutes} 分钟显示${settings.lockscreenPrivacyMode ? ' · 隐私模式' : ''}'
                      : '未开启 · 亮屏即看上课进度与下节教室',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: settings.lockscreenCardEnabled
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        LockscreenCardScreen(controller: controller),
                  ),
                ),
              ),
              const Divider(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '新成绩发布通知与后台自动查分',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  settings.notifyNewGrades
                      ? (settings.bgGradeCheckHours > 0
                          ? '后台每 ${settings.bgGradeCheckHours} 小时静默检查一次（需登录态有效）'
                          : '仅在打开 App 时自动查新成绩')
                      : '已关闭新成绩自动检查与通知',
                  style: const TextStyle(fontSize: 11.2),
                ),
                value: settings.notifyNewGrades,
                onChanged: (v) async {
                  if (v) {
                    await controller.notifyWidget.requestPermissionIfNeeded();
                  }
                  await controller.updateThemeSettings(
                    settings.copyWith(notifyNewGrades: v),
                  );
                },
              ),
              if (settings.notifyNewGrades)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Text(
                        '后台频率',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: const [
                            (0, '仅开App'),
                            (4, '每4小时'),
                            (6, '每6小时'),
                            (12, '每12小时'),
                          ].map((opt) {
                            final active = settings.bgGradeCheckHours == opt.$1;
                            return ChoiceChip(
                              selected: active,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                opt.$2,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onSelected: (_) =>
                                  controller.updateThemeSettings(
                                settings.copyWith(bgGradeCheckHours: opt.$1),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '长按课表方块拖拽临时调课',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '关闭后可防止长按误触拖动',
                  style: TextStyle(fontSize: 11.2),
                ),
                value: settings.enableDragReschedule,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(enableDragReschedule: v),
                ),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '本学期手动调课与停课记录',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  controller.currentSemesterAdjustments.isEmpty
                      ? '暂无 ›'
                      : '${controller.currentSemesterAdjustments.length} 条 ›',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                onTap: () => showAdjustmentHistorySheet(
                  context: context,
                  controller: controller,
                ),
              ),
              const Divider(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '考试前一天 20:00 温馨提醒',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                value: settings.notifyUpcomingExam,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(notifyUpcomingExam: v),
                ),
              ),
              const Divider(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '自动同步教务考试到倒数日',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                value: settings.autoExamCountdown,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(autoExamCountdown: v),
                ),
              ),
              const Divider(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '周课表中灰显非本周课程',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                value: settings.showNonCurrentWeek,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(showNonCurrentWeek: v),
                ),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '本学期第 1 周周一日期',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  '${profile.semesterStartMonday.year}-'
                  '${profile.semesterStartMonday.month.toString().padLeft(2, '0')}-'
                  '${profile.semesterStartMonday.day.toString().padLeft(2, '0')} ›',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                onTap: () => _pickSemesterStartMonday(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 5. 反馈、指南与更新
        Text(
          '反馈、指南与更新',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 7),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.rate_review_outlined,
                  color: scheme.primary,
                ),
                title: const Text(
                  '建议与问题反馈',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '遇到 Bug 或有新点子欢迎留言（每 3 天限发 1 条）',
                  style: TextStyle(fontSize: 11.2),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showFeedbackSubmitDialog(context, controller),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.menu_book_rounded, color: scheme.primary),
                title: const Text(
                  '使用指南与双桌面小组件教程',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showAppGuideSheet(context),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.system_update_rounded,
                  color: scheme.primary,
                ),
                title: const Text(
                  '检查新版本',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '当前版本 v${AppVersionService.currentVersion} · 支持内置加速直装',
                  style: TextStyle(fontSize: 11.2),
                ),
                trailing: TextButton(
                  onPressed: () =>
                      AppVersionService.showWhatsNewDialog(context),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('历史公告', style: TextStyle(fontSize: 12)),
                ),
                onTap: () =>
                    AppVersionService.checkGithubUpdate(context, manual: true),
              ),
              const Divider(height: 2),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.favorite_rounded, color: scheme.primary),
                title: const Text(
                  '喜欢「不想上课」？分享给同学',
                  style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w700),
                ),
                trailing: Icon(
                  Icons.share_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
                onTap: () => shareAppPromotion(context),
              ),
              if (controller.hasSavedData) ...[
                const Divider(height: 2),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(Icons.logout_rounded, color: scheme.error),
                  title: Text(
                    '退出登录并清除保存的密码',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.error,
                    ),
                  ),
                  onTap: () => _confirmLogout(context),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactHubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final double cardOpacity;
  final VoidCallback onTap;

  const _CompactHubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.cardOpacity,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      opacityOverride: cardOpacity,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
      borderRadius: 16,
      onTap: onTap,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: scheme.primary, size: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (badge != null)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5.5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  const _LabeledSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
      ],
    );
  }
}
