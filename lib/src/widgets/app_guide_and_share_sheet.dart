import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/update_changelog_service.dart';

/// 应用使用指南与欢迎宣传分享弹窗（精炼好懂、不臃肿）
Future<void> showAppGuideSheet(BuildContext context) async {
  final scheme = Theme.of(context).colorScheme;
  const guideItems = <(IconData, String, String)>[
    (
      Icons.widgets_outlined,
      '1. 怎么把课表放到手机/平板桌面？',
      '在系统桌面双指捏合（或长按空白处）进入“小组件/微件”，找到「不想上课 · 今日课表」拖到桌面即可！支持自由拉伸尺寸，带今日课程与每日英语名句。',
    ),
    (
      Icons.palette_outlined,
      '2. 怎么把课表方块调得更清透柔和？',
      '在“我的 → 主题色彩与外观”里，可以直接拖动「课程透明度」「色彩饱和度」与「色差跨度」三条滑块。把色差拉到最低还能变成高级纯单色毛玻璃风！',
    ),
    (
      Icons.notifications_active_outlined,
      '3. 怎么确保收到新成绩与上课通知？',
      '在“我的 → 通知提醒”打开开关，并在手机系统设置中允许本软件“通知权限”（若希望锁屏后台准时响铃，可顺手开启自启动/省电无限制）。',
    ),
    (
      Icons.people_outline_rounded,
      '4. 怎么和室友/对象对比空闲课表？',
      '打开“我的 → 双人课表”，点「复制我的口令」发给同学；再把同学发来的口令粘贴导入，就能一眼看到两人哪几节课同时没课，还能在周课表右上角菜单切换查看对方整周课表。',
    ),
    (
      Icons.auto_fix_high_outlined,
      '5. 一键好评与选课怎么用？',
      '在“我的”顶部百宝箱点进「一键好评」，打开具体一门待评问卷后点右下角悬浮按钮即可自动勾选好评与评语（为安全起见不会替您点提交，核对无误后手点提交即可）。',
    ),
    (
      Icons.system_update_alt_rounded,
      '6. 升级新版需要卸载重登吗？',
      '完全不需要！收到新版 APK 或在应用内点“检查更新”下载后，直接点击安装即可原地覆盖升级，账号密码、课表和视频壁纸全部保留。',
    ),
  ];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: scheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (ctx, scrollCtrl) {
          return ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book_rounded, color: scheme.primary),
                  const SizedBox(width: 8),
                  const Text(
                    '「不想上课」快速使用指南',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...guideItems.map((g) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(g.$1, size: 20, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.$2,
                              style: const TextStyle(
                                fontSize: 13.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              g.$3,
                              style: TextStyle(
                                fontSize: 12.2,
                                height: 1.42,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      scheme.primary.withValues(alpha: 0.14),
                      scheme.secondary.withValues(alpha: 0.10),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '如果喜欢这个软件，欢迎向同学宣传推荐！',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '「不想上课」无广告、不上传任何个人隐私，专为福建理工大学同学打磨。如果您觉得用起来清爽顺手，非常欢迎分享给室友、班级群或学弟学妹一起使用~',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () => shareAppPromotion(ctx),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('一键分享推荐给福理同学'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> shareAppPromotion(BuildContext context) async {
  final repoUrl = AppVersionService.githubRepo.startsWith('fjut-student/')
      ? ''
      : '\n下载与更新地址：https://github.com/${AppVersionService.githubRepo}/releases/latest';
  final text =
      '安利一个专为咱们福建理工大学做的宝藏课表 App「不想上课」！\n'
      '直连学校 WebVPN 自动导课表、查考场座位、算成绩 GPA、查空教室、一键填评教，还带桌面小组件和自定义视频动态壁纸，手机和平板都巨丝滑无广告~$repoUrl';

  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('推荐文案已复制，正在打开分享面板~')),
    );
  }
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } catch (_) {}
}
