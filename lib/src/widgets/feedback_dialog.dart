import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../state/app_controller.dart';

/// App 内置建议反馈对话框（对外仅显示此提交框，每人每 3 天限发 1 条；完整留言板网页仅对站长本机开放）
Future<void> showFeedbackSubmitDialog(
  BuildContext context,
  AppController controller,
) async {
  final scheme = Theme.of(context).colorScheme;
  final textCtrl = TextEditingController();
  bool submitting = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> submit() async {
            final content = textCtrl.text.trim();
            if (content.length < 2) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('请至少写几个字的具体建议或问题哦~')),
              );
              return;
            }
            final sid = controller.profile.studentId.isNotEmpty
                ? controller.profile.studentId
                : controller.username;
            if (sid.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('请先登录学号后再提交建议哦')),
              );
              return;
            }

            setDialogState(() => submitting = true);
            try {
              final endpoint = await _resolveFeedbackServerUrl(controller);
              final studentHash = sha256
                  .convert(utf8.encode('fjut_bxsk_v1_$sid'))
                  .toString();

              // 从学号（如 325xxxxxxx -> 2025）或班级名提取年级
              String grade = '未知';
              if (sid.length >= 3 && RegExp(r'^\d{3}').hasMatch(sid)) {
                grade = '20${sid.substring(1, 3)}';
              } else {
                final m = RegExp(r'(\d{2})\d{2}$')
                    .firstMatch(controller.profile.className);
                if (m != null) grade = '20${m.group(1)}';
              }

              final resp = await http
                  .post(
                    Uri.parse('$endpoint/api/feedback'),
                    headers: {'Content-Type': 'application/json; charset=utf-8'},
                    body: jsonEncode({
                      'studentHash': studentHash,
                      'name': controller.profile.name.isNotEmpty
                          ? controller.profile.name
                          : sid,
                      'grade': grade,
                      'major': controller.profile.major.isNotEmpty
                          ? controller.profile.major
                          : '未知专业',
                      'className': controller.profile.className.isNotEmpty
                          ? controller.profile.className
                          : '未知班级',
                      'content': content,
                    }),
                  )
                  .timeout(const Duration(seconds: 12));

              final resMap =
                  jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
              final msg = (resMap['message'] ?? '已提交').toString();
              if (ctx.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(msg)),
                );
                if (resp.statusCode == 200 && resMap['ok'] == true) {
                  Navigator.of(ctx).pop();
                }
              }
            } catch (_) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('站长本地主机当前正在休息或网络繁忙，请稍后再试~'),
                  ),
                );
              }
            } finally {
              if (ctx.mounted) setDialogState(() => submitting = false);
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Row(
              children: [
                Icon(Icons.rate_review_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '建议与问题反馈',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '遇到 Bug 或有想要的新功能都可以留言给开发者（为防刷屏，每人每 3 天限提交 1 条）：',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    enabled: !submitting,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      hintText: '请描述您的建议、机型或遇到的问题细节...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('取消'),
              ),
              FilledButton.icon(
                onPressed: submitting ? null : submit,
                icon: submitting
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 16),
                label: Text(submitting ? '正在发送...' : '提交反馈'),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<String> _resolveFeedbackServerUrl(AppController controller) async {
  const defaultTunnel =
      'https://thinkpad-thus-increased-scholars.trycloudflare.com';
  const configUrls = [
    'https://ghfast.top/https://raw.githubusercontent.com/YXuanLiu/buxiangshangke/main/server_endpoint.json',
    'https://raw.githubusercontent.com/YXuanLiu/buxiangshangke/main/server_endpoint.json',
  ];
  for (final u in configUrls) {
    try {
      final r = await http.get(Uri.parse(u)).timeout(const Duration(seconds: 4));
      if (r.statusCode == 200) {
        final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final url = (m['tunnelUrl'] ?? '').toString().trim();
        if (url.startsWith('https://')) {
          return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
        }
      }
    } catch (_) {}
  }
  return defaultTunnel;
}
