import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/update_changelog_service.dart';

Future<void> showAppGuideSheet(BuildContext context) async {
  final scheme = Theme.of(context).colorScheme;
  const guideItems = <(IconData, String, String)>[
    (
      Icons.widgets_outlined,
      '1. 怎么添加手机/平板桌面课表小组件？',
      '在系统桌面双指捏合（或长按空白处）点“小组件/微件”，找到「不想上课 · 今日课表」拖到桌面即可，含今日课程与每日名句出处。',
    ),
    (
      Icons.crop_rounded,
      '2. 怎么换桌面图标、裁切头像与壁纸？',
      '在“我的”点击左上角头像可自由裁切自定义头像；在“桌面图标与主题”中可一键切换 6 款内置图标（含 3 款娘化与 3 款极简非人物 Logo），选图片壁纸时也会自动弹出比例裁切框。',
    ),
    (
      Icons.groups_2_outlined,
      '3. 怎么用多人课表对比约小组会议？',
      '打开“我的 → 多人课表”，最多可粘贴导入 8 位组员的课表口令，勾选本次参会成员即可一键找出“全员没课”的节次。',
    ),
    (
      Icons.palette_outlined,
      '4. 怎么微调课表方块透明度与饱和度？',
      '在“我的 → 主题与课表配色微调”中拖动透明度、饱和度与色差滑块即可实时预览调整。',
    ),
    (
      Icons.rate_review_outlined,
      '5. 遇到问题怎么提建议或在线更新？',
      '在“我的”底部点「建议与问题反馈」即可直达开发者（每 3 天可发 1 条）；收到新版安装包直接点击覆盖安装即可免重新登录升级。',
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
        initialChildSize: 0.76,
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
                          '如果喜欢这个软件，欢迎宣传分享！',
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
                      '无广告、不上传隐私，专为福理同学打磨。欢迎分享给室友与同学一起用~',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () => shareAppPromotion(ctx),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('一键复制精炼口令并分享'),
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

/// 精炼简短的一键分享口令（附下载页地址并提示下拉下载 APK 安装，同时附备用发布页）
Future<void> shareAppPromotion(BuildContext context) async {
  const text =
      '推荐咱们福理无广告课表 App「不想上课」（自动导课表/考场/成绩/空教室/小组件）：'
      '${AppVersionService.landingPageUrl} （打开页面下拉下载 apk 并安装；备用：https://github.com/${AppVersionService.githubRepo}/releases ）';

  await Clipboard.setData(const ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('分享口令已复制！')),
    );
  }
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } catch (_) {}
}
