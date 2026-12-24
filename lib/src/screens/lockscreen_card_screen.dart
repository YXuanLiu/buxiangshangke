import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/dynamic_background.dart';
import '../widgets/glass_modal.dart';

/// 动态锁屏课程卡片设置与 5 态实机预览页
class LockscreenCardScreen extends StatefulWidget {
  final AppController controller;

  const LockscreenCardScreen({super.key, required this.controller});

  @override
  State<LockscreenCardScreen> createState() => _LockscreenCardScreenState();
}

class _LockscreenCardScreenState extends State<LockscreenCardScreen> {
  String _previewState = 'ongoing';

  static const List<(String key, String label)> _previewStates = [
    ('upcoming', '即将上课'),
    ('ongoing', '正在上课'),
    ('ending', '即将下课'),
    ('break', '课间休息'),
    ('day_end', '今日结束'),
  ];

  static const List<int> _leadOptions = [10, 15, 20, 30];

  Future<void> _toggleEnabled(bool value) async {
    final settings = widget.controller.themeSettings;
    if (value) {
      final granted =
          await widget.controller.notifyWidget.requestPermissionIfNeeded();
      if (!granted && mounted) {
        showGlassToast(
          context,
          '请先授予通知权限，才能在锁屏显示课程卡片',
          icon: Icons.notifications_off_outlined,
          actionLabel: '去设置',
          onAction: () =>
              widget.controller.notifyWidget.openSystemNotificationSettings(),
        );
        return;
      }
    }
    await widget.controller.updateThemeSettings(
      settings.copyWith(lockscreenCardEnabled: value),
    );
    if (mounted) {
      showGlassToast(
        context,
        value
            ? '已开启锁屏课程卡片（默认静默，将在上课前自动出现）'
            : '已关闭锁屏课程卡片并移除通知',
        icon: value
            ? Icons.lock_clock_outlined
            : Icons.notifications_paused_outlined,
      );
    }
  }

  Future<void> _sendRealTestCard() async {
    final settings = widget.controller.themeSettings;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ok =
        await widget.controller.notifyWidget.sendLockscreenPreviewNotification(
      stateKey: _previewState,
      settings: settings,
      isDark: isDark,
    );
    if (mounted) {
      showGlassToast(
        context,
        ok
            ? '已发送测试卡片到通知栏，下拉或锁屏即可查看真实效果'
            : '发送失败，请检查系统通知权限是否已开启',
        icon: ok ? Icons.send_rounded : Icons.error_outline_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final settings = widget.controller.themeSettings;
        final cardAlpha = settings.cardOpacity;
        final themeName = settings.customSeedValue != null
            ? '自定义主题色'
            : AppThemes.byKey(settings.presetKey).name.replaceAll('（默认）', '');

        return DynamicBackgroundScaffold(
          settings: settings,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(title: const Text('锁屏课程卡片')),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
              children: [
                // 实时还原原生信息层级的卡片预览区
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '卡片效果预览（跟随当前主题）',
                            style: TextStyle(
                              fontSize: 13.2,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _sendRealTestCard,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.notifications_active_outlined,
                                size: 15),
                            label: const Text(
                              '发送测试卡片',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildRealisticPreviewCard(
                        scheme: scheme,
                        isDark: isDark,
                        settings: settings,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _previewStates.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final item = _previewStates[idx];
                            return ChoiceChip(
                              selected: _previewState == item.$1,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                item.$2,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onSelected: (_) =>
                                  setState(() => _previewState = item.$1),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '说明：原生锁屏通知的圆角外壳与字体间距由手机系统统一渲染，不同品牌机型（小米/华为/OPPO/vivo）可能略有细微差异，可点右上角「发送测试卡片」在真机锁屏直接核对。',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 核心开关与个性化配置
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '开启锁屏课程卡片',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: const Text(
                          '独立静默通道 · 不响铃不震动 · 无课时自动隐藏',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: settings.lockscreenCardEnabled,
                        onChanged: _toggleEnabled,
                      ),
                      const Divider(height: 2),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '显示时机',
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '课前 ${settings.lockscreenLeadMinutes} 分钟至课程结束',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Wrap(
                          spacing: 6,
                          children: _leadOptions.map((m) {
                            final active = settings.lockscreenLeadMinutes == m;
                            return ChoiceChip(
                              selected: active,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '$m分',
                                style: const TextStyle(fontSize: 11),
                              ),
                              onSelected: (_) =>
                                  widget.controller.updateThemeSettings(
                                settings.copyWith(lockscreenLeadMinutes: m),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const Divider(height: 2),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '卡片配色',
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '自动跟随当前主题（$themeName）',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: settings.effectiveSeedColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const Divider(height: 2),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '显示下一节课与教室',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: settings.lockscreenShowNextCourse,
                        onChanged: (v) => widget.controller.updateThemeSettings(
                          settings.copyWith(lockscreenShowNextCourse: v),
                        ),
                      ),
                      const Divider(height: 2),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '显示课程进度条',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: settings.lockscreenShowProgress,
                        onChanged: (v) => widget.controller.updateThemeSettings(
                          settings.copyWith(lockscreenShowProgress: v),
                        ),
                      ),
                      const Divider(height: 2),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '显示今日课程结束提示',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          '最后一节下课后短暂展示 2 分钟自动消失',
                          style: TextStyle(fontSize: 11.2),
                        ),
                        value: settings.lockscreenShowDayEnd,
                        onChanged: (v) => widget.controller.updateThemeSettings(
                          settings.copyWith(lockscreenShowDayEnd: v),
                        ),
                      ),
                      const Divider(height: 2),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '锁屏隐私保护模式',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          '开启后隐藏课程名与教室，仅展示上课状态与剩余时间',
                          style: TextStyle(fontSize: 11.2),
                        ),
                        value: settings.lockscreenPrivacyMode,
                        onChanged: (v) => widget.controller.updateThemeSettings(
                          settings.copyWith(lockscreenPrivacyMode: v),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 厂商系统锁屏显示引导
                GlassCard(
                  opacityOverride: cardAlpha,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 17,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '如果锁屏界面没有显示卡片？',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '部分手机系统默认关闭了“锁屏通知”或“省电后台唤醒”。可点击下方按钮打开本应用的系统通知设置，确认已允许「锁屏课程卡片」在锁屏界面显示。',
                        style: TextStyle(
                          fontSize: 11.8,
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => widget.controller.notifyWidget
                            .openSystemNotificationSettings(),
                        icon: const Icon(Icons.settings_outlined, size: 17),
                        label: const Text('打开系统通知设置'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRealisticPreviewCard({
    required ColorScheme scheme,
    required bool isDark,
    required ThemeSettings settings,
  }) {
    final accent = scheme.primary;
    final privacy = settings.lockscreenPrivacyMode;

    String status = '正在上课';
    String timer = '28 min';
    String course = '水力学';
    String meta = '博学7-205  ·  10:15 - 11:50';
    double? progress = settings.lockscreenShowProgress ? 0.58 : null;
    String nextLeft = settings.lockscreenShowNextCourse ? '下一节  大学英语' : '';
    String nextRight = settings.lockscreenShowNextCourse ? '至真C201 ›' : '';

    switch (_previewState) {
      case 'upcoming':
        status = '即将上课';
        timer = '12分钟后';
        progress = null;
        nextLeft = '';
        nextRight = '';
        break;
      case 'ending':
        status = '即将下课';
        timer = '还有 5 min';
        progress = settings.lockscreenShowProgress ? 0.94 : null;
        nextLeft = '下一节  大学英语';
        nextRight = '博学7 → 至真C201';
        break;
      case 'break':
        status = '课间休息';
        timer = '还有 8 min';
        course = '下一节 · 大学英语';
        meta = '至真C201  ·  14:00 - 15:40';
        progress = null;
        nextLeft = '需换教室';
        nextRight = '博学7 → 至真C201';
        break;
      case 'day_end':
        status = '今日课程结束';
        timer = '已结课';
        course = '今天的课上完啦';
        meta = '明天无早八 · 第一节 10:15';
        progress = null;
        nextLeft = '';
        nextRight = '';
        break;
    }

    if (privacy) {
      course = status;
      meta = '已开启锁屏隐私保护 · $timer';
      nextLeft = '';
      nextRight = '';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1A232B).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.30 : 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                timer,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            course,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: accent.withValues(alpha: 0.16),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ],
          if (nextLeft.isNotEmpty || nextRight.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    nextLeft,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  nextRight,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
