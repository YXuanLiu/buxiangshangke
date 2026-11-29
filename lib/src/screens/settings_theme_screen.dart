import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/update_changelog_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/app_guide_and_share_sheet.dart';
import '../widgets/dynamic_background.dart';
import 'course_selection_screen.dart';
import 'empty_classroom_screen.dart';
import 'evaluation_helper_screen.dart';
import 'login_screen.dart';
import 'partner_schedule_screen.dart';

class SettingsThemeScreen extends StatelessWidget {
  final AppController controller;

  const SettingsThemeScreen({super.key, required this.controller});

  Future<void> _pickMedia(BuildContext context, {required bool isVideo}) async {
    final picker = ImagePicker();
    try {
      final XFile? picked = isVideo
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 90,
            );
      if (picked == null) return;
      await controller.applyCustomBackgroundFile(picked.path, isVideo: isVideo);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isVideo ? '已切换为自定义视频动态背景' : '已切换为自定义图片背景'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('选取媒体文件失败：$e')),
        );
      }
    }
  }

  Future<void> _showCustomColorDialog(BuildContext context) async {
    final currentSeed = controller.themeSettings.effectiveSeedColor;
    double hue = HSLColor.fromColor(currentSeed).hue;
    double sat = HSLColor.fromColor(currentSeed).saturation.clamp(0.35, 0.95);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final previewColor = HSLColor.fromAHSL(1, hue, sat, 0.45).toColor();
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: previewColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          '自由定制专属主题主色',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('色相（Hue）', style: TextStyle(fontSize: 12.5)),
                    Slider(
                      value: hue,
                      min: 0,
                      max: 360,
                      activeColor: previewColor,
                      onChanged: (v) => setModalState(() => hue = v),
                    ),
                    const Text(
                      '鲜艳度（Saturation）',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    Slider(
                      value: sat,
                      min: 0.25,
                      max: 0.95,
                      activeColor: previewColor,
                      onChanged: (v) => setModalState(() => sat = v),
                    ),
                    const SizedBox(height: 10),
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
                ),
              ),
            );
          },
        );
      },
    );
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final settings = controller.themeSettings;
    final cardAlpha = settings.cardOpacity;
    final profile = controller.profile;

    final builtInBgTypes = [
      DynamicBgType.wave,
      DynamicBgType.particles,
      DynamicBgType.aurora,
      DynamicBgType.sakura,
      DynamicBgType.starfield,
      DynamicBgType.solid,
    ];

    const previewCourses = ['水处理生物', '高等数学A', '物理化学', '大学英语'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        // 1. 个人信息卡片
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/images/app_icon.jpg',
                  width: 58,
                  height: 58,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name.isNotEmpty ? profile.name : '未登录教务账号',
                      style: TextStyle(
                        fontSize: 18,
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
                          : '连接福建理工大学 WebVPN 同步课表、考试与成绩',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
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
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                child: Text(
                  controller.hasCredentials ? '账号/重登' : '立即登录',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. 校园百宝箱紧凑 2x2 宫格（收纳选课、空教室、一键好评、双人课表，界面清爽不臃肿）
        Row(
          children: [
            Expanded(
              child: _QuickToolTile(
                icon: Icons.fact_check_outlined,
                title: '学校选课',
                subtitle: '自主选课与预选',
                cardOpacity: cardAlpha,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CourseSelectionScreen(controller: controller),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickToolTile(
                icon: Icons.meeting_room_outlined,
                title: '空闲教室',
                subtitle: '全校区自习室速查',
                cardOpacity: cardAlpha,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        EmptyClassroomScreen(controller: controller),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickToolTile(
                icon: Icons.auto_fix_high_rounded,
                title: '评教一键好评',
                subtitle: '智慧评教自动填表',
                cardOpacity: cardAlpha,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        EvaluationHelperScreen(controller: controller),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickToolTile(
                icon: Icons.people_outline_rounded,
                title: '双人课表对比',
                subtitle: '口令互传找共同空课',
                cardOpacity: cardAlpha,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PartnerScheduleScreen(controller: controller),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        // 3. 主题色 + 课表课程方块视觉微调工坊
        Text(
          '主题与课表配色微调',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '主题主色调（默认苍霞青绿）',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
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
                            width: 38,
                            height: 38,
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
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            preset.name.replaceAll('（默认）', ''),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  GestureDetector(
                    onTap: () => _showCustomColorDialog(context),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: settings.customSeedValue != null
                                ? Color(settings.customSeedValue!)
                                : scheme.surfaceContainerHighest,
                            border: settings.customSeedValue != null
                                ? Border.all(
                                    color: scheme.onSurface,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                          child: Icon(
                            Icons.color_lens_outlined,
                            size: 19,
                            color: settings.customSeedValue != null
                                ? Colors.white
                                : scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('自选色', style: TextStyle(fontSize: 10.5)),
                      ],
                    ),
                  ),
                ],
              ),

              const Divider(height: 26),

              // 课程方块实时预览 + 三项调节滑块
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
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: const Text('恢复清透默认', style: TextStyle(fontSize: 11.5)),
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
                      height: 52,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: g.background,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: g.border),
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 2.8,
                            margin: const EdgeInsets.fromLTRB(6, 4, 6, 3),
                            decoration: BoxDecoration(
                              color: g.accentBar,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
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
              const SizedBox(height: 10),
              _LabeledSlider(
                label: '课程方块不透明度（越低越通透融进壁纸）',
                valueText: '${(settings.courseBlockOpacity * 100).round()}%',
                value: settings.courseBlockOpacity.clamp(0.12, 0.90),
                min: 0.12,
                max: 0.90,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(courseBlockOpacity: v),
                ),
              ),
              _LabeledSlider(
                label: '课程色彩饱和度（越低越柔和莫兰迪）',
                valueText: '${(settings.courseBlockSaturation * 100).round()}%',
                value: settings.courseBlockSaturation.clamp(0.0, 0.85),
                min: 0.0,
                max: 0.85,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(courseBlockSaturation: v),
                ),
              ),
              _LabeledSlider(
                label: '不同课程色差跨度（0% 为统一纯单色玻璃）',
                valueText: '${(settings.courseHueSpread * 100).round()}%',
                value: settings.courseHueSpread.clamp(0.0, 1.0),
                min: 0.0,
                max: 1.0,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(courseHueSpread: v),
                ),
              ),

              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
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
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 4. 动态背景与图片/视频壁纸
        Text(
          '动态背景与自定义壁纸',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    label: Text(bg.label, style: const TextStyle(fontSize: 12)),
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
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        settings.bgType == DynamicBgType.customImage
                            ? '更换图片壁纸'
                            : '自选图片壁纸',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickMedia(context, isVideo: true),
                      icon: const Icon(Icons.video_library_outlined, size: 18),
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
              const SizedBox(height: 10),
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
        ),

        const SizedBox(height: 18),

        // 5. 通知提醒与课表偏好卡片
        Text(
          '通知提醒与课表设置',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '新成绩发布任务栏通知提醒',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '老师登分后在手机通知栏推送并弹出喜报',
                  style: TextStyle(fontSize: 11.5),
                ),
                value: settings.notifyNewGrades,
                onChanged: (v) async {
                  if (v) await controller.notifyWidget.requestPermissionIfNeeded();
                  await controller.updateThemeSettings(
                    settings.copyWith(notifyNewGrades: v),
                  );
                },
              ),
              const Divider(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '上课前 15 分钟通知栏提醒',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '自动附带教室地点，单双周不漏课',
                  style: TextStyle(fontSize: 11.5),
                ),
                value: settings.notifyUpcomingClass,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(notifyUpcomingClass: v),
                ),
              ),
              const Divider(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '考试前一天 20:00 温馨提醒',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '提前一天提醒考场位置与座位号',
                  style: TextStyle(fontSize: 11.5),
                ),
                value: settings.notifyUpcomingExam,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(notifyUpcomingExam: v),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => controller.notifyWidget.sendTestNotification(),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.notifications_outlined, size: 15),
                  label: const Text('发送一条测试通知', style: TextStyle(fontSize: 12)),
                ),
              ),
              const Divider(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '周课表中灰显非本周课程',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                value: settings.showNonCurrentWeek,
                onChanged: (v) => controller.updateThemeSettings(
                  settings.copyWith(showNonCurrentWeek: v),
                ),
              ),
              const Divider(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '本学期第 1 周周一日期',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${profile.semesterStartMonday.year}-'
                  '${profile.semesterStartMonday.month.toString().padLeft(2, '0')}-'
                  '${profile.semesterStartMonday.day.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.edit_calendar_outlined, size: 20),
                onTap: () => _pickSemesterStartMonday(context),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 6. 使用指南、检查更新与欢迎宣传分享区
        Text(
          '指南、更新与分享',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.menu_book_rounded, color: scheme.primary),
                title: const Text(
                  '应用使用指南与小组件教程',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '桌面小组件添加、双人课表、一键评教等快速上手说明',
                  style: TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showAppGuideSheet(context),
              ),
              const Divider(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.system_update_rounded,
                  color: scheme.primary,
                ),
                title: const Text(
                  '检查新版本',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '当前版本 v${AppVersionService.currentVersion} · 支持直接覆盖升级免重登',
                  style: TextStyle(fontSize: 11.5),
                ),
                trailing: TextButton(
                  onPressed: () =>
                      AppVersionService.showWhatsNewDialog(context),
                  child: const Text('更新公告', style: TextStyle(fontSize: 12)),
                ),
                onTap: () =>
                    AppVersionService.checkGithubUpdate(context, manual: true),
              ),
              const Divider(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.favorite_rounded, color: scheme.primary),
                title: const Text(
                  '喜欢「不想上课」？欢迎向同学宣传推荐',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '纯公益无广告，点此一键复制推荐语与下载链接分享给室友~',
                  style: TextStyle(fontSize: 11.5),
                ),
                trailing: Icon(Icons.share_rounded, size: 19, color: scheme.primary),
                onTap: () => shareAppPromotion(context),
              ),
              if (controller.hasSavedData) ...[
                const Divider(height: 4),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout_rounded, color: scheme.error),
                  title: Text(
                    '退出登录并清除保存的密码',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.error,
                    ),
                  ),
                  onTap: () async {
                    await controller.logout(clearCache: false);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已退出账号，离线课表缓存仍保留')),
                      );
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final double cardOpacity;
  final VoidCallback onTap;

  const _QuickToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.cardOpacity,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      opacityOverride: cardOpacity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      borderRadius: 16,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: scheme.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.8,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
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
