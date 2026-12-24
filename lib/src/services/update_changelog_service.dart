import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../widgets/glass_modal.dart';
import 'notification_widget_service.dart';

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
  static const String currentVersion = '1.3.0';
  static const int currentBuildNumber = 10;

  static const String githubRepo = 'YXuanLiu/buxiangshangke';
  static const String workerBaseUrl =
      'https://buxiangshangke-api.buxiangshangke-fjut.workers.dev';
  static const String landingPageUrl =
      'https://yxuanliu.github.io/buxiangshangke';
  static const List<String> defaultMirrorPrefixes = [
    'https://gh-proxy.com/',
    'https://ghfast.top/',
  ];

  static const String _kLastSeenVersion = 'fjut_last_seen_version';
  static const String _kIgnoredRemoteVersion = 'fjut_ignored_remote_version';

  /// 完整历史版本更新记录（可上下滑动完整查看所有历史公告与更新时间）
  static const List<VersionHistoryEntry> fullHistory = [
    VersionHistoryEntry(
      version: 'v1.3.0（当前版本）',
      releaseTime: '2026-12-24 21:00',
      changes: [
        '【长按拖拽调课】周课表支持像移动桌面图标一样长按拖拽课程，支持仅调本周、本周起调整、复制补课、两课互换、跨周调整与临时停课；本地独立保存不怕教务同步覆盖，支持一键撤销与恢复，并自动联动提醒、桌面微件与锁屏卡片。',
        '【锁屏课程卡片】新增跟随 App 主题配色的低功耗原生锁屏课程卡片（默认关闭，可在设置中开启与预览），亮屏即看上课状态、剩余时间、课程进度与下节换教室提醒，支持完整/隐私双模式。',
        '【证书荣誉库】百宝箱新增本地荣誉与证书档案，获奖、考证可随时记录并上传证明照片，按学年自动归档；支持一键生成标准 Word（.docx）文档（含汇总表与证明附图），方便用于学年综评与简历整理。',
        '【后台自动查分】开启新成绩通知后，支持在后台定时静默同步成绩，期末与假期出分第一时间推送通知栏，告别反复手动刷分。',
        '【成绩多维计算】成绩页新增「全部课程 / 必修课程」切换（必修课程含专选，不含公选与重修）与「按学年」筛选，GPA、加权均分与学分更清晰。',
        '【教室位置导航】点击课表详情中的教室即可查看所属校区与教学楼，支持一键调起手机地图导航，找陌生教室不迷路。',
        '【提示条美化】底部原系统灰色提示条全面升级为毛玻璃悬浮样式，与弹窗风格浑然一体。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.2.2',
      releaseTime: '2026-12-17 13:40',
      changes: [
        '【防限流云端更新推送】升级为 Cloudflare 云端缓存接口 + 静态发布清单 + GitHub 官方接口四重自动容错检测，彻底解决 5G 移动流量与校园网共用 IP 触发限流导致收不到新版本推送的问题。',
        '【修复「已是最新版」误报】修复此前网络或接口受限时误提示「当前已是最新版本」的问题，异常时将明确提示并支持一键直达在线下载页。',
        '【多线路内置加速直装】内置直装升级为多条云端可控加速通道自动切换（支持 gh-proxy 等高速节点自动回退 GitHub 官方源），下载更稳更顺畅。',
        '【建议留言板永久云端直连】升级反馈通道默认直连 24 小时云端留言板服务，随时提交建议更快速稳定。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.2.1',
      releaseTime: '2026-12-15 21:10',
      changes: [
        '【学校校历（每年自动更新）】新增离线逐周交互月历（高亮本周与今日）及教务最新官方校历原件直达入口，每年随教务首页通知自动更新。',
        '【主页每日卡片三态升级】每日一句支持自由开关，并可切换为「每日单词」模式（内置精选四级真题核心词 1,162 词、六级真题核心词 1,189 词、雅思核心词 3,396 词，共 5,747 词纯离线真题核心词库，剔除初中低阶基础词，可选每天 1/3/5/10 词与已掌握打卡），同步联动安卓桌面课表微件。',
        '【考试自动同步倒数日】开启后未结束的教务考试会自动合并展示在主页与倒数日列表，考场座位一目了然。',
        '【毕业学分进度 & 教学执行计划】成绩页全部学期视图新增按课程性质分类的毕业学分进度条（目标学分可自定义）；百宝箱新增「培养计划」入口预览下学期课程，并上线寒暑假温馨假期模式。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.2.0',
      releaseTime: '2026-11-30 12:20',
      changes: [
        '【丝滑开屏动效】内置机能终端唤醒、镂空穿透变焦、极速错层瀑布、福理娘眨眼收纳与无动画共 5 套方案，无缝衔接主界面。',
        '【备忘录与倒数日】新增随手待办备忘录、自定义重要日程倒数日及对应桌面小组件，并在主页支持简略预览与快捷打勾。',
        '【课前精准提醒】支持自主勾选需提醒的整门课或单节课，可自定义提前提醒分钟数并独立开关响铃发声。',
        '【内置直装与弹窗美化】升级全套毛玻璃圆角弹窗，支持应用内优先加速站、自动回退 GitHub 源流式下载覆盖安装。',
        '【界面瘦身与裁切修复】模块化重构“我的”页面消除图标留白，修复个人头像裁切时完整保留长方形原图视野。',
      ],
    ),
    VersionHistoryEntry(
      version: 'v1.1.1',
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

  /// 去原生化毛玻璃历史更新公告弹窗（支持完整下拉浏览全部历史版本与更新时间）
  static Future<void> showWhatsNewDialog(BuildContext context) async {
    final scheme = Theme.of(context).colorScheme;
    await showGlassDialog<void>(
      context: context,
      builder: (ctx) {
        return GlassModalCard(
          icon: Icons.history_edu_rounded,
          title: '版本更新公告',
          subtitle: '向下滑动可查看完整历史版本与发布时间',
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('太棒了'),
            ),
          ],
          child: SizedBox(
            height: 380,
            child: Scrollbar(
              thumbVisibility: true,
              child: ListView.separated(
                padding: const EdgeInsets.only(right: 6),
                itemCount: fullHistory.length,
                separatorBuilder: (_, _) => Divider(
                  height: 22,
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                ),
                itemBuilder: (ctx, idx) {
                  final entry = fullHistory[idx];
                  final isLatest = idx == 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isLatest
                                    ? scheme.primary.withValues(alpha: 0.16)
                                    : scheme.surfaceContainerHighest.withValues(
                                        alpha: 0.55,
                                      ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                entry.version,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isLatest
                                      ? scheme.primary
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            entry.releaseTime,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...entry.changes.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: isLatest
                                        ? scheme.primary
                                        : scheme.outline,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.44,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  /// 新成绩发布毛玻璃喜报弹窗
  static Future<void> showNewGradesPopup(
    BuildContext context,
    List<GradeItem> newGrades,
  ) async {
    if (newGrades.isEmpty || !context.mounted) return;
    final scheme = Theme.of(context).colorScheme;
    await showGlassDialog<void>(
      context: context,
      builder: (ctx) {
        return GlassModalCard(
          icon: Icons.celebration_rounded,
          title: '新成绩发布',
          badgeText: '${newGrades.length} 门',
          subtitle: '教务系统刚刚登记了新的课程成绩',
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('知道了'),
            ),
          ],
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: newGrades.map((g) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.40,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.courseName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${g.credit} 学分${g.gpa != null ? ' · 绩点 ${g.gpa!.toStringAsFixed(2)}' : ''}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        g.score,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  static Future<_RemoteReleaseInfo?> _fetchRemoteReleaseInfo() async {
    const reqHeaders = {
      'Accept': 'application/json',
      'User-Agent': 'Buxiangshangke/$currentVersion',
    };

    // 1. 优先查自有 Cloudflare Worker 边缘缓存接口（国内直连秒回，无 GitHub API 60次/h IP 限流）
    // 2. 回退查加速镜像与 GitHub Raw 静态发布清单（无限流）
    final manifestEndpoints = [
      '$workerBaseUrl/api/latest-release',
      'https://gh-proxy.com/https://raw.githubusercontent.com/$githubRepo/main/latest_release.json',
      'https://raw.githubusercontent.com/$githubRepo/main/latest_release.json',
    ];
    for (final endpoint in manifestEndpoints) {
      try {
        final resp = await http
            .get(Uri.parse(endpoint), headers: reqHeaders)
            .timeout(const Duration(seconds: 6));
        if (resp.statusCode != 200) continue;
        final rawText = utf8.decode(resp.bodyBytes).replaceFirst('\uFEFF', '');
        final data = jsonDecode(rawText);
        if (data is! Map<String, dynamic>) continue;
        final verRaw = (data['version'] ?? data['tag_name'] ?? '')
            .toString()
            .trim();
        final ver = verRaw.replaceFirst(RegExp(r'^[vV]'), '');
        if (ver.isEmpty) continue;

        final apkRaw = (data['apk_url'] ?? '').toString().trim();
        final htmlUrl =
            (data['html_url'] ?? 'https://github.com/$githubRepo/releases')
                .toString();
        final notes = (data['body'] ?? '包含功能优化与体验升级，可直接覆盖安装。')
            .toString()
            .trim();
        final List<String> mirrors = [];
        final rawMirrors = data['mirror_prefixes'];
        if (rawMirrors is List) {
          for (final item in rawMirrors) {
            final s = item?.toString().trim() ?? '';
            if (s.startsWith('https://')) mirrors.add(s);
          }
        }
        return _RemoteReleaseInfo(
          version: ver,
          notes: notes,
          apkDownloadUrl: apkRaw.isEmpty ? null : apkRaw,
          htmlUrl: htmlUrl,
          mirrorPrefixes: mirrors.isNotEmpty ? mirrors : defaultMirrorPrefixes,
        );
      } catch (_) {}
    }

    // 3. 最终兜底：直连 GitHub Releases API
    try {
      final uri = Uri.parse(
        'https://api.github.com/repos/$githubRepo/releases/latest',
      );
      final resp = await http
          .get(
            uri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Buxiangshangke/$currentVersion',
            },
          )
          .timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return null;

      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final tagRaw = (data['tag_name'] ?? '').toString().trim();
      final remoteVer = tagRaw.replaceFirst(RegExp(r'^[vV]'), '');
      if (remoteVer.isEmpty) return null;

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
      final notes = (data['body'] ?? '包含功能优化与体验升级，可直接覆盖安装。')
          .toString()
          .trim();

      return _RemoteReleaseInfo(
        version: remoteVer,
        notes: notes,
        apkDownloadUrl: apkDownloadUrl,
        htmlUrl: htmlUrl,
        mirrorPrefixes: defaultMirrorPrefixes,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> checkGithubUpdate(
    BuildContext context, {
    required bool manual,
  }) async {
    try {
      final info = await _fetchRemoteReleaseInfo();
      if (info == null) {
        // 不再将接口限流(403)或网络受限误报为「当前已是最新版本」
        if (manual && context.mounted) {
          showGlassToast(
            context,
            '检查更新受限（网络繁忙），可前往在线下载页查看',
            icon: Icons.cloud_off_rounded,
            actionLabel: '打开下载页',
            onAction: () {
              launchUrl(
                Uri.parse(landingPageUrl),
                mode: LaunchMode.externalApplication,
              );
            },
          );
        }
        return;
      }

      if (!_isNewerVersion(info.version, currentVersion)) {
        if (manual && context.mounted) {
          showGlassToast(
            context,
            '当前已是最新版本 v$currentVersion',
            icon: Icons.check_circle_outline_rounded,
          );
        }
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      if (!manual && prefs.getString(_kIgnoredRemoteVersion) == info.version) {
        return;
      }

      if (!context.mounted) return;
      await showGlassDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _InAppUpdateModal(
          remoteVer: info.version,
          notes: info.notes,
          apkDownloadUrl: info.apkDownloadUrl,
          htmlUrl: info.htmlUrl,
          mirrorPrefixes: info.mirrorPrefixes,
          prefs: prefs,
        ),
      );
    } catch (_) {
      if (manual && context.mounted) {
        showGlassToast(
          context,
          '连接更新服务受限，可前往在线下载页查看',
          icon: Icons.cloud_off_rounded,
          actionLabel: '打开下载页',
          onAction: () {
            launchUrl(
              Uri.parse(landingPageUrl),
              mode: LaunchMode.externalApplication,
            );
          },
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

class _RemoteReleaseInfo {
  final String version;
  final String notes;
  final String? apkDownloadUrl;
  final String htmlUrl;
  final List<String> mirrorPrefixes;

  const _RemoteReleaseInfo({
    required this.version,
    required this.notes,
    required this.apkDownloadUrl,
    required this.htmlUrl,
    required this.mirrorPrefixes,
  });
}

class _InAppUpdateModal extends StatefulWidget {
  final String remoteVer;
  final String notes;
  final String? apkDownloadUrl;
  final String htmlUrl;
  final List<String> mirrorPrefixes;
  final SharedPreferences prefs;

  const _InAppUpdateModal({
    required this.remoteVer,
    required this.notes,
    required this.apkDownloadUrl,
    required this.htmlUrl,
    required this.mirrorPrefixes,
    required this.prefs,
  });

  @override
  State<_InAppUpdateModal> createState() => _InAppUpdateModalState();
}

class _InAppUpdateModalState extends State<_InAppUpdateModal> {
  bool _downloading = false;
  double _progress = 0.0;
  String _statusText = '';
  String? _readyApkPath;
  http.Client? _activeClient;

  @override
  void dispose() {
    _activeClient?.close();
    super.dispose();
  }

  Future<bool> _streamDownloadSingleUrl(
    String url,
    String savePath,
    String routeLabel,
  ) async {
    final client = http.Client();
    _activeClient = client;
    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers['User-Agent'] = 'Buxiangshangke-Updater/1.3.0';
      final resp = await client
          .send(req)
          .timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200) return false;
      final total = resp.contentLength ?? 0;
      final file = File(savePath);
      if (file.existsSync()) await file.delete();
      sink = file.openWrite();

      int received = 0;
      int lastUiMs = 0;
      final sw = Stopwatch()..start();
      List<int> headerBytes = [];

      await for (final chunk in resp.stream.timeout(
        const Duration(seconds: 15),
      )) {
        if (headerBytes.length < 2 && chunk.isNotEmpty) {
          headerBytes.addAll(chunk.take(2 - headerBytes.length));
          if (headerBytes.length >= 2 &&
              (headerBytes[0] != 0x50 || headerBytes[1] != 0x4B)) {
            // 非合法 ZIP/APK 头（可能是代理拦截返回的网页），立即判失败切换备用源
            await sink.close();
            return false;
          }
        }
        sink.add(chunk);
        received += chunk.length;

        final nowMs = sw.elapsedMilliseconds;
        if (mounted && (nowMs - lastUiMs >= 120 || received == total)) {
          lastUiMs = nowMs;
          final speedMbs = nowMs > 0
              ? (received / 1048576.0) / (nowMs / 1000.0)
              : 0.0;
          final mbDone = (received / 1048576.0).toStringAsFixed(1);
          final mbTot = total > 0 ? (total / 1048576.0).toStringAsFixed(1) : '?';
          setState(() {
            _progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
            _statusText =
                '$routeLabel · $mbDone/$mbTot MB (${speedMbs.toStringAsFixed(1)} MB/s)';
          });
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;

      final finalLen = await file.length();
      return finalLen > 5 * 1024 * 1024;
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      return false;
    } finally {
      client.close();
      if (_activeClient == client) _activeClient = null;
    }
  }

  Future<void> _startDownloadAndInstall() async {
    // 若已下载完成（例如刚授予安装权限回来），直接再次调起安装
    if (_readyApkPath != null && File(_readyApkPath!).existsSync()) {
      await _triggerInstall(_readyApkPath!);
      return;
    }

    final rawApkUrl = widget.apkDownloadUrl;
    if (rawApkUrl == null || rawApkUrl.isEmpty) {
      await launchUrl(
        Uri.parse(widget.htmlUrl),
        mode: LaunchMode.externalApplication,
      );
      return;
    }

    setState(() {
      _downloading = true;
      _progress = 0.02;
      _statusText = '正在连接加速网站下载...';
    });

    final tmpDir = await getTemporaryDirectory();
    final savePath = '${tmpDir.path}/buxiangshangke_v${widget.remoteVer}.apk';

    // 1. 依次尝试云端下发的多条加速镜像线路（如 gh-proxy.com -> ghfast.top）
    final prefixes = widget.mirrorPrefixes.isNotEmpty
        ? widget.mirrorPrefixes
        : AppVersionService.defaultMirrorPrefixes;
    bool ok = false;
    for (int i = 0; i < prefixes.length; i++) {
      final rawPrefix = prefixes[i].trim();
      if (rawPrefix.isEmpty) continue;
      final prefix = rawPrefix.endsWith('/') ? rawPrefix : '$rawPrefix/';
      final mirrorUrl = '$prefix$rawApkUrl';
      if (i > 0 && mounted) {
        setState(() {
          _progress = 0.02;
          _statusText = '切换至备用加速线路 ${i + 1} 下载...';
        });
      }
      ok = await _streamDownloadSingleUrl(
        mirrorUrl,
        savePath,
        prefixes.length > 1 ? '加速线路 ${i + 1} 下载中' : '加速网站下载中',
      );
      if (ok || !mounted) break;
    }

    // 2. 若全部加速线路超时或异常，自动回退至 GitHub 官方源下载
    if (!ok && mounted) {
      setState(() {
        _progress = 0.02;
        _statusText = '加速线路受限，已切换至 GitHub 下载...';
      });
      ok = await _streamDownloadSingleUrl(
        rawApkUrl,
        savePath,
        'GitHub 下载中',
      );
    }

    if (!mounted) return;

    if (!ok) {
      setState(() {
        _downloading = false;
        _statusText = '内置下载受网络阻断，正为您打开下载页...';
      });
      await launchUrl(
        Uri.parse(AppVersionService.landingPageUrl),
        mode: LaunchMode.externalApplication,
      );
      return;
    }

    setState(() {
      _downloading = false;
      _progress = 1.0;
      _readyApkPath = savePath;
      _statusText = '下载完成，正在拉起覆盖安装...';
    });
    await _triggerInstall(savePath);
  }

  Future<void> _triggerInstall(String path) async {
    try {
      final res = await NotificationAndWidgetService.installDownloadedApk(path);
      if (!mounted) return;
      if (res == 'NEED_PERMISSION') {
        setState(() {
          _statusText = '请开启「允许安装未知应用」后点击下方按钮直接安装（无需重下）';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusText = '调起安装器失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GlassModalCard(
      icon: Icons.system_update_rounded,
      title: '发现新版本',
      badgeText: 'v${widget.remoteVer}',
      subtitle: '内置直装升级 · 免重新登录保留全部数据',
      bottomArea: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: _downloading ? null : _startDownloadAndInstall,
            child: Text(
              _downloading
                  ? '正在下载 (${(_progress * 100).round()}%)'
                  : (_readyApkPath != null ? '继续安装' : '立即更新'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _downloading
                      ? null
                      : () async {
                          await widget.prefs.setString(
                            AppVersionService._kIgnoredRemoteVersion,
                            widget.remoteVer,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                  child: const Text('跳过此版本', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('下次再说', style: TextStyle(fontSize: 12.5)),
                ),
              ),
            ],
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                widget.notes,
                style: const TextStyle(fontSize: 12.6, height: 1.5),
              ),
            ),
            if (_downloading || _statusText.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _statusText,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 7,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
