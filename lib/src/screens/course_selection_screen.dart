import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/fjut_sync_engine.dart';
import '../state/app_controller.dart';

/// 学校选课系统内嵌界面（自动复用 WebVPN 与统一身份认证登录态，支持自主选课与课程预选切换）
class CourseSelectionScreen extends StatefulWidget {
  final AppController controller;

  const CourseSelectionScreen({super.key, required this.controller});

  @override
  State<CourseSelectionScreen> createState() => _CourseSelectionScreenState();
}

class _CourseSelectionScreenState extends State<CourseSelectionScreen> {
  static const String _zzxkUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/xsxk/zzxkyzb_cxZzxkYzbIndex.html?gnmkdm=N253512&layout=default';
  static const String _kcyxUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/kcyx/kcyx_cxYxkcIndex.html?gnmkdm=N253525&layout=default';

  late final WebViewController _webCtrl;
  bool _preparingSession = true;
  String _statusTip = '正在准备学校 WebVPN 登录态...';
  double _progress = 0;
  bool _desktopUa = true;
  int _tabIdx = 0;

  @override
  void initState() {
    super.initState();
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100.0);
          },
        ),
      );
    _applyUserAgent();
    _initAndLoad();
  }

  Future<void> _applyUserAgent() async {
    await _webCtrl.setUserAgent(
      _desktopUa
          ? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36'
          : 'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    );
  }

  Future<void> _initAndLoad() async {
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
            _statusTip = '自动登录提示：${e.toString().replaceFirst('Exception: ', '')}';
          });
        }
      }
    }
    if (!mounted) return;
    setState(() => _preparingSession = false);
    await _loadSelectedEntry();
  }

  Future<void> _loadSelectedEntry() async {
    final target = switch (_tabIdx) {
      0 => _zzxkUrl,
      1 => _kcyxUrl,
      _ => FjutSyncEngine.jwHomeUrl,
    };
    await _webCtrl.loadRequest(Uri.parse(target));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('学校选课系统'),
        actions: [
          IconButton(
            tooltip: _desktopUa ? '切换为手机视图' : '切换为电脑宽屏视图（推荐选课用）',
            onPressed: () async {
              setState(() => _desktopUa = !_desktopUa);
              await _applyUserAgent();
              await _webCtrl.reload();
            },
            icon: Icon(
              _desktopUa
                  ? Icons.desktop_windows_rounded
                  : Icons.phone_android_rounded,
            ),
          ),
          IconButton(
            tooltip: '后退',
            onPressed: () async {
              if (await _webCtrl.canGoBack()) {
                await _webCtrl.goBack();
              }
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          ),
          IconButton(
            tooltip: '刷新页面',
            onPressed: () => _webCtrl.reload(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Row(
                  children: [
                    _EntryChip(
                      label: '自主选课',
                      selected: _tabIdx == 0,
                      onTap: () {
                        setState(() => _tabIdx = 0);
                        _loadSelectedEntry();
                      },
                    ),
                    const SizedBox(width: 8),
                    _EntryChip(
                      label: '课程预选',
                      selected: _tabIdx == 1,
                      onTap: () {
                        setState(() => _tabIdx = 1);
                        _loadSelectedEntry();
                      },
                    ),
                    const SizedBox(width: 8),
                    _EntryChip(
                      label: '教务完整主页',
                      selected: _tabIdx == 2,
                      onTap: () {
                        setState(() => _tabIdx = 2);
                        _loadSelectedEntry();
                      },
                    ),
                  ],
                ),
              ),
              if (_progress < 1.0 && !_preparingSession)
                LinearProgressIndicator(value: _progress, minHeight: 2)
              else
                const SizedBox(height: 2),
            ],
          ),
        ),
      ),
      body: _preparingSession
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 14),
                  Text(
                    _statusTip,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : WebViewWidget(controller: _webCtrl),
    );
  }
}

class _EntryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _EntryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5.5),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
