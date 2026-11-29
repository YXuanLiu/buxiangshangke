import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';

class AppVersionService {
  static const String currentVersion = '1.1.0';
  static const int currentBuildNumber = 2;

  /// GitHub Release 仓库标识（登录 GitHub 创建仓库后会自动填入真实 owner/repo）
  static const String githubRepo = 'YXuanLiu/buxiangshangke';

  static const String _kLastSeenVersion = 'fjut_last_seen_version';

  static const List<(IconData icon, String title, String desc)> v110Highlights = [
    (
      Icons.widgets_rounded,
      '新增安卓桌面课表小组件',
      '支持在手机/平板桌面直接查看今日课程、教室与每日中英名句，跨天与上下课自动刷新。',
    ),
    (
      Icons.palette_outlined,
      '全新清透融合课表配色与微调滑块',
      '改进课程方块配色，默认低饱和半透明柔和融进壁纸，并支持自由拖动透明度、饱和度与色差跨度。',
    ),
    (
      Icons.notifications_active_outlined,
      '新成绩弹窗 + 任务栏通知提醒',
      '出分时自动弹出喜报并推送手机通知栏提醒，另附上课前 15 分钟与考前一天提醒独立开关。',
    ),
    (
      Icons.grid_view_rounded,
      '空教室查询 · 一键好评 · 双人课表',
      '在“我的”百宝箱新增全校区空闲教室速查、智慧评教一键填好评辅助、室友口令互传对比空闲节次。',
    ),
    (
      Icons.tablet_mac_rounded,
      '平板大屏双栏自适应 & 日历/长图导出',
      '平板与横屏自动切换舒展双栏视图；课表右上角支持一键导出高清课表图片或 .ics 系统日历。',
    ),
  ];

  /// 若当前是首次打开本版本，自动弹出《版本更新公告》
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
                  Icons.auto_awesome_rounded,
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
                      'v1.1.0 版本更新公告',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '无缝覆盖升级 · 感谢您与同学们的反馈',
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
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: v110Highlights.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(item.$1, size: 19, color: scheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.$2,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.$3,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('开始体验'),
            ),
          ],
        );
      },
    );
  }

  /// 应用内弹出新成绩出分提醒卡片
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

  /// 检查 GitHub Releases 最新版本（支持启动时静默检测 + 手动点击检测）
  static Future<void> checkGithubUpdate(
    BuildContext context, {
    required bool manual,
  }) async {
    if (githubRepo.startsWith('fjut-student/')) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前已是最新版本 v$currentVersion')),
        );
      }
      return;
    }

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

      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final tagRaw = (data['tag_name'] ?? '').toString().trim();
      final remoteVer = tagRaw.replaceFirst(RegExp(r'^[vV]'), '');
      if (!_isNewerVersion(remoteVer, currentVersion)) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('太棒啦，当前已是最新版本 (v$currentVersion)')),
          );
        }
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
      final notes = (data['body'] ?? '包含功能优化与问题修复，可直接下载覆盖安装。')
          .toString()
          .trim();

      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              '发现新版本 v$remoteVer',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    notes,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '提示：下载完成后直接点击安装即可原地覆盖升级，无需卸载旧版、无需重新登录。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('稍后再说'),
              ),
              if (apkDownloadUrl != null)
                OutlinedButton(
                  onPressed: () async {
                    final mirror = Uri.parse(
                      'https://ghfast.top/$apkDownloadUrl',
                    );
                    await launchUrl(
                      mirror,
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  child: const Text('加速下载'),
                ),
              FilledButton(
                onPressed: () async {
                  final url = Uri.parse(apkDownloadUrl ?? htmlUrl);
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                },
                child: const Text('官方直链下载'),
              ),
            ],
          );
        },
      );
    } catch (_) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('连接更新服务器超时，请检查网络后再试')),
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
