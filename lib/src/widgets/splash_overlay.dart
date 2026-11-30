import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

/// 承载 5 款高口碑开屏一镜到底过渡动画的宿主组件
/// 支持冷启动自动播放，也支持在“我的 -> 桌面图标与开屏动画”中随时点击重播预览！
class SplashTransitionHost extends StatefulWidget {
  final AppController controller;
  final Widget child;

  const SplashTransitionHost({
    super.key,
    required this.controller,
    required this.child,
  });

  static _SplashTransitionHostState? _activeInstance;

  /// 供设置面板随时触发实机开屏效果重播预览
  static void replayPreview([SplashAnimStyle? overrideStyle]) {
    _activeInstance?._play(overrideStyle);
  }

  @override
  State<SplashTransitionHost> createState() => _SplashTransitionHostState();
}

class _SplashTransitionHostState extends State<SplashTransitionHost>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  SplashAnimStyle _playingStyle = SplashAnimStyle.none;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    SplashTransitionHost._activeInstance = this;
    _ctrl = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _active = false);
        }
      });

    final initial = widget.controller.themeSettings.splashStyle;
    if (initial != SplashAnimStyle.none) {
      _playingStyle = initial;
      _active = true;
      _ctrl.duration = _durationFor(initial);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.forward(from: 0.0);
      });
    }
  }

  @override
  void dispose() {
    if (SplashTransitionHost._activeInstance == this) {
      SplashTransitionHost._activeInstance = null;
    }
    _ctrl.dispose();
    super.dispose();
  }

  Duration _durationFor(SplashAnimStyle style) {
    switch (style) {
      case SplashAnimStyle.fuiHud:
        return const Duration(milliseconds: 1320);
      case SplashAnimStyle.twitterZoom:
        return const Duration(milliseconds: 940);
      case SplashAnimStyle.telegramCascade:
        return const Duration(milliseconds: 840);
      case SplashAnimStyle.duolingoIsland:
        return const Duration(milliseconds: 1140);
      case SplashAnimStyle.none:
        return Duration.zero;
    }
  }

  void _play([SplashAnimStyle? overrideStyle]) {
    final style = overrideStyle ?? widget.controller.themeSettings.splashStyle;
    if (style == SplashAnimStyle.none) {
      setState(() => _active = false);
      return;
    }
    setState(() {
      _playingStyle = style;
      _active = true;
      _ctrl.duration = _durationFor(style);
    });
    _ctrl.forward(from: 0.0);
  }

  static double _invLerp(double a, double b, double v) =>
      ((v - a) / (b - a)).clamp(0.0, 1.0);

  static double _springOut(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return 1 - math.exp(-6.5 * t) * math.cos(4.7 * t);
  }

  @override
  Widget build(BuildContext context) {
    if (!_active || _playingStyle == SplashAnimStyle.none) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final p = _ctrl.value;
        return _buildChoreography(context, p, child!);
      },
      child: widget.child,
    );
  }

  Widget _buildChoreography(BuildContext context, double p, Widget homeChild) {
    final size = MediaQuery.of(context).size;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final seed = widget.controller.themeSettings.effectiveSeedColor;

    switch (_playingStyle) {
      case SplashAnimStyle.twitterZoom:
        // 1. Twitter / X 镂空穿透变焦：主页从 1.10x 镜头景深平滑落位至 1.0x
        final camT = Curves.easeOutCubic.transform(_invLerp(0.38, 0.98, p));
        final homeScale = lerpDouble(1.10, 1.0, camT)!;
        return Stack(
          fit: StackFit.expand,
          children: [
            Transform.scale(scale: homeScale, child: homeChild),
            IgnorePointer(
              child: CustomPaint(
                painter: _TwitterCutoutPainter(
                  progress: p,
                  seedColor: seed,
                  isDark: isDark,
                ),
              ),
            ),
          ],
        );

      case SplashAnimStyle.telegramCascade:
        // 2. Telegram / Android 12 同底色流光圆环 + 弹簧级联上浮
        final popT = _springOut(_invLerp(0.36, 0.96, p));
        final veilOut = Curves.easeOutCubic.transform(_invLerp(0.34, 0.68, p));
        final dy = (1 - popT) * 26.0;
        final sc = lerpDouble(0.95, 1.0, popT)!;

        return Stack(
          fit: StackFit.expand,
          children: [
            Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(scale: sc, child: homeChild),
            ),
            if (veilOut < 0.999)
              IgnorePointer(
                child: Opacity(
                  opacity: (1 - veilOut).clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? const [Color(0xFF09111E), Color(0xFF0D2229)]
                            : [
                                Color.lerp(Colors.white, seed, 0.12)!,
                                Color.lerp(Colors.white, seed, 0.22)!,
                              ],
                      ),
                    ),
                  ),
                ),
              ),
            if (p < 0.68)
              IgnorePointer(
                child: CustomPaint(
                  painter: _TelegramRingPainter(progress: p, seedColor: seed),
                ),
              ),
          ],
        );

      case SplashAnimStyle.duolingoIsland:
        // 3. 福理娘果冻弹跳眨眼 -> 跃入顶部灵动岛收纳 + 毛玻璃消融
        final dissolve = Curves.easeInOutCubic.transform(
          _invLerp(0.44, 0.88, p),
        );
        final homeLift = _springOut(_invLerp(0.46, 0.96, p));
        final blurSigma = (1 - dissolve) * 14.0;
        final curWeek = widget.controller.currentWeek;

        return Stack(
          fit: StackFit.expand,
          children: [
            Transform.translate(
              offset: Offset(0, (1 - homeLift) * 18.0),
              child: homeChild,
            ),
            if (dissolve < 0.995)
              IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: ColoredBox(
                    color: (isDark
                            ? const Color(0xFF09111E)
                            : const Color(0xFFECFEFF))
                        .withValues(alpha: (1 - dissolve) * 0.78),
                  ),
                ),
              ),
            IgnorePointer(
              child: _DuolingoMascotLayer(
                progress: p,
                screenSize: size,
                seedColor: seed,
                currentWeek: curWeek,
              ),
            ),
          ],
        );

      case SplashAnimStyle.fuiHud:
        // 4. FUI 机能终端唤醒（方式 A：线框锁定 + 光学激光双向扫描揭幕）
        return _buildFuiShutterTransition(context, p, size, homeChild);

      case SplashAnimStyle.none:
        return homeChild;
    }
  }

  Widget _buildFuiShutterTransition(
    BuildContext context,
    double p,
    Size size,
    Widget homeChild,
  ) {
    final splitT = Curves.easeInOutCubic.transform(_invLerp(0.52, 0.94, p));
    final morphT = _springOut(_invLerp(0.48, 0.88, p));
    final fuiFade = 1.0 - Curves.easeOutCubic.transform(_invLerp(0.52, 0.82, p));

    final profile = widget.controller.profile;
    final curWeek = widget.controller.currentWeek;
    final todayWeekday = DateTime.now().weekday;
    final todayCount = widget.controller.courses
        .where((c) => c.isInWeek(curWeek) && c.weekday == todayWeekday)
        .length;

    final centerY = size.height * 0.50;
    final halfOpen = splitT * (size.height * 0.62);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 底层主页：在 0.52 后通过上下双向光学快门丝滑展开
        if (p >= 0.50)
          ClipRect(
            clipper: _HorizontalShutterClipper(
              centerY: centerY,
              halfHeight: p >= 0.94 ? size.height : halfOpen,
            ),
            child: homeChild,
          ),

        // 顶层 FUI 终端层
        if (fuiFade > 0.005)
          IgnorePointer(
            child: Opacity(
              opacity: fuiFade.clamp(0.0, 1.0),
              child: _FuiTerminalOverlay(
                progress: p,
                studentName: profile.name.isNotEmpty ? profile.name : 'SENSEI',
                major: profile.major.isNotEmpty ? profile.major : '福建理工大学',
                weekInfo: 'WK-$curWeek · $todayCount CLASSES',
              ),
            ),
          ),

        // 共享变形线框：从中央纯白放行条原地拉伸锁定至主页卡片区域 + 水平激光扫描线
        if (p >= 0.48 && p < 0.96)
          IgnorePointer(
            child: CustomPaint(
              painter: _FuiReticleAndScanPainter(
                p: p,
                morphT: morphT,
                splitT: splitT,
                centerY: centerY,
                halfOpen: halfOpen,
              ),
            ),
          ),
      ],
    );
  }
}

class _HorizontalShutterClipper extends CustomClipper<Rect> {
  final double centerY;
  final double halfHeight;

  const _HorizontalShutterClipper({
    required this.centerY,
    required this.halfHeight,
  });

  @override
  Rect getClip(Size size) {
    final top = (centerY - halfHeight).clamp(0.0, size.height);
    final bottom = (centerY + halfHeight).clamp(0.0, size.height);
    return Rect.fromLTRB(0, top, size.width, bottom);
  }

  @override
  bool shouldReclip(covariant _HorizontalShutterClipper oldClipper) {
    return oldClipper.halfHeight != halfHeight || oldClipper.centerY != centerY;
  }
}

/// 1. Twitter / X 经典镂空穿透放大画笔
class _TwitterCutoutPainter extends CustomPainter {
  final double progress;
  final Color seedColor;
  final bool isDark;

  const _TwitterCutoutPainter({
    required this.progress,
    required this.seedColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress >= 0.98) return;
    final p = progress;
    final cx = size.width / 2;
    final cy = size.height * 0.46;

    double scale;
    if (p < 0.26) {
      final t = (p / 0.26).clamp(0.0, 1.0);
      scale = lerpDouble(0.84, 1.0, Curves.easeOutBack.transform(t))!;
    } else if (p < 0.44) {
      final t = ((p - 0.26) / 0.18).clamp(0.0, 1.0);
      scale = lerpDouble(1.0, 0.76, Curves.easeInOutCubic.transform(t))!;
    } else {
      final zt = ((p - 0.44) / 0.54).clamp(0.0, 1.0);
      scale = 0.76 * math.pow(40.0, math.pow(zt, 2.05));
    }

    final overlayAlpha = (1.0 - ((p - 0.86) / 0.12).clamp(0.0, 1.0));
    canvas.saveLayer(Offset.zero & size, Paint());

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                const Color(0xFF0A2429).withValues(alpha: overlayAlpha),
                const Color(0xFF081320).withValues(alpha: overlayAlpha),
              ]
            : [
                seedColor.withValues(alpha: overlayAlpha),
                Color.lerp(
                  seedColor,
                  Colors.tealAccent,
                  0.28,
                )!.withValues(alpha: overlayAlpha),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final boxSize = 76.0 * scale;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: boxSize, height: boxSize),
      Radius.circular(boxSize * 0.28),
    );

    final holeBlend = ((p - 0.28) / 0.16).clamp(0.0, 1.0);
    if (holeBlend > 0.01) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..color = Colors.black.withValues(alpha: holeBlend),
      );
    }

    if (holeBlend < 0.99) {
      final fgAlpha = 1.0 - holeBlend;
      canvas.drawRRect(
        rrect,
        Paint()..color = Colors.white.withValues(alpha: fgAlpha),
      );
      final stroke = Paint()
        ..color = seedColor.withValues(alpha: fgAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8 * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path()
        ..moveTo(cx - 18 * scale, cy - 8 * scale)
        ..lineTo(cx + 18 * scale, cy - 8 * scale)
        ..moveTo(cx - 10 * scale, cy + 6 * scale)
        ..lineTo(cx - 2 * scale, cy + 14 * scale)
        ..lineTo(cx + 13 * scale, cy - 1 * scale);
      canvas.drawPath(path, stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TwitterCutoutPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 2. Telegram / Android 12 极速流光圆环画笔
class _TelegramRingPainter extends CustomPainter {
  final double progress;
  final Color seedColor;

  const _TelegramRingPainter({required this.progress, required this.seedColor});

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress;
    final cx = size.width / 2;
    final cy = size.height * 0.45;
    final ringP = Curves.easeOutCubic.transform((p / 0.36).clamp(0.0, 1.0));
    final exitP = ((p - 0.36) / 0.30).clamp(0.0, 1.0);

    double sc;
    if (p < 0.36) {
      sc = lerpDouble(
        0.82,
        1.0,
        Curves.easeOutBack.transform((p / 0.28).clamp(0.0, 1.0)),
      )!;
    } else if (exitP < 0.35) {
      sc = lerpDouble(1.0, 0.86, exitP / 0.35)!;
    } else {
      sc = lerpDouble(0.86, 1.58, (exitP - 0.35) / 0.65)!;
    }
    final alpha = (1.0 - ((p - 0.40) / 0.26).clamp(0.0, 1.0)).clamp(0.0, 1.0);

    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(sc, sc);

    canvas.drawCircle(
      Offset.zero,
      36,
      Paint()..color = seedColor.withValues(alpha: alpha),
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 45),
      -math.pi / 2,
      math.pi * 2 * ringP,
      false,
      Paint()
        ..color = seedColor.withValues(alpha: alpha * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    final iconPaint = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 28, height: 28),
        const Radius.circular(6),
      ),
      iconPaint,
    );
    canvas.drawLine(const Offset(-14, -5), const Offset(14, -5), iconPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TelegramRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 3. 多邻国 × 灵动岛「福理娘眨眼收纳」图层
class _DuolingoMascotLayer extends StatelessWidget {
  final double progress;
  final Size screenSize;
  final Color seedColor;
  final int currentWeek;

  const _DuolingoMascotLayer({
    required this.progress,
    required this.screenSize,
    required this.seedColor,
    required this.currentWeek,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final topPad = MediaQuery.of(context).padding.top;
    final islandY = topPad + 14;
    final cx = screenSize.width / 2;

    final jumpT = Curves.easeInOutCubic.transform(
      ((p - 0.42) / 0.40).clamp(0.0, 1.0),
    );
    final startY = screenSize.height * 0.44;
    final cy = p < 0.42
        ? lerpDouble(
            startY + 34,
            startY,
            Curves.easeOutBack.transform((p / 0.28).clamp(0.0, 1.0)),
          )!
        : lerpDouble(startY, islandY, jumpT)!;

    double sx = 1.0, sy = 1.0;
    if (p < 0.30) {
      final bt = (p / 0.30).clamp(0.0, 1.0);
      final osc = math.sin(bt * math.pi * 2) * math.exp(-3.0 * bt);
      sx = 1.0 - osc * 0.14;
      sy = 1.0 + osc * 0.16;
    } else if (p >= 0.42) {
      final shrink = lerpDouble(1.0, 0.18, jumpT)!;
      sx = shrink * 0.92;
      sy = shrink * 1.12;
    }

    final mAlpha = ((p / 0.12).clamp(0.0, 1.0) *
            (1.0 - ((p - 0.74) / 0.10).clamp(0.0, 1.0)))
        .clamp(0.0, 1.0);
    final winking = p > 0.20 && p < 0.36;

    // 顶部灵动岛胶囊在接住福理娘时弹性横向展开
    double islandExpand = 0.0;
    if (p > 0.72) {
      final ip = ((p - 0.72) / 0.28).clamp(0.0, 1.0);
      islandExpand = math.sin(math.min(1.0, ip * 1.12) * math.pi);
    }

    return Stack(
      children: [
        if (mAlpha > 0.01)
          Positioned(
            left: cx - 52,
            top: cy - 52,
            width: 104,
            height: 120,
            child: Opacity(
              opacity: mAlpha,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFCCFBF1),
                            Color.lerp(seedColor, Colors.tealAccent, 0.45)!,
                          ],
                        ),
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: seedColor.withValues(alpha: 0.35),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: CustomPaint(
                        painter: _ChibiFacePainter(winking: winking),
                      ),
                    ),
                    if (p < 0.45) ...[
                      const SizedBox(height: 8),
                      Opacity(
                        opacity: (1.0 - ((p - 0.34) / 0.11).clamp(0.0, 1.0)),
                        child: Text(
                          '好心情准备出发喵~',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: seedColor,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

        if (islandExpand > 0.02)
          Positioned(
            top: topPad + 6,
            left: cx - lerpDouble(36, 98, islandExpand)!,
            width: lerpDouble(72, 196, islandExpand)!,
            height: 30,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xEB090F1A),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(0xFF5EEAD4).withValues(alpha: 0.55),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(
                      0xFF2DD4BF,
                    ).withValues(alpha: 0.45 * islandExpand),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: Opacity(
                opacity: (islandExpand * 1.4).clamp(0.0, 1.0),
                child: Text(
                  '✨ 第 $currentWeek 周课表已就绪',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: const TextStyle(
                    color: Color(0xFF5EEAD4),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChibiFacePainter extends CustomPainter {
  final bool winking;
  const _ChibiFacePainter({required this.winking});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.save();
    canvas.scale(s, s);

    // 猫耳发饰与银青短发
    final earPath = Path()
      ..moveTo(14, 26)
      ..lineTo(20, 9)
      ..lineTo(29, 20)
      ..quadraticBezierTo(32, 19, 35, 20)
      ..lineTo(44, 9)
      ..lineTo(50, 26)
      ..close();
    canvas.drawPath(earPath, Paint()..color = const Color(0xFF0F766E));

    canvas.drawCircle(
      const Offset(32, 35),
      16,
      Paint()..color = const Color(0xFFFFF7ED),
    );

    final hair = Path()
      ..moveTo(16, 33)
      ..quadraticBezierTo(20, 18, 32, 18)
      ..quadraticBezierTo(44, 18, 48, 33)
      ..quadraticBezierTo(42, 26, 32, 27)
      ..quadraticBezierTo(22, 26, 16, 33)
      ..close();
    canvas.drawPath(hair, Paint()..color = const Color(0xFF115E59));

    // 左眼
    final eyePaint = Paint()..color = const Color(0xFF134E4A);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(25.5, 36), width: 4.8, height: 5.8),
      eyePaint,
    );
    canvas.drawCircle(
      const Offset(26.4, 34.8),
      1.0,
      Paint()..color = Colors.white,
    );

    // 右眼（眨眼或睁开）
    if (winking) {
      final wink = Path()
        ..moveTo(35.5, 36.2)
        ..quadraticBezierTo(38.5, 33.4, 41.5, 36.2);
      canvas.drawPath(
        wink,
        Paint()
          ..color = const Color(0xFF134E4A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(38.5, 36),
          width: 4.8,
          height: 5.8,
        ),
        eyePaint,
      );
      canvas.drawCircle(
        const Offset(39.4, 34.8),
        1.0,
        Paint()..color = Colors.white,
      );
    }

    // 腮红与微笑
    final blush = Paint()
      ..color = const Color(0xFFFDA4AF).withValues(alpha: 0.78);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(21.5, 40), width: 5.2, height: 2.8),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(42.5, 40), width: 5.2, height: 2.8),
      blush,
    );

    final smile = Path()
      ..moveTo(29, 42)
      ..quadraticBezierTo(32, 45.2, 35, 42);
    canvas.drawPath(
      smile,
      Paint()
        ..color = const Color(0xFF0F766E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChibiFacePainter oldDelegate) =>
      oldDelegate.winking != winking;
}

/// 4. FUI 机能风终端自检层（深空星尘 + 字符乱码解码 + 左缘探头福理娘 + 自动放行）
class _FuiTerminalOverlay extends StatelessWidget {
  final double progress;
  final String studentName;
  final String major;
  final String weekInfo;

  const _FuiTerminalOverlay({
    required this.progress,
    required this.studentName,
    required this.major,
    required this.weekInfo,
  });

  static const String _glyphs = '01X#/_∆+=<>79AF';

  String _scramble(String target, double ratio, int seed) {
    if (ratio >= 0.99) return target;
    final runes = target.runes.toList();
    final buf = StringBuffer();
    for (int i = 0; i < runes.length; i++) {
      final ch = String.fromCharCode(runes[i]);
      if (ch == ' ' || ch == '·' || ch == '-') {
        buf.write(ch);
      } else if (i / runes.length < ratio) {
        buf.write(ch);
      } else {
        final idx = ((ratio * 37 + i * 7 + seed).floor()) % _glyphs.length;
        buf.write(_glyphs[idx]);
      }
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final bootP = (p / 0.50).clamp(0.0, 1.0);
    final pct = (bootP * 100).round();
    final verified = p >= 0.44;

    final peekIn = Curves.easeOutBack.transform(
      ((p - 0.04) / 0.30).clamp(0.0, 1.0),
    );
    final peekOut = Curves.easeInOutCubic.transform(
      ((p - 0.50) / 0.26).clamp(0.0, 1.0),
    );
    final peekX = lerpDouble(-72, 0, peekIn)! - peekOut * 76;

    return Material(
      color: const Color(0xFF05070B),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _FuiStarfieldPainter(progress: p)),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 四角顶部遥测文字
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BUXIANGSHANGKE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.8,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'FJUT TERMINAL // REV 1.2.0 · 00:00:${(p * 14).floor().toString().padLeft(2, '0')}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          'AUTO PASS ▶',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 8.5,
                            letterSpacing: 1.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),

                  // 中央身份核验区
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 270),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '身 份 核 验',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 6,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'IDENTITY VERIFICATION',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.42),
                            fontSize: 9,
                            letterSpacing: 3.2,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(height: 22),
                        _fuiRow(
                          'OPERATOR / 学籍',
                          _scramble(
                            studentName,
                            ((p - 0.05) / 0.30).clamp(0.0, 1.0),
                            3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _fuiRow(
                          'MAJOR / 专业',
                          _scramble(
                            major,
                            ((p - 0.10) / 0.32).clamp(0.0, 1.0),
                            9,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _fuiRow(
                          'SCHEDULE / 日程',
                          _scramble(
                            weekInfo,
                            ((p - 0.14) / 0.32).clamp(0.0, 1.0),
                            15,
                          ),
                          highlight: true,
                        ),
                        const SizedBox(height: 22),
                        Opacity(
                          opacity: p >= 0.50 ? 0.0 : 1.0,
                          child: Container(
                            width: 230,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              boxShadow: verified
                                  ? [
                                      BoxShadow(
                                        color: const Color(
                                          0xFF5EEAD4,
                                        ).withValues(alpha: 0.65),
                                        blurRadius: 18,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              verified
                                  ? '✓ ACCESS GRANTED · 已接入'
                                  : 'VERIFYING · 正在同步核验',
                              style: const TextStyle(
                                color: Color(0xFF060A12),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.8,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 底部三段式精密进度条
                  Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            verified
                                ? '||| [ 03 / 03 ] ACCESS GRANTED'
                                : '||| [ 02 / 03 ] IDENTITY CHECK',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.50),
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontFamily: 'monospace',
                            ),
                          ),
                          Text(
                            'SYNC : $pct%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: 9,
                              letterSpacing: 1.4,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: bootP,
                        minHeight: 1.6,
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 左侧边缘歪头偷看的白毛 Q 版福理娘 + 圆形百分比环
          Positioned(
            left: peekX,
            top: MediaQuery.of(context).size.height * 0.37,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(left: 14, bottom: 4),
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.75),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    '$pct%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                SizedBox(
                  width: 64,
                  height: 64,
                  child: CustomPaint(
                    painter: _ChibiFacePainter(winking: p > 0.25 && p < 0.42),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fuiRow(String label, String val, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.42),
              fontSize: 10,
              fontFamily: 'monospace',
            ),
          ),
          Flexible(
            child: Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: highlight ? const Color(0xFF5EEAD4) : Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FuiStarfieldPainter extends CustomPainter {
  final double progress;
  const _FuiStarfieldPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.08, -0.10),
        radius: 0.78,
        colors: [
          const Color(0xFF281320).withValues(alpha: 0.36),
          const Color(0xFF0D1B2D).withValues(alpha: 0.28),
          const Color(0xFF05070B),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    for (int i = 0; i < 48; i++) {
      final x = ((i * 73.7 + progress * (i.isEven ? 12 : -12)) % size.width);
      final y =
          ((i * 119.3 - progress * (18 + (i % 4) * 6)) % size.height +
              size.height) %
          size.height;
      final r = 0.7 + (i % 3) * 0.55;
      final col = i % 9 == 0
          ? const Color(0xA6F43F5E)
          : (i % 5 == 0
                ? const Color(0xB35EEAD4)
                : Colors.white.withValues(alpha: 0.55));
      canvas.drawCircle(Offset(x, y), r, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(covariant _FuiStarfieldPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _FuiReticleAndScanPainter extends CustomPainter {
  final double p;
  final double morphT;
  final double splitT;
  final double centerY;
  final double halfOpen;

  const _FuiReticleAndScanPainter({
    required this.p,
    required this.morphT,
    required this.splitT,
    required this.centerY,
    required this.halfOpen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - ((p - 0.82) / 0.14).clamp(0.0, 1.0)).clamp(0.0, 1.0);

    // 1. 中央放行框变形为青绿线框精准锁定主页首屏卡片区
    final startRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.61),
      width: 230,
      height: 34,
    );
    final targetRect = Rect.fromLTWH(
      16,
      size.height * 0.15,
      size.width - 32,
      86,
    );
    final curRect = Rect.lerp(startRect, targetRect, morphT)!;
    final radius = lerpDouble(2, 20, morphT)!;

    canvas.drawRRect(
      RRect.fromRectAndRadius(curRect, Radius.circular(radius)),
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: fade * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 2. 上下双向光学激光扫描线
    final topY = (centerY - halfOpen).clamp(0.0, size.height);
    final botY = (centerY + halfOpen).clamp(0.0, size.height);
    final beamPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          const Color(0xFF5EEAD4).withValues(alpha: fade * 0.9),
          Colors.white.withValues(alpha: fade),
          const Color(0xFF5EEAD4).withValues(alpha: fade * 0.9),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 4))
      ..strokeWidth = 2.0;

    canvas.drawLine(Offset(0, topY), Offset(size.width, topY), beamPaint);
    canvas.drawLine(Offset(0, botY), Offset(size.width, botY), beamPaint);
  }

  @override
  bool shouldRepaint(covariant _FuiReticleAndScanPainter oldDelegate) =>
      oldDelegate.p != p;
}
