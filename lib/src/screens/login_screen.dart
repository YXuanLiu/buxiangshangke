import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/fjut_sync_engine.dart';
import '../state/app_controller.dart';
import '../widgets/dynamic_background.dart';

class LoginScreen extends StatefulWidget {
  final AppController controller;
  final bool isModal;

  const LoginScreen({
    super.key,
    required this.controller,
    this.isModal = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _userCtrl;
  late final TextEditingController _pwdCtrl;
  bool _rememberPwd = true;
  bool _obscurePwd = true;

  @override
  void initState() {
    super.initState();
    _userCtrl = TextEditingController(text: widget.controller.username);
    _pwdCtrl = TextEditingController(text: widget.controller.password);
    _rememberPwd = widget.controller.rememberPassword;
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    final u = _userCtrl.text.trim();
    final p = _pwdCtrl.text;
    if (u.isEmpty || p.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入福建理工大学学号与密码')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    try {
      await widget.controller.loginAndSync(
        username: u,
        password: p,
        rememberPassword: _rememberPwd,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('教务数据同步成功！')),
      );
      if (widget.isModal && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } on ManualVerificationRequiredException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      await _openManualWebLogin(u, p);
    } catch (e) {
      if (!mounted) return;
      final errMsg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errMsg),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _openManualWebLogin(String u, String p) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ManualWebLoginPage(
          initialUsername: u,
          initialPassword: p,
        ),
      ),
    );
    if (ok == true && mounted) {
      await widget.controller.syncEngine.markManualLoginSuccess();
      if (u.isNotEmpty && p.isNotEmpty) {
        await widget.controller.loginAndSync(
          username: u,
          password: p,
          rememberPassword: _rememberPwd,
        );
      }
      if (widget.isModal && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final syncing = widget.controller.isSyncing;
        final cardAlpha = widget.controller.themeSettings.cardOpacity;

        return Scaffold(
          appBar: widget.isModal
              ? AppBar(title: const Text('连接学校 WebVPN'))
              : null,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 福理娘插画头像
                      Container(
                        width: 116,
                        height: 116,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.85),
                            width: 3.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.25),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                          image: const DecorationImage(
                            image: AssetImage('assets/images/fuli_mascot.jpg'),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '不想上课',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '福建理工大学 · WebVPN 教务随身助手',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),

                      GlassCard(
                        opacityOverride: cardAlpha,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _userCtrl,
                              enabled: !syncing,
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: '学号',
                                hintText: '请输入福建理工大学学号',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _pwdCtrl,
                              enabled: !syncing,
                              obscureText: _obscurePwd,
                              onSubmitted: (_) => _submitLogin(),
                              decoration: InputDecoration(
                                labelText: 'WebVPN / 统一认证密码',
                                hintText: '请输入登录密码',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  onPressed: () {
                                    setState(() => _obscurePwd = !_obscurePwd);
                                  },
                                  icon: Icon(
                                    _obscurePwd
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: Checkbox(
                                    value: _rememberPwd,
                                    onChanged: syncing
                                        ? null
                                        : (v) => setState(
                                              () => _rememberPwd = v ?? true,
                                            ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: syncing
                                        ? null
                                        : () => setState(
                                              () =>
                                                  _rememberPwd = !_rememberPwd,
                                            ),
                                    child: Text(
                                      '记住密码（仅本机硬件加密存储，自动重连）',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: syncing ? null : _submitLogin,
                              icon: syncing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded),
                              label: Text(
                                syncing ? '正在自动登录并同步...' : '一键登录并导入课表',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (syncing &&
                                widget.controller.syncMessage.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                widget.controller.syncMessage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: syncing
                                  ? null
                                  : () => _openManualWebLogin(
                                        _userCtrl.text.trim(),
                                        _pwdCtrl.text,
                                      ),
                              icon: const Icon(
                                Icons.language_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                '遇到验证码或特殊认证？手动网页登录',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '账号密码直连学校官方 WebVPN，不经过任何第三方服务器',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 备用可见网页登录窗口（当学校临时开启图形验证码或短信二次校验时兜底）
class ManualWebLoginPage extends StatefulWidget {
  final String initialUsername;
  final String initialPassword;

  const ManualWebLoginPage({
    super.key,
    this.initialUsername = '',
    this.initialPassword = '',
  });

  @override
  State<ManualWebLoginPage> createState() => _ManualWebLoginPageState();
}

class _ManualWebLoginPageState extends State<ManualWebLoginPage> {
  late final WebViewController _ctrl;
  double _progress = 0;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100.0);
          },
          onPageFinished: (url) {
            if (!_popped &&
                url.contains('jwxt-443.webvpn.fjut.edu.cn/jwglxt/') &&
                !url.contains('login_slogin')) {
              _popped = true;
              if (mounted) {
                Navigator.of(context).pop(true);
              }
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(FjutSyncEngine.jwSsoEntryUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('手动登录 WebVPN 教务'),
        actions: [
          IconButton(
            onPressed: () => _ctrl.reload(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: '刷新',
          ),
        ],
        bottom: _progress < 1.0
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2.5),
                child: LinearProgressIndicator(value: _progress),
              )
            : null,
      ),
      body: WebViewWidget(controller: _ctrl),
    );
  }
}
