import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../state/app_controller.dart';

/// 教学评价一键填好评辅助页
/// 完整覆盖福建理工大学实际使用的两处评教系统：
/// 1. 质量办「智慧评价管理系统」(zhpj-443.webvpn.fjut.edu.cn)
/// 2. 正方教务「课程问卷调查」(N403050) 与「问卷调查」(N402505)
/// 点击悬浮“一键填好评”会自动勾选各题好评选项（支持防全部雷同微调）并填入正面评语，保留最终手动点击提交。
class EvaluationHelperScreen extends StatefulWidget {
  final AppController controller;

  const EvaluationHelperScreen({super.key, required this.controller});

  @override
  State<EvaluationHelperScreen> createState() => _EvaluationHelperScreenState();
}

class _EvaluationHelperScreenState extends State<EvaluationHelperScreen> {
  static const String _zhpjEntryUrl =
      'https://zhpj-443.webvpn.fjut.edu.cn/mobDdXkAction?action=xspjlist&key=1';
  static const String _zhpjLoginNavUrl =
      'https://zhpj-443.webvpn.fjut.edu.cn/login_fjut.html';
  static const String _jwCourseSurveyUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/kcwjdcgl/kcwjdc_cxKcwjdcglIndex.html?doType=details&gnmkdm=N403050&layout=default';

  late final WebViewController _webCtrl;
  bool _preparing = true;
  double _progress = 0;
  int _tabIdx = 0;

  @override
  void initState() {
    super.initState();
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..addJavaScriptChannel(
        'EvalToast',
        onMessageReceived: (msg) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg.message)),
            );
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100.0);
          },
          onPageFinished: _handleAutoSsoOnZhpj,
        ),
      );
    _prepareAndOpen();
  }

  Future<void> _prepareAndOpen() async {
    if (widget.controller.hasCredentials &&
        !widget.controller.syncEngine.isLoggedIntoJw) {
      try {
        await widget.controller.syncEngine.ensureLoggedIn(
          username: widget.controller.username,
          password: widget.controller.password,
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _preparing = false);
    await _loadTab();
  }

  Future<void> _loadTab() async {
    final target = switch (_tabIdx) {
      0 => _zhpjEntryUrl,
      1 => _zhpjLoginNavUrl,
      _ => _jwCourseSurveyUrl,
    };
    await _webCtrl.loadRequest(Uri.parse(target));
  }

  /// 若打开 zhpj 时停在统一认证分角色导航页，自动帮忙点“教师/学生日常评价”入口利用已有 CAS Cookie 免输密码进入
  Future<void> _handleAutoSsoOnZhpj(String url) async {
    if (url.contains('zhpj-443.webvpn.fjut.edu.cn/login_fjut.html') &&
        _tabIdx == 0) {
      await _webCtrl.runJavaScript('''
        (function() {
          var links = Array.from(document.querySelectorAll('a'));
          var target = links.find(function(a) {
            return (a.innerText || '').indexOf('学生') >= 0 || (a.href || '').indexOf('cas') >= 0 || (a.href || '').indexOf('auth') >= 0;
          });
          if (target) target.click();
        })();
      ''');
    }
  }

  /// 执行一键自动填写好评（兼容 MUI H5 问卷、单选组、下拉框、五角星评分及正方 V9 评教表单；只填不提交）
  Future<void> _autoFillGoodReview({required bool antiAllSame}) async {
    final antiFlag = antiAllSame ? 'true' : 'false';
    await _webCtrl.runJavaScript('''
      (function() {
        var filledCount = 0;

        // 1. 按 name 分组处理所有 radio 单选框（默认选每组第1个最高分/非常满意；开启防雷同时最后一组选第2项良好）
        var radios = Array.from(document.querySelectorAll('input[type="radio"]:not([disabled])'));
        var groups = {};
        var groupNames = [];
        radios.forEach(function(r) {
          var key = r.name || r.getAttribute('data-pjzbxm_id') || ('g_' + filledCount);
          if (!groups[key]) {
            groups[key] = [];
            groupNames.push(key);
          }
          groups[key].push(r);
        });

        groupNames.forEach(function(gName, idx) {
          var opts = groups[gName];
          if (!opts || opts.length === 0) return;
          // 寻找带有“非常满意/优秀/完全同意/A/95/100”语义的选项，否则默认第一项
          var bestIdx = 0;
          opts.forEach(function(opt, i) {
            var labelText = (opt.parentElement ? opt.parentElement.innerText : '') + ' ' + (opt.title || '');
            if (/非常满意|完全符合|优秀|很好|非常同意/.test(labelText)) {
              bestIdx = i;
            }
          });
          if ($antiFlag && groupNames.length >= 3 && idx === groupNames.length - 1 && opts.length >= 2) {
            bestIdx = Math.min(bestIdx + 1, opts.length - 1);
          }
          var chosen = opts[bestIdx];
          chosen.checked = true;
          chosen.click();
          chosen.dispatchEvent(new Event('change', {bubbles: true}));
          filledCount++;
        });

        // 2. 处理下拉评分框 select
        var selects = Array.from(document.querySelectorAll('select.select-pjf, .mui-content select'));
        selects.forEach(function(sel, idx) {
          if (sel.options && sel.options.length > 1) {
            sel.selectedIndex = ($antiFlag && idx === selects.length - 1 && sel.options.length > 2) ? 2 : 1;
            sel.dispatchEvent(new Event('change', {bubbles: true}));
            filledCount++;
          }
        });

        // 3. 处理 MUI 星级评价图标 (.mui-icon-star)
        var starContainers = Array.from(document.querySelectorAll('.icons, .star-box, .mui-inline'));
        starContainers.forEach(function(box) {
          var stars = box.querySelectorAll('.mui-icon-star, .mui-icon-star-filled, i[data-index]');
          if (stars.length >= 5) {
            stars[stars.length - 1].click();
            filledCount++;
          }
        });

        // 4. 自动填写主观评语输入框 textarea / 打分数字框
        var textareas = Array.from(document.querySelectorAll('textarea:not([readonly]):not([disabled])'));
        textareas.forEach(function(ta) {
          if (!ta.value || ta.value.trim().length === 0) {
            ta.value = '老师备课认真充分，讲解清晰透彻，注重理论与工程实际结合，课堂氛围融洽，收获很大！';
            ta.dispatchEvent(new Event('input', {bubbles: true}));
            ta.dispatchEvent(new Event('change', {bubbles: true}));
            filledCount++;
          }
        });

        if (filledCount > 0) {
          EvalToast.postMessage('已自动填好 ' + filledCount + ' 项好评与评语！请核对无误后手动点击页面上的提交按钮~');
        } else {
          EvalToast.postMessage('当前页面未检测到待填题目，请先点进具体一门待评课程的问卷详情页再点此按钮哦~');
        }
      })();
    ''');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('评教一键好评辅助'),
        actions: [
          IconButton(
            tooltip: '后退',
            onPressed: () async {
              if (await _webCtrl.canGoBack()) await _webCtrl.goBack();
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          ),
          IconButton(
            tooltip: '刷新',
            onPressed: () => _webCtrl.reload(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(42),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Row(
                  children: [
                    _SourceChip(
                      label: '智慧评教 (zhpj)',
                      selected: _tabIdx == 0,
                      onTap: () {
                        setState(() => _tabIdx = 0);
                        _loadTab();
                      },
                    ),
                    const SizedBox(width: 8),
                    _SourceChip(
                      label: '评教登录导航',
                      selected: _tabIdx == 1,
                      onTap: () {
                        setState(() => _tabIdx = 1);
                        _loadTab();
                      },
                    ),
                    const SizedBox(width: 8),
                    _SourceChip(
                      label: '教务课程问卷',
                      selected: _tabIdx == 2,
                      onTap: () {
                        setState(() => _tabIdx = 2);
                        _loadTab();
                      },
                    ),
                  ],
                ),
              ),
              if (_progress < 1.0 && !_preparing)
                LinearProgressIndicator(value: _progress, minHeight: 2)
              else
                const SizedBox(height: 2),
            ],
          ),
        ),
      ),
      body: _preparing
          ? const Center(child: CircularProgressIndicator())
          : WebViewWidget(controller: _webCtrl),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _autoFillGoodReview(antiAllSame: true),
        icon: const Icon(Icons.auto_fix_high_rounded),
        label: const Text(
          '一键填好评',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SourceChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
