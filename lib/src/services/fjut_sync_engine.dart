import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/models.dart';

class SyncPayload {
  final StudentProfile profile;
  final List<CourseItem> courses;
  final List<PracticeCourse> practiceCourses;
  final List<PeriodTime> periods;
  final List<ExamItem> exams;
  final List<GradeItem> grades;
  final SchoolCalendarCache? schoolCalendar;

  const SyncPayload({
    required this.profile,
    required this.courses,
    required this.practiceCourses,
    required this.periods,
    required this.exams,
    required this.grades,
    this.schoolCalendar,
  });
}

class ManualVerificationRequiredException implements Exception {
  final String message;
  const ManualVerificationRequiredException(this.message);
  @override
  String toString() => message;
}

/// 福建理工大学 WebVPN + 统一身份认证 CAS + 正方 V9 自动登录与数据抓取引擎
/// 挂载一个 1x1 隐藏 WebView 实例，自动完成双层登录并在同源会话下请求全部 JSON 接口，
/// 同时与“选课系统 WebView”天然共享全部登录态 Cookie。
class FjutSyncEngine {
  static const String jwWebOrigin = 'https://jwxt-443.webvpn.fjut.edu.cn';
  static const String jwSsoEntryUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/sso/jziotlogin';
  static const String jwHomeUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/xtgl/index_initMenu.html?jsdm=xs';
  static const String courseSelectUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/xsxk/zzxkyzb_cxZzxkYzbIndex.html?gnmkdm=N253512&layout=default';
  static const String academicPlanUrl =
      'https://jwxt-443.webvpn.fjut.edu.cn/jwglxt/jxzxjhgl/jxzxjhck_cxJxzxjhckIndex.html?gnmkdm=N153540&layout=default';

  late final WebViewController webController;
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  Completer<void>? _loginCompleter;
  String _pendingUsername = '';
  String _pendingPassword = '';
  int _webvpnSubmitCount = 0;
  int _casSubmitCount = 0;
  int _reqCounter = 0;
  bool _isLoggedIntoJw = false;
  void Function(String stepStatus)? onStatusUpdate;

  bool get isLoggedIntoJw => _isLoggedIntoJw;

  FjutSyncEngine() {
    webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
      )
      ..addJavaScriptChannel(
        'FjutBridge',
        onMessageReceived: _handleBridgeMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: _handlePageFinished,
          onWebResourceError: (err) {
            if (err.isForMainFrame == true &&
                _loginCompleter != null &&
                !_loginCompleter!.isCompleted) {
              _loginCompleter!.completeError(
                Exception('网络连接异常：${err.description}'),
              );
            }
          },
        ),
      );
  }

  void _handleBridgeMessage(JavaScriptMessage msg) {
    try {
      final data = jsonDecode(msg.message) as Map<String, dynamic>;
      final type = data['type']?.toString();
      if (type == 'auth_event') {
        final event = data['event']?.toString() ?? '';
        final detail = data['detail']?.toString() ?? '';
        if (event == 'captcha_required') {
          _failLogin(ManualVerificationRequiredException(detail));
        } else if (event == 'auth_error') {
          _failLogin(Exception(detail));
        }
        return;
      }

      final reqId = data['reqId']?.toString();
      if (reqId != null && _pendingRequests.containsKey(reqId)) {
        final completer = _pendingRequests.remove(reqId)!;
        if (!completer.isCompleted) {
          completer.complete(data);
        }
      }
    } catch (e) {
      debugPrint('FjutBridge parse error: $e');
    }
  }

  void _failLogin(Object error) {
    final c = _loginCompleter;
    if (c != null && !c.isCompleted) {
      c.completeError(error);
    }
  }

  Future<void> _handlePageFinished(String url) async {
    final completer = _loginCompleter;
    if (completer == null || completer.isCompleted) {
      if (url.contains('jwxt-443.webvpn.fjut.edu.cn/jwglxt/')) {
        _isLoggedIntoJw = true;
      }
      return;
    }

    // 1. 已进入教务系统主界面 -> 双重认证圆满完成
    if (url.contains('jwxt-443.webvpn.fjut.edu.cn/jwglxt/') &&
        !url.contains('login_slogin')) {
      _isLoggedIntoJw = true;
      onStatusUpdate?.call('已进入教务系统，正在同步数据...');
      completer.complete();
      return;
    }

    // 2. 第一层：WebVPN 登录页 (https://webvpn.fjut.edu.cn/users/sign_in)
    if (url.contains('webvpn.fjut.edu.cn/users/sign_in')) {
      if (_webvpnSubmitCount >= 1) {
        _failLogin(Exception('WebVPN 登录失败，请检查学号或密码是否正确'));
        return;
      }
      _webvpnSubmitCount++;
      onStatusUpdate?.call('正在登录福建理工大学 WebVPN...');
      final uJson = jsonEncode(_pendingUsername);
      final pJson = jsonEncode(_pendingPassword);
      await webController.runJavaScript('''
        (function() {
          var u = document.querySelector('#user_login') || document.querySelector('input[name="user[login]"]');
          var p = document.querySelector('#user_password') || document.querySelector('input[name="user[password]"]');
          if (!u || !p) {
            FjutBridge.postMessage(JSON.stringify({type:'auth_event', event:'auth_error', detail:'未找到 WebVPN 登录输入框'}));
            return;
          }
          var remember = document.querySelector('#user_remember_me') || document.querySelector('input[name="user[remember_me]"]');
          if (remember && remember.type === 'checkbox') remember.checked = true;
          u.value = $uJson;
          p.value = $pJson;
          u.dispatchEvent(new Event('input', {bubbles:true}));
          p.dispatchEvent(new Event('input', {bubbles:true}));
          var btn = document.querySelector('input[name="commit"]') || document.querySelector('button[type="submit"]');
          if (btn) { btn.click(); } else if (u.form) { u.form.submit(); }
        })();
      ''');
      return;
    }

    // 3. 登录 WebVPN 后若跳到了 WebVPN 门户首页，主动前往教务 SSO 入口
    if (Uri.tryParse(url)?.host == 'webvpn.fjut.edu.cn' &&
        !url.contains('/users/sign_in')) {
      onStatusUpdate?.call('WebVPN 已连通，正在跳转统一身份认证...');
      await webController.loadRequest(Uri.parse(jwSsoEntryUrl));
      return;
    }

    // 4. 第二层：金智统一身份认证 CAS (nids-443.webvpn.fjut.edu.cn/authserver/login)
    if (url.contains('nids-443.webvpn.fjut.edu.cn/authserver/login')) {
      if (_casSubmitCount >= 1) {
        await webController.runJavaScript('''
          (function() {
            var errEl = document.querySelector('#showErrorTip') || document.querySelector('#msg') || document.querySelector('.auth_error');
            var msg = errEl && errEl.innerText.trim() ? errEl.innerText.trim() : '统一身份认证未通过，请确认密码是否正确';
            FjutBridge.postMessage(JSON.stringify({type:'auth_event', event:'auth_error', detail: msg}));
          })();
        ''');
        return;
      }
      _casSubmitCount++;
      onStatusUpdate?.call('正在通过统一身份认证 (CAS)...');
      final uJson = jsonEncode(_pendingUsername);
      final pJson = jsonEncode(_pendingPassword);
      await webController.runJavaScript('''
        (function() {
          var cap = document.querySelector('#captchaImg');
          if (cap && cap.offsetParent !== null && cap.clientWidth > 10) {
            FjutBridge.postMessage(JSON.stringify({type:'auth_event', event:'captcha_required', detail:'统一认证需要输入图形验证码，已为您打开手动验证窗口'}));
            return;
          }
          var u = document.querySelector('#username') || document.querySelector('input[name="username"]');
          var p = document.querySelector('#password') || document.querySelector('input[name="passwordText"]');
          if (!u || !p) {
            FjutBridge.postMessage(JSON.stringify({type:'auth_event', event:'auth_error', detail:'未找到统一身份认证输入框'}));
            return;
          }
          u.value = $uJson;
          p.value = $pJson;
          u.dispatchEvent(new Event('input', {bubbles:true}));
          u.dispatchEvent(new Event('change', {bubbles:true}));
          p.dispatchEvent(new Event('input', {bubbles:true}));
          p.dispatchEvent(new Event('change', {bubbles:true}));
          p.dispatchEvent(new Event('blur', {bubbles:true}));
          setTimeout(function() {
            var btn = document.querySelector('#login_submit') || document.querySelector('a.login-btn') || document.querySelector('button[type="submit"]');
            if (btn) {
              btn.click();
            } else {
              var form = document.querySelector('#pwdFromId') || u.form;
              if (form) form.submit();
            }
          }, 180);
        })();
      ''');
      return;
    }
  }

  /// 执行自动登录（带 35 秒超时保护）
  Future<void> ensureLoggedIn({
    required String username,
    required String password,
    bool forceRelogin = false,
  }) async {
    if (_isLoggedIntoJw && !forceRelogin) {
      // 快速探测当前会话是否依然有效
      final probe = await _postRaw(
        '/jwglxt/xtgl/index_cxAreaOne.html?localeKey=zh_CN&gnmkdm=index',
        '',
      );
      final body = (probe['body'] ?? '').toString();
      final respUrl = (probe['url'] ?? '').toString();
      if (probe['ok'] == true &&
          !respUrl.contains('sign_in') &&
          !respUrl.contains('authserver/login') &&
          body.contains('dqzc')) {
        return;
      }
      _isLoggedIntoJw = false;
    }

    _pendingUsername = username.trim();
    _pendingPassword = password;
    _webvpnSubmitCount = 0;
    _casSubmitCount = 0;

    final completer = Completer<void>();
    _loginCompleter = completer;
    onStatusUpdate?.call('正在连接福建理工大学 WebVPN...');
    await webController.loadRequest(Uri.parse(jwSsoEntryUrl));

    await completer.future.timeout(
      const Duration(seconds: 38),
      onTimeout: () => throw TimeoutException('登录超时，请检查网络连接后再试'),
    );
  }

  /// 当用户在可见手动登录页完成登录时标记为已登录，并将后台 WebView 同步到教务主页
  Future<void> markManualLoginSuccess() async {
    _isLoggedIntoJw = true;
    final completer = Completer<void>();
    _loginCompleter = completer;
    await webController.loadRequest(Uri.parse(jwHomeUrl));
    try {
      await completer.future.timeout(const Duration(seconds: 15));
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _postRaw(String path, String formBody) async {
    final reqId = 'r_${++_reqCounter}_${DateTime.now().millisecondsSinceEpoch}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[reqId] = completer;

    final pathJson = jsonEncode(path);
    final bodyJson = jsonEncode(formBody);
    final idJson = jsonEncode(reqId);

    await webController.runJavaScript('''
      (async function() {
        try {
          const resp = await fetch($pathJson, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
              'X-Requested-With': 'XMLHttpRequest'
            },
            body: $bodyJson,
            credentials: 'include'
          });
          const text = await resp.text();
          FjutBridge.postMessage(JSON.stringify({
            reqId: $idJson,
            ok: resp.ok,
            status: resp.status,
            url: resp.url,
            body: text
          }));
        } catch (err) {
          FjutBridge.postMessage(JSON.stringify({
            reqId: $idJson,
            ok: false,
            error: String(err)
          }));
        }
      })();
    ''');

    return completer.future.timeout(
      const Duration(seconds: 22),
      onTimeout: () {
        _pendingRequests.remove(reqId);
        return {'ok': false, 'error': '请求教务接口超时'};
      },
    );
  }

  /// 一键全量同步：校历周次 + 个人课表 + 实践/网课 + 11节作息表 + 全学期考试 + 全学期成绩
  Future<SyncPayload> syncAll({
    required String username,
    required String password,
    String? overrideXnm,
    String? overrideXqm,
  }) async {
    await ensureLoggedIn(username: username, password: password);

    onStatusUpdate?.call('正在读取校历与当前教学周...');
    final areaOneResp = await _postRaw(
      '/jwglxt/xtgl/index_cxAreaOne.html?localeKey=zh_CN&gnmkdm=index',
      '',
    );
    final areaSixResp = await _postRaw(
      '/jwglxt/xtgl/index_cxAreaSix.html?localeKey=zh_CN&gnmkdm=index',
      '',
    );

    final areaOneHtml = (areaOneResp['body'] ?? '').toString();
    final areaSixHtml = (areaSixResp['body'] ?? '').toString();

    // 提取默认学年 xnm、学期 xqm、当前周 dqzc
    String detectedXnm = _extractInputVal(areaOneHtml, 'xnm') ??
        _guessCurrentXnm(DateTime.now());
    String detectedXqm = _extractInputVal(areaOneHtml, 'xqm') ??
        _guessCurrentXqm(DateTime.now());
    final dqzc = int.tryParse(_extractInputVal(areaOneHtml, 'dqzc') ?? '');

    // 提取学期起止日期，例如 "2026-09-07至2027-01-17"
    DateTime semesterStart = DateTime(2026, 9, 7);
    DateTime? semesterEnd;
    String semesterRangeText = '';
    int totalWeeks = 19;
    final rangeMatch = RegExp(
      r'(\d{4}-\d{2}-\d{2})\s*至\s*(\d{4}-\d{2}-\d{2})',
    ).firstMatch(areaSixHtml);
    if (rangeMatch != null) {
      final startDt = DateTime.tryParse(rangeMatch.group(1)!);
      final endDt = DateTime.tryParse(rangeMatch.group(2)!);
      semesterRangeText = '${rangeMatch.group(1)} 至 ${rangeMatch.group(2)}';
      semesterEnd = endDt;
      if (startDt != null) {
        // 对齐到周一
        semesterStart = startDt.subtract(Duration(days: startDt.weekday - 1));
        if (endDt != null && endDt.isAfter(semesterStart)) {
          totalWeeks =
              ((endDt.difference(semesterStart).inDays + 1) / 7).ceil().clamp(
                    16,
                    25,
                  );
        }
      }
    } else if (dqzc != null && dqzc >= 1) {
      final now = DateTime.now();
      final thisMonday = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: now.weekday - 1));
      semesterStart = thisMonday.subtract(Duration(days: (dqzc - 1) * 7));
    }
    semesterEnd ??= semesterStart.add(Duration(days: totalWeeks * 7 - 1));

    final targetXnm = overrideXnm ?? detectedXnm;
    final targetXqm = overrideXqm ?? detectedXqm;

    // 尝试解析教务首页置顶校历通知（失败不阻塞主同步流程）
    SchoolCalendarCache? schoolCalendar;
    try {
      final areaTwoResp = await _postRaw(
        '/jwglxt/xtgl/index_cxAreaTwo.html?localeKey=zh_CN&gnmkdm=index',
        '',
      );
      final areaTwoHtml = (areaTwoResp['body'] ?? '').toString();
      schoolCalendar = _parseSchoolCalendar(
        areaTwoHtml: areaTwoHtml,
        semesterRangeText: semesterRangeText,
        semesterEndDate: semesterEnd,
        fallbackXnm: targetXnm,
      );
    } catch (_) {
      schoolCalendar = SchoolCalendarCache(
        title: _fallbackCalendarTitle(targetXnm),
        noticeUrl: '',
        publishDate: '',
        semesterRangeText: semesterRangeText,
        semesterEndDate: semesterEnd,
        syncedAt: DateTime.now(),
      );
    }

    // 1. 拉取个人课表与实践课
    onStatusUpdate?.call('正在获取个人课程表...');
    final kbResp = await _postRaw(
      '/jwglxt/kbcx/xskbcx_cxXsgrkb.html?gnmkdm=N2151',
      'xnm=$targetXnm&xqm=$targetXqm&kzlx=ck',
    );
    final kbJson = _tryDecodeMap(kbResp['body']);
    if (kbJson == null) {
      // 会话可能刚好过期，重登一次重试
      await ensureLoggedIn(
        username: username,
        password: password,
        forceRelogin: true,
      );
      final retryKb = await _postRaw(
        '/jwglxt/kbcx/xskbcx_cxXsgrkb.html?gnmkdm=N2151',
        'xnm=$targetXnm&xqm=$targetXqm&kzlx=ck',
      );
      final retryMap = _tryDecodeMap(retryKb['body']);
      if (retryMap == null) {
        throw Exception('解析课表数据失败，请稍后重试');
      }
      return _finishSyncWithKbMap(
        kbMap: retryMap,
        targetXnm: targetXnm,
        targetXqm: targetXqm,
        semesterStart: semesterStart,
        totalWeeks: totalWeeks,
        fallbackUsername: username,
        schoolCalendar: schoolCalendar,
      );
    }

    return _finishSyncWithKbMap(
      kbMap: kbJson,
      targetXnm: targetXnm,
      targetXqm: targetXqm,
      semesterStart: semesterStart,
      totalWeeks: totalWeeks,
      fallbackUsername: username,
      schoolCalendar: schoolCalendar,
    );
  }

  Future<SyncPayload> _finishSyncWithKbMap({
    required Map<String, dynamic> kbMap,
    required String targetXnm,
    required String targetXqm,
    required DateTime semesterStart,
    required int totalWeeks,
    required String fallbackUsername,
    SchoolCalendarCache? schoolCalendar,
  }) async {
    final xsxx = kbMap['xsxx'] is Map<String, dynamic>
        ? kbMap['xsxx'] as Map<String, dynamic>
        : <String, dynamic>{};

    final rawKbList = kbMap['kbList'] is List
        ? kbMap['kbList'] as List<dynamic>
        : const [];
    final courses = rawKbList
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => CourseItem.fromJwJson(
            item,
            fallbackXnm: targetXnm,
            fallbackXqm: targetXqm,
          ),
        )
        .toList();

    final rawSjkList = kbMap['sjkList'] is List
        ? kbMap['sjkList'] as List<dynamic>
        : const [];
    final practiceCourses = rawSjkList
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => PracticeCourse.fromJwJson(
            item,
            fallbackXnm: targetXnm,
            fallbackXqm: targetXqm,
          ),
        )
        .toList();

    // 2. 拉取作息时间（11 节课起止时间）
    onStatusUpdate?.call('正在同步校区作息时间表...');
    final rsdResp = await _postRaw(
      '/jwglxt/jzgl/skxxMobile_cxRsdjc.html?gnmkdm=N2154',
      'xnm=$targetXnm&xqm=$targetXqm&xqh_id=1',
    );
    List<PeriodTime> periods = PeriodTime.fjutDefaults;
    final rsdList = _tryDecodeList(rsdResp['body']);
    if (rsdList != null && rsdList.isNotEmpty) {
      final parsed = rsdList
          .whereType<Map<String, dynamic>>()
          .map(PeriodTime.fromJwJson)
          .toList()
        ..sort((a, b) => a.period.compareTo(b.period));
      if (parsed.isNotEmpty) periods = parsed;
    }

    // 3. 拉取全部考试安排
    onStatusUpdate?.call('正在查询考试安排...');
    final examResp = await _postRaw(
      '/jwglxt/kwgl/kscx_cxXsksxxIndex.html?doType=query&gnmkdm=N358105',
      'xnm=&xqm=&ksmcdmb_id=&kch=&kc=&ksrq=&kkbm_id=&ksmc=&queryModel.showCount=500&queryModel.currentPage=1',
    );
    final examMap = _tryDecodeMap(examResp['body']);
    final examItems = (examMap?['items'] is List)
        ? (examMap!['items'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(ExamItem.fromJwJson)
            .toList()
        : <ExamItem>[];

    // 4. 拉取全部学期成绩
    onStatusUpdate?.call('正在同步历年成绩与绩点...');
    final gradeResp = await _postRaw(
      '/jwglxt/cjcx/cjcx_cxXsgrcj.html?doType=query&gnmkdm=N305005',
      'xnm=&xqm=&queryModel.showCount=500&queryModel.currentPage=1&queryModel.sortName=&queryModel.sortOrder=asc&time=0',
    );
    final gradeMap = _tryDecodeMap(gradeResp['body']);
    final gradeItems = (gradeMap?['items'] is List)
        ? (gradeMap!['items'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(GradeItem.fromJwJson)
            .toList()
        : <GradeItem>[];

    final profile = StudentProfile(
      studentId: (xsxx['XH'] ?? fallbackUsername).toString(),
      name: (xsxx['XM'] ?? '').toString(),
      className: (xsxx['BJMC'] ?? '').toString(),
      major: (xsxx['ZYMC'] ??
              (gradeItems.isNotEmpty ? '给排水科学与工程' : ''))
          .toString(),
      currentXnm: targetXnm,
      currentXqm: targetXqm,
      semesterStartMonday: semesterStart,
      totalWeeks: totalWeeks,
      lastSyncTime: DateTime.now(),
    );

    return SyncPayload(
      profile: profile,
      courses: courses,
      practiceCourses: practiceCourses,
      periods: periods,
      exams: examItems,
      grades: gradeItems,
      schoolCalendar: schoolCalendar,
    );
  }

  /// 单独刷新最新校历通知与本学期起止时间（每年自动跟随学校教务首页更新）
  Future<SchoolCalendarCache> refreshSchoolCalendarOnly({
    required String username,
    required String password,
    String? fallbackXnm,
  }) async {
    await ensureLoggedIn(username: username, password: password);
    final areaSixResp = await _postRaw(
      '/jwglxt/xtgl/index_cxAreaSix.html?localeKey=zh_CN&gnmkdm=index',
      '',
    );
    final areaTwoResp = await _postRaw(
      '/jwglxt/xtgl/index_cxAreaTwo.html?localeKey=zh_CN&gnmkdm=index',
      '',
    );
    final areaSixHtml = (areaSixResp['body'] ?? '').toString();
    final areaTwoHtml = (areaTwoResp['body'] ?? '').toString();

    String semesterRangeText = '';
    DateTime? semesterEnd;
    final rangeMatch = RegExp(
      r'(\d{4}-\d{2}-\d{2})\s*至\s*(\d{4}-\d{2}-\d{2})',
    ).firstMatch(areaSixHtml);
    if (rangeMatch != null) {
      semesterRangeText = '${rangeMatch.group(1)} 至 ${rangeMatch.group(2)}';
      semesterEnd = DateTime.tryParse(rangeMatch.group(2)!);
    }
    return _parseSchoolCalendar(
      areaTwoHtml: areaTwoHtml,
      semesterRangeText: semesterRangeText,
      semesterEndDate: semesterEnd,
      fallbackXnm: fallbackXnm ?? _guessCurrentXnm(DateTime.now()),
    );
  }

  static String _fallbackCalendarTitle(String xnm) {
    final yr = int.tryParse(xnm);
    if (yr != null) return '福建理工大学 $yr～${yr + 1} 学年校历';
    return '福建理工大学学年校历';
  }

  static SchoolCalendarCache _parseSchoolCalendar({
    required String areaTwoHtml,
    required String semesterRangeText,
    required DateTime? semesterEndDate,
    required String fallbackXnm,
  }) {
    String title = _fallbackCalendarTitle(fallbackXnm);
    String noticeUrl = '';
    String publishDate = '';

    // 优先按 <li> / <tr> / <a> 切分，找到包含“校历”的通知项
    final blockReg = RegExp(
      r'<(?:li|tr|a)\b[^>]*>[\s\S]*?</(?:li|tr|a)>',
      caseSensitive: false,
    );
    String? matchedBlock;
    for (final m in blockReg.allMatches(areaTwoHtml)) {
      final raw = m.group(0) ?? '';
      if (raw.contains('校历')) {
        matchedBlock = raw;
        break;
      }
    }

    if (matchedBlock != null) {
      // 1. 提取链接（兼容 href / data-href / onclick 传参 xwbh）
      final directPath = RegExp(
        r'''((?:https?://[^"'\s<>)]+)?(?:/jwglxt/xtgl/)?xwck_ckXw\.html\?[^"'\s<>)]+)''',
        caseSensitive: false,
      ).firstMatch(matchedBlock);
      if (directPath != null) {
        var rawUrl = directPath.group(1)!.replaceAll('&amp;', '&');
        if (rawUrl.startsWith('http')) {
          noticeUrl = rawUrl;
        } else if (rawUrl.startsWith('/')) {
          noticeUrl = '$jwWebOrigin$rawUrl';
        } else {
          noticeUrl = '$jwWebOrigin/jwglxt/xtgl/$rawUrl';
        }
      } else {
        final xwbhMatch = RegExp(
          r'''(?:xwbh\s*[=:]\s*['"]?|ckXw\s*\(\s*['"])([A-Za-z0-9_-]{4,})''',
          caseSensitive: false,
        ).firstMatch(matchedBlock);
        if (xwbhMatch != null) {
          noticeUrl =
              '$jwWebOrigin/jwglxt/xtgl/xwck_ckXw.html?xwbh=${xwbhMatch.group(1)}';
        }
      }

      // 2. 提取发布日期
      final dateMatch = RegExp(r'(\d{4}-\d{2}-\d{2})').firstMatch(matchedBlock);
      if (dateMatch != null) {
        publishDate = dateMatch.group(1)!;
      }

      // 3. 清理 HTML 标签提取可读标题
      var clean = matchedBlock
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll('&nbsp;', ' ')
          .replaceAll('&amp;', '&')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (publishDate.isNotEmpty) {
        clean = clean.replaceAll(publishDate, '').trim();
      }
      clean = clean
          .replaceAll(RegExp(r'【置顶】|【通知】|\[置顶\]|\[通知\]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (clean.contains('校历') && clean.length >= 4) {
        title = clean;
      }
    }

    return SchoolCalendarCache(
      title: title,
      noticeUrl: noticeUrl,
      publishDate: publishDate,
      semesterRangeText: semesterRangeText,
      semesterEndDate: semesterEndDate,
      syncedAt: DateTime.now(),
    );
  }

  /// 单独切换拉取指定学年学期的课表
  Future<(List<CourseItem>, List<PracticeCourse>)> fetchSemesterSchedule({
    required String username,
    required String password,
    required String xnm,
    required String xqm,
  }) async {
    await ensureLoggedIn(username: username, password: password);
    onStatusUpdate?.call('正在获取所选学期课表...');
    final kbResp = await _postRaw(
      '/jwglxt/kbcx/xskbcx_cxXsgrkb.html?gnmkdm=N2151',
      'xnm=$xnm&xqm=$xqm&kzlx=ck',
    );
    final kbMap = _tryDecodeMap(kbResp['body']);
    if (kbMap == null) {
      throw Exception('未能读取该学期课表');
    }
    final courses = (kbMap['kbList'] is List)
        ? (kbMap['kbList'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(
              (item) => CourseItem.fromJwJson(
                item,
                fallbackXnm: xnm,
                fallbackXqm: xqm,
              ),
            )
            .toList()
        : <CourseItem>[];
    final practices = (kbMap['sjkList'] is List)
        ? (kbMap['sjkList'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(
              (item) => PracticeCourse.fromJwJson(
                item,
                fallbackXnm: xnm,
                fallbackXqm: xqm,
              ),
            )
            .toList()
        : <PracticeCourse>[];
    return (courses, practices);
  }

  /// 查询空闲教室（对接正方 V9 `cdjy/cdjy_cxKxcdlb.html?doType=query&gnmkdm=N2155`）
  /// 周次 `zcd` 与节次 `jcd` 使用实测验证的 2^(n-1) 位掩码累加
  Future<List<Map<String, String>>> queryEmptyClassrooms({
    required String username,
    required String password,
    required String xnm,
    required String xqm,
    required String xqhId,
    required String lh,
    required int week,
    required int weekday,
    required List<int> periods,
  }) async {
    await ensureLoggedIn(username: username, password: password);
    final int zcdMask = 1 << (week.clamp(1, 25) - 1);
    int jcdMask = 0;
    for (final p in periods) {
      if (p >= 1 && p <= 12) {
        jcdMask |= (1 << (p - 1));
      }
    }
    if (jcdMask == 0) jcdMask = 3; // 默认 1-2 节

    final ts = DateTime.now().millisecondsSinceEpoch;
    final body =
        'fwzt=cx&xqh_id=$xqhId&xnm=$xnm&xqm=$xqm&cdlb_id=&cdejlb_id=&qszws=&jszws=&cdmc='
        '&lh=${Uri.encodeQueryComponent(lh)}&jyfs=0&zcd=$zcdMask&xqj=$weekday&jcd=$jcdMask'
        '&nd=$ts&_search=false&queryModel.showCount=120&queryModel.currentPage=1'
        '&queryModel.sortName=cdbh&queryModel.sortOrder=asc&time=0';

    final resp = await _postRaw(
      '/jwglxt/cdjy/cdjy_cxKxcdlb.html?doType=query&gnmkdm=N2155',
      body,
    );
    final map = _tryDecodeMap(resp['body']);
    if (map == null || map['items'] is! List) {
      throw Exception('查询空教室失败，请确认账号已登录教务系统');
    }

    return (map['items'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(
          (e) => {
            'name': (e['cdmc'] ?? '').toString().trim(),
            'building': (e['jxlmc'] ?? '').toString().trim(),
            'type': (e['cdlbmc'] ?? '普通教室').toString().trim(),
            'seats': (e['zws'] ?? '').toString().trim(),
            'campus': (e['xqmc'] ?? '').toString().trim(),
          },
        )
        .toList();
  }

  Future<void> logoutCookies() async {
    _isLoggedIntoJw = false;
    await WebViewCookieManager().clearCookies();
  }

  static String? _extractInputVal(String html, String name) {
    final r1 = RegExp(
      'name=["\']$name["\'][^>]*value=["\']([^"\']+)["\']',
      caseSensitive: false,
    ).firstMatch(html);
    if (r1 != null) return r1.group(1);
    final r2 = RegExp(
      'value=["\']([^"\']+)["\'][^>]*name=["\']$name["\']',
      caseSensitive: false,
    ).firstMatch(html);
    return r2?.group(1);
  }

  static String _guessCurrentXnm(DateTime dt) {
    final yr = dt.month >= 8 ? dt.year : dt.year - 1;
    return yr.toString();
  }

  static String _guessCurrentXqm(DateTime dt) {
    return (dt.month >= 8 || dt.month == 1) ? '3' : '12';
  }

  static Map<String, dynamic>? _tryDecodeMap(dynamic raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  static List<dynamic>? _tryDecodeList(dynamic raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is List<dynamic>) return decoded;
    } catch (_) {}
    return null;
  }
}
