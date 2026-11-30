import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';

class VersionHistoryEntry {
  final String version;
  final String releaseTime;
  final List<String> changes;

  const VersionHistoryEntry({
    required this.version,
    required this.releaseTime,
    required this.changes,
  });
}

class AppVersionService {
  static const String currentVersion = '1.1.1';
  static const int currentBuildNumber = 3;

  static const String githubRepo = 'YXuanLiu/buxiangshangke';
  static const String landingPageUrl =
      'https://yxuanliu.github.io/buxiangshangke';

  static const String _kLastSeenVersion = 'fjut_last_seen_version';
  static const String _kIgnoredRemoteVersion = 'fjut_ignored_remote_version';

  /// 完整历史版本更新记录（可上下滑动完整查看所有历史公告与更新时间）
  static const List<VersionHistoryEntry> fullHistory = [
    VersionHistoryEntry(
      version: 'v1.1.1（当前版本）',
      releaseTime: '2026-11-30 09:05',
      changes: [
        '【每日名句扩充】等比例收录英文经典、古典诗文、中文名著与经典影视台词，每句均附真实出处。',
        '【图标与自由裁切】预置 6 款桌面图标（3 款娘化形象 + 3 款简约非人物 Logo），支持“我的”头像自定义裁切与背景图片裁切。',
        '【课表方块排版升级】精简教室地点缩写并优化字号行距，小方块内完整清晰展示课程名与上课地点。',
        '【多人小组约会议】课表对比扩展至最多 8 位成员自由勾选，一键扫描全员共同没课的节次。',
        '【建议反馈与安全细节】新增内置建议反馈框、完整可下拉历史更新公告、精炼下载宣传口令及退出登录二次确认框。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.1.0',
      releaseTime: '2026-11-30 00:32',
      changes: [
        '【桌面小组件】新增手机与平板桌面课表微件，直接展示今日课程、教室与每日名句。',
        '【清透融合配色】新增课程方块不透明度、饱和度与色差跨度实时调节滑块。',
        '【通知提醒】支持新成绩发布弹窗与手机通知栏提醒，新增课前 15 分钟与考前一天提醒开关。',
        '【校园百宝箱】新增全校区空闲教室查询、智慧评教一键填好评辅助、高清课表图与 .ics 日历导出，以及平板横屏双栏自适应。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.0.0',
      releaseTime: '2026-11-29 23:25',
      changes: [
        '【初版发布】打通福建理工大学 WebVPN 与统一身份认证双层自动无感登录，支持离线秒开课表。',
        '【核心教务】接入全周次课程表、考试安排考场座位查询、历年成绩与 GPA 统计及学校自主选课界面。',
        '【个性化主题】默认苍霞青绿主色，内置 8 套主题与波浪/樱花/星空动态背景及本地图片、循环视频壁纸。',
      ],
    ),
  ];

  static Future<void> checkAndShowWhatsNewIfNeeded(
    BuildContext context,
    SharedPreferences prefs,
  ) async {
    final seen = prefs.getString(_kLastSeenVersion);
    if (seen == currentVersion) return;
    await prefs.setString(_kLastSeenVersion, currentVersion);
    if (!context.mounted) return;
    await showWhatsNewDialog(context);
  }

  /// 可完整下拉浏览全部历史公告与更新时间的弹窗
  static Future<void> showWhatsNewDialog(BuildContext context) async {
    final scheme = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.history_edu_rounded,
                  color: scheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '版本更新公告',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '向下滑动可查看完整历史版本记录',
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
          content: SizedBox(
            width: 440,
            height: 420,
            child: Scrollbar(
              thumbVisibility: true,
              child: ListView.separated(
                padding: const EdgeInsets.only(right: 6),
                itemCount: fullHistory.length,
                separatorBuilder: (_, _) => const Divider(height: 22),
                itemBuilder: (ctx, idx) {
                  final entry = fullHistory[idx];
                  final isLatest = idx == 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            entry.version,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isLatest
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                          Text(
                            entry.releaseTime,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...entry.changes.map((line) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 12.4,
                                    height: 1.42,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('我知道了'),
            ),
          ],
        );
      },
    );
  }

  static Future<void> showNewGradesPopup(
    BuildContext context,
    List<GradeItem> newGrades,
  ) async {
    if (newGrades.isEmpty || !context.mounted) return;
    final scheme = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(Icons.celebration_rounded, color: scheme.primary),
              const SizedBox(width: 8),
              Text(
                '新成绩发布（${newGrades.length} 门）',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: newGrades.take(8).map((g) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    g.courseName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${g.credit} 学分${g.gpa != null ? ' · 绩点 ${g.gpa!.toStringAsFixed(2)}' : ''}',
                  ),
                  trailing: Text(
                    g.score,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: scheme.primary,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );
  }

  static Future<void> checkGithubUpdate(
    BuildContext context, {
    required bool manual,
  }) async {
    try {
      final uri = Uri.parse(
        'https://api.github.com/repos/$githubRepo/releases/latest',
      );
      final resp = await http
          .get(uri, headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 8));

      if (resp.statusCode != 200) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('当前已是最新版本 v$currentVersion')),
          );
        }
        return;
      }

      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final tagRaw = (data['tag_name'] ?? '').toString().trim();
      final remoteVer = tagRaw.replaceFirst(RegExp(r'^[vV]'), '');
      if (!_isNewerVersion(remoteVer, currentVersion)) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('当前已是最新版本 v$currentVersion')),
          );
        }
        return;
      }

      // 若是自动检查且用户此前对这一版选择了“暂不更新此版”，则静默跳过不打扰
      final prefs = await SharedPreferences.getInstance();
      if (!manual && prefs.getString(_kIgnoredRemoteVersion) == remoteVer) {
        return;
      }

      String? apkDownloadUrl;
      final assets = data['assets'];
      if (assets is List) {
        for (final a in assets) {
          if (a is Map<String, dynamic>) {
            final name = (a['name'] ?? '').toString().toLowerCase();
            if (name.endsWith('.apk')) {
              apkDownloadUrl = a['browser_download_url']?.toString();
              break;
            }
          }
        }
      }
      final htmlUrl =
          (data['html_url'] ?? 'https://github.com/$githubRepo/releases')
              .toString();
      final notes = (data['body'] ?? '包含功能优化与体验升级，可直接下载覆盖安装。')
          .toString()
          .trim();

      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Row(
              children: [
                Icon(Icons.system_update_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '发现新版本 v$remoteVer',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '本次更新内容：',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        notes,
                        style: const TextStyle(fontSize: 12.8, height: 1.48),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '提示：可自由选择是否更新；下载完成后直接安装即可原地覆盖升级，免重新登录。',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await prefs.setString(_kIgnoredRemoteVersion, remoteVer);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('跳过此版'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('暂不更新'),
              ),
              FilledButton(
                onPressed: () async {
                  final target = apkDownloadUrl != null
                      ? 'https://ghfast.top/$apkDownloadUrl'
                      : htmlUrl;
                  await launchUrl(
                    Uri.parse(target),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: const Text('立即更新'),
              ),
            ],
          );
        },
      );
    } catch (_) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('连接更新服务超时，请稍后再试')),
        );
      }
    }
  }

  static bool _isNewerVersion(String remote, String local) {
    final rParts = remote
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final lParts = local
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    for (int i = 0; i < 3; i++) {
      final rv = i < rParts.length ? rParts[i] : 0;
      final lv = i < lParts.length ? lParts[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }
}
