import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/fjut_sync_engine.dart';
import '../state/app_controller.dart';

/// 教学执行计划查看页（自动复用 WebVPN 登录态直达正方教学执行计划，提前预览下学期与各学年培养课程）
class AcademicPlanScreen extends StatefulWidget {
  final AppController controller;

  const AcademicPlanScreen({super.key, required this.controller});

  @override
  State<AcademicPlanScreen> createState() => _AcademicPlanScreenState();
}

class _AcademicPlanScreenState extends State<AcademicPlanScreen> {
  late final WebViewController _webCtrl;
  bool _preparingSession = true;
  String _statusTip = '正在准备学校 WebVPN 登录态...';
  double _progress = 0;
  bool _desktopUa = true;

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
            _statusTip =
                '自动登录提示：${e.toString().replaceFirst('Exception: ', '')}';
          });
        }
      }
    }
    if (!mounted) return;
    setState(() => _preparingSession = false);
    await _webCtrl.loadRequest(Uri.parse(FjutSyncEngine.academicPlanUrl));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('教学执行计划'),
        actions: [
          IconButton(
            tooltip: _desktopUa ? '切换为手机视图' : '切换为电脑宽屏视图（推荐查看表格）',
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
      ),
      body: _preparingSession
          ? Center(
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
            )
          : Column(
              children: [
                if (_progress > 0 && _progress < 1)
                  LinearProgressIndicator(value: _progress, minHeight: 2.5),
                Expanded(child: WebViewWidget(controller: _webCtrl)),
              ],
            ),
    );
  }
}
