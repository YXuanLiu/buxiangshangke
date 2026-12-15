import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/update_changelog_service.dart';

Future<void> showAppGuideSheet(BuildContext context) async {
  final scheme = Theme.of(context).colorScheme;
  const guideItems = <(IconData, String, String)>[
    (
      Icons.widgets_outlined,
      '1. 怎么添加两款手机桌面小组件（课表 + 待办倒数）？',
      '在系统桌面双指捏合（或长按空白处）点“小组件/微件”，找到「不想上课 · 今日课表」或「不想上课 · 待办与倒数」拖到桌面即可。待办微件还支持直接在桌面点选方框打勾完成~',
    ),
    (
      Icons.rocket_launch_outlined,
      '2. 怎么切换 5 款开屏动画、6 款图标与无损裁切头像？',
      '在“我的 → 桌面图标 & 开屏动画”中可一键切换 5 款开屏动效并实机预览；点击“我的”左上角头像可按完整长方形原图无损缩放裁切自定义头像。',
    ),
    (
      Icons.notifications_active_outlined,
      '3. 怎么单独选某一节课进行课前响铃提醒？',
      '打开“我的 → 课前精准提醒”，可自由选择提前分钟数、是否响铃发声，并可按整门课或点击展开单独勾选某一节课提醒。',
    ),
    (
      Icons.translate_rounded,
      '4. 怎么切换每日单词（四六级/雅思）或关闭每日一句？',
      '点击主页每日卡片右上角调节图标（或进入“我的 → 主页每日卡片”），即可切换「每日一句 / 每日单词 / 关闭」，单词模式支持四级、六级、雅思词库与每天 1/3/5/10 词打卡，并同步联动桌面微件。',
    ),
    (
      Icons.calendar_month_rounded,
      '5. 怎么查看学校校历、下学期培养计划与毕业学分？',
      '点击主页顶部周次或“我的 → 学校校历”可离线看逐周月历，也能一键直达每年自动更新的教务官方校历原件；“培养计划”可预览下学期课程，“成绩 → 全部学期”可查看毕业学分进度。',
    ),
    (
      Icons.groups_2_outlined,
      '6. 怎么用多人课表对比约小组会议与提建议？',
      '打开“我的 → 多人空课”最多支持 8 位组员共同查空课；底部点「建议与问题反馈」可直达开发者（每 3 天限发 1 条），收到更新推送点击「立即更新」即可内置加速直装。',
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
