import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/fjut_sync_engine.dart';
import '../state/app_controller.dart';
import '../widgets/dynamic_background.dart';

/// 福建理工大学校历查看页：
/// Tab 0「交互周历」：纯离线按本学期真实起止日期生成逐周 7 列月历，自动高亮本周与今日；
/// Tab 1「官方校历原件」：自动复用 WebVPN 会话打开教务首页最新置顶校历通知，每年自动跟随学校更新。
class SchoolCalendarScreen extends StatefulWidget {
  final AppController controller;
  final int initialTab;

  const SchoolCalendarScreen({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  @override
  State<SchoolCalendarScreen> createState() => _SchoolCalendarScreenState();
}

class _SchoolCalendarScreenState extends State<SchoolCalendarScreen> {
  static const List<String> _weekHeaders = ['一', '二', '三', '四', '五', '六', '日'];

  late int _tab;
  bool _refreshing = false;

  // 官方校历原件 WebView 按需懒加载
  WebViewController? _webCtrl;
  bool _webInitialized = false;
  bool _preparingSession = false;
  String _statusTip = '正在准备学校 WebVPN 登录态...';
  double _progress = 0;
  bool _desktopUa = true;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    if (_tab == 1) {
      _ensureWebReady();
    }
  }

  Future<void> _handleRefreshCalendar() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await widget.controller.refreshSchoolCalendarOnly();
      if (_webInitialized && _webCtrl != null) {
        await _loadOfficialCalendarUrl();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已从教务系统同步最新学年校历')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _ensureWebReady() async {
    if (_webInitialized) return;
    _webInitialized = true;
    setState(() {
      _preparingSession = true;
      _statusTip = '正在复用学校 WebVPN 登录态...';
    });

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100.0);
          },
        ),
      );
    _webCtrl = ctrl;
    await _applyUserAgent();

    if (widget.controller.hasCredentials &&
        !widget.controller.syncEngine.isLoggedIntoJw) {
      try {
        await widget.controller.syncEngine.ensureLoggedIn(
          username: widget.controller.username,
          password: widget.controller.password,
        );
      } catch (e) {
        if (mounted) {
          setState(() {
            _statusTip =
                '自动登录提示：${e.toString().replaceFirst('Exception: ', '')}';
          });
        }
      }
    }

    if (!mounted) return;
    setState(() => _preparingSession = false);
    await _loadOfficialCalendarUrl();
  }

  Future<void> _applyUserAgent() async {
    await _webCtrl?.setUserAgent(
      _desktopUa
          ? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36'
          : 'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    );
  }

  Future<void> _loadOfficialCalendarUrl() async {
    final noticeUrl = widget.controller.schoolCalendar?.noticeUrl ?? '';
    final target =
        noticeUrl.isNotEmpty ? noticeUrl : FjutSyncEngine.jwHomeUrl;
    await _webCtrl?.loadRequest(Uri.parse(target));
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
              title: const Text('学校校历'),
              actions: [
                if (_tab == 1 && _webCtrl != null) ...[
                  IconButton(
                    tooltip: _desktopUa ? '切换为手机视图' : '切换为电脑宽屏视图',
                    onPressed: () async {
                      setState(() => _desktopUa = !_desktopUa);
                      await _applyUserAgent();
                      await _webCtrl?.reload();
                    },
                    icon: Icon(
                      _desktopUa
                          ? Icons.desktop_windows_rounded
                          : Icons.phone_android_rounded,
                    ),
                  ),
                ],
                IconButton(
                  tooltip: '同步最新学年校历',
                  onPressed: _refreshing ? null : _handleRefreshCalendar,
                  icon: _refreshing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.primary,
                          ),
                        )
                      : const Icon(Icons.sync_rounded),
                ),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.calendar_month_rounded, size: 18),
                        label: Text('交互周历（离线）'),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.article_outlined, size: 18),
                        label: Text('官方校历原件'),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) {
                      final next = s.first;
                      setState(() => _tab = next);
                      if (next == 1) {
                        _ensureWebReady();
                      }
                    },
                  ),
                ),
                Expanded(
                  child: _tab == 0
                      ? _buildInteractiveCalendar(context, cardAlpha, scheme)
                      : _buildOfficialWebView(context, scheme),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInteractiveCalendar(
    BuildContext context,
    double cardAlpha,
    ColorScheme scheme,
  ) {
    final profile = widget.controller.profile;
    final cache = widget.controller.schoolCalendar;
    final startMonday = DateTime(
      profile.semesterStartMonday.year,
      profile.semesterStartMonday.month,
      profile.semesterStartMonday.day,
    );
    final totalWeeks = profile.totalWeeks.clamp(1, 26);
    final endSunday = startMonday.add(Duration(days: totalWeeks * 7 - 1));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diffDays = today.difference(startMonday).inDays;
    final bool isBeforeStart = diffDays < 0;
    final bool isAfterEnd = today.isAfter(endSunday);
    final int currentWeekNum =
        (isBeforeStart || isAfterEnd) ? -1 : (diffDays ~/ 7) + 1;

    String fmt(DateTime dt) =>
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    final rangeDisplay = (cache != null && cache.semesterRangeText.isNotEmpty)
        ? cache.semesterRangeText
        : '${fmt(startMonday)} 至 ${fmt(endSunday)}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 36),
      children: [
        // 顶部摘要卡片
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.event_note_rounded,
                      color: scheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cache?.title.isNotEmpty == true
                              ? cache!.title
                              : '${profile.currentSemesterLabel} 校历',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '本学期区间：$rangeDisplay（共 $totalWeeks 周）',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _InfoTag(
                    icon: Icons.today_rounded,
                    text: isBeforeStart
                        ? '距开学还有 ${-diffDays} 天'
                        : (isAfterEnd
                            ? '当前处于假期中'
                            : '当前第 $currentWeekNum / $totalWeeks 周'),
                    color: scheme.primary,
                  ),
                  if (cache != null && cache.publishDate.isNotEmpty)
                    _InfoTag(
                      icon: Icons.campaign_outlined,
                      text: '教务发布 ${cache.publishDate}',
                      color: scheme.secondary,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '每年新学年校历发布后，点击右上角同步即可自动拉取最新官方校历通知~',
                      style: TextStyle(
                        fontSize: 11.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      setState(() => _tab = 1);
                      _ensureWebReady();
                    },
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('看原件 ›'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 星期表头
        GlassCard(
          opacityOverride: cardAlpha,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      '周次',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ...List.generate(7, (idx) {
                    final isWeekend = idx >= 5;
                    return Expanded(
                      child: Text(
                        _weekHeaders[idx],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isWeekend
                              ? scheme.tertiary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }),
                ],
              ),
              const Divider(height: 14),
              ...List.generate(totalWeeks, (weekIdx) {
                final weekNum = weekIdx + 1;
                final isCurrentWeek = weekNum == currentWeekNum;
                final weekMonday =
                    startMonday.add(Duration(days: weekIdx * 7));

                return Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: isCurrentWeek
                      ? BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.35),
                          ),
                        )
                      : null,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Column(
                          children: [
                            Text(
                              'W$weekNum',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isCurrentWeek
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: isCurrentWeek
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            if (isCurrentWeek)
                              Text(
                                '本周',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: scheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      ...List.generate(7, (dayIdx) {
                        final cellDate =
                            weekMonday.add(Duration(days: dayIdx));
                        final isToday = cellDate.year == today.year &&
                            cellDate.month == today.month &&
                            cellDate.day == today.day;
                        final isFirstDayOfMonth = cellDate.day == 1 ||
                            (weekIdx == 0 && dayIdx == 0);
                        final isWeekend = dayIdx >= 5;

                        return Expanded(
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: isToday
                                  ? BoxDecoration(
                                      color: scheme.primary,
                                      shape: BoxShape.circle,
                                    )
                                  : null,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (isFirstDayOfMonth && !isToday)
                                    Text(
                                      '${cellDate.month}月',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        height: 1.0,
                                        fontWeight: FontWeight.w800,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  Text(
                                    '${cellDate.day}',
                                    style: TextStyle(
                                      fontSize: isFirstDayOfMonth && !isToday
                                          ? 11.5
                                          : 12.5,
                                      height: 1.1,
                                      fontWeight: isToday
                                          ? FontWeight.w900
                                          : FontWeight.w600,
                                      color: isToday
                                          ? scheme.onPrimary
                                          : (isWeekend
                                              ? scheme.onSurfaceVariant
                                              : scheme.onSurface),
                                    ),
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
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOfficialWebView(BuildContext context, ColorScheme scheme) {
    if (_preparingSession || _webCtrl == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text(
                _statusTip,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_progress > 0 && _progress < 1)
          LinearProgressIndicator(value: _progress, minHeight: 2.5),
        Expanded(child: WebViewWidget(controller: _webCtrl!)),
      ],
    );
  }
}

class _InfoTag extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InfoTag({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
