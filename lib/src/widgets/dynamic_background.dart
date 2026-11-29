import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../theme/app_theme.dart';

/// 全局协调动态背景层（支持内置波浪/光粒/极光/樱花/星空/纯色 + 本地图片 + 本地静音循环视频）
class DynamicBackgroundScaffold extends StatefulWidget {
  final ThemeSettings settings;
  final Widget child;

  const DynamicBackgroundScaffold({
    super.key,
    required this.settings,
    required this.child,
  });

  @override
  State<DynamicBackgroundScaffold> createState() =>
      _DynamicBackgroundScaffoldState();
}

class _DynamicBackgroundScaffoldState extends State<DynamicBackgroundScaffold>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _animController;
  VideoPlayerController? _videoController;
  String? _loadedVideoPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
    _syncVideoController();
  }

  @override
  void didUpdateWidget(covariant DynamicBackgroundScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.bgType != widget.settings.bgType ||
        oldWidget.settings.customMediaPath != widget.settings.customMediaPath) {
      _syncVideoController();
    }
    if (widget.settings.bgType == DynamicBgType.solid ||
        widget.settings.bgType == DynamicBgType.customImage ||
        widget.settings.bgType == DynamicBgType.customVideo) {
      if (_animController.isAnimating) _animController.stop();
    } else {
      if (!_animController.isAnimating) _animController.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final vc = _videoController;
    if (vc == null || !vc.value.isInitialized) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      vc.pause();
    } else if (state == AppLifecycleState.resumed &&
        widget.settings.bgType == DynamicBgType.customVideo) {
      vc.play();
    }
  }

  Future<void> _syncVideoController() async {
    final path = widget.settings.customMediaPath;
    if (widget.settings.bgType != DynamicBgType.customVideo ||
        path == null ||
        path.isEmpty ||
        !File(path).existsSync()) {
      await _disposeVideo();
      if (mounted) setState(() {});
      return;
    }
    if (_loadedVideoPath == path && _videoController != null) return;

    await _disposeVideo();
    _loadedVideoPath = path;
    final controller = VideoPlayerController.file(
      File(path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _videoController = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0.0);
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() {});
    } catch (_) {
      await _disposeVideo();
      if (mounted) setState(() {});
    }
  }

  Future<void> _disposeVideo() async {
    final old = _videoController;
    _videoController = null;
    _loadedVideoPath = null;
    if (old != null) {
      await old.dispose();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final seed = widget.settings.effectiveSeedColor;
    final bgType = widget.settings.bgType;
    final mediaPath = widget.settings.customMediaPath;

    // 柔和底色渐变，跟随当前种子色自动派生
    final hsl = HSLColor.fromColor(seed);
    final topBg = isDark
        ? HSLColor.fromAHSL(1, hsl.hue, 0.30, 0.08).toColor()
        : HSLColor.fromAHSL(1, hsl.hue, 0.55, 0.95).toColor();
    final bottomBg = isDark
        ? HSLColor.fromAHSL(1, (hsl.hue + 18) % 360, 0.34, 0.13).toColor()
        : HSLColor.fromAHSL(1, (hsl.hue + 15) % 360, 0.50, 0.89).toColor();

    Widget bgLayer;
    if (bgType == DynamicBgType.customVideo &&
        _videoController != null &&
        _videoController!.value.isInitialized) {
      final size = _videoController!.value.size;
      bgLayer = SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.width > 0 ? size.width : 1080,
            height: size.height > 0 ? size.height : 1920,
            child: VideoPlayer(_videoController!),
          ),
        ),
      );
    } else if (bgType == DynamicBgType.customImage &&
        mediaPath != null &&
        File(mediaPath).existsSync()) {
      bgLayer = SizedBox.expand(
        child: Image.file(
          File(mediaPath),
          fit: BoxFit.cover,
        ),
      );
    } else {
      bgLayer = AnimatedBuilder(
        animation: _animController,
        builder: (context, _) {
          return CustomPaint(
            painter: _DynamicScenePainter(
              progress: _animController.value,
              bgType: bgType,
              seedColor: seed,
              isDark: isDark,
            ),
            size: Size.infinite,
          );
        },
      );
    }

    final bool hasMedia = bgType == DynamicBgType.customImage ||
        bgType == DynamicBgType.customVideo;

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [topBg, bottomBg],
            ),
          ),
        ),
        RepaintBoundary(child: bgLayer),
        if (hasMedia && widget.settings.bgBlurSigma > 0.2)
          BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: widget.settings.bgBlurSigma,
              sigmaY: widget.settings.bgBlurSigma,
            ),
            child: const SizedBox.expand(),
          ),
        if (widget.settings.bgDimOpacity > 0.01)
          IgnorePointer(
            child: ColoredBox(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: hasMedia
                    ? widget.settings.bgDimOpacity.clamp(0.15, 0.72)
                    : (widget.settings.bgDimOpacity * 0.45).clamp(0.0, 0.45),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

class _DynamicScenePainter extends CustomPainter {
  final double progress;
  final DynamicBgType bgType;
  final Color seedColor;
  final bool isDark;

  _DynamicScenePainter({
    required this.progress,
    required this.bgType,
    required this.seedColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 2 * math.pi;

    switch (bgType) {
      case DynamicBgType.wave:
        _paintWaves(canvas, size, t);
        break;
      case DynamicBgType.particles:
        _paintParticles(canvas, size, t);
        break;
      case DynamicBgType.aurora:
        _paintAurora(canvas, size, t);
        break;
      case DynamicBgType.sakura:
        _paintSakura(canvas, size, progress);
        break;
      case DynamicBgType.starfield:
        _paintStars(canvas, size, t);
        break;
      case DynamicBgType.solid:
      case DynamicBgType.customImage:
      case DynamicBgType.customVideo:
        break;
    }
  }

  void _paintWaves(Canvas canvas, Size size, double t) {
    // 顶部柔和装饰波浪 + 底部三层海浪
    final topPaint = Paint()
      ..color = seedColor.withValues(alpha: isDark ? 0.16 : 0.13)
      ..style = PaintingStyle.fill;
    final topPath = Path()..moveTo(0, 0);
    topPath.lineTo(0, size.height * 0.20);
    for (double x = 0; x <= size.width; x += 16) {
      final y = size.height * 0.19 +
          math.sin((x / size.width) * 2 * math.pi + t) * 18;
      topPath.lineTo(x, y);
    }
    topPath.lineTo(size.width, 0);
    topPath.close();
    canvas.drawPath(topPath, topPaint);

    for (int i = 0; i < 3; i++) {
      final path = Path()..moveTo(0, size.height);
      final baseY = size.height * (0.66 + i * 0.08);
      for (double x = 0; x <= size.width + 16; x += 16) {
        final wave = math.sin((x / size.width) * 2.2 * math.pi + t * (1 + i * 0.5) + i * 1.4) *
            (22 - i * 3);
        path.lineTo(x, baseY + wave);
      }
      path.lineTo(size.width, size.height);
      path.close();

      final paint = Paint()
        ..color = seedColor.withValues(alpha: (isDark ? 0.14 : 0.12) + i * 0.03)
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, paint);
    }
  }

  void _paintParticles(Canvas canvas, Size size, double t) {
    for (int i = 0; i < 24; i++) {
      final seedX = ((i * 73) % 100) / 100.0;
      final seedY = ((i * 41) % 100) / 100.0;
      final speed = 1 + (i % 3);
      final y = ((seedY - (progress * speed * 0.5)) % 1.0 + 1.0) % 1.0 * size.height;
      final x = seedX * size.width + math.sin(t + i) * 20;
      final radius = 5.0 + (i % 6) * 4.5;
      final paint = Paint()
        ..color = seedColor.withValues(alpha: isDark ? 0.18 : 0.16);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  void _paintAurora(Canvas canvas, Size size, double t) {
    final hsl = HSLColor.fromColor(seedColor);
    final colors = [
      seedColor,
      HSLColor.fromAHSL(1, (hsl.hue + 42) % 360, 0.72, 0.56).toColor(),
      HSLColor.fromAHSL(1, (hsl.hue - 36 + 360) % 360, 0.68, 0.54).toColor(),
    ];
    for (int i = 0; i < 3; i++) {
      final cx = size.width * (0.3 + 0.4 * math.sin(t + i * 2.1));
      final cy = size.height * (0.25 + i * 0.25 + 0.1 * math.cos(t + i));
      final r = size.width * 0.68;
      final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            colors[i].withValues(alpha: isDark ? 0.28 : 0.24),
            colors[i].withValues(alpha: 0.0),
          ],
        ).createShader(rect);
      canvas.drawCircle(Offset(cx, cy), r, paint);
    }
  }

  void _paintSakura(Canvas canvas, Size size, double p) {
    final petalColor = isDark
        ? const Color(0xFFF472B6).withValues(alpha: 0.26)
        : const Color(0xFFF472B6).withValues(alpha: 0.34);
    final paint = Paint()..color = petalColor;
    for (int i = 0; i < 22; i++) {
      final sx = ((i * 61) % 100) / 100.0;
      final sy = ((i * 37) % 100) / 100.0;
      final fall = ((sy + p * (1 + i % 2)) % 1.0) * size.height;
      final sway = (sx * size.width +
              math.sin(p * 2 * math.pi * 2 + i) * 28 +
              size.width) %
          size.width;
      canvas.save();
      canvas.translate(sway, fall);
      canvas.rotate(p * 2 * math.pi + i * 0.7);
      final rw = 6.0 + (i % 4) * 2.2;
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rw * 1.7, height: rw),
        paint,
      );
      canvas.restore();
    }
  }

  void _paintStars(Canvas canvas, Size size, double t) {
    for (int i = 0; i < 36; i++) {
      final x = ((i * 97) % 1000) / 1000.0 * size.width;
      final y = ((i * 53) % 1000) / 1000.0 * size.height;
      final blink = (math.sin(t * (1 + i % 3) + i * 1.3) + 1) / 2;
      final alpha = (0.10 + blink * 0.35) * (isDark ? 1.1 : 0.85);
      final paint = Paint()
        ..color = (isDark ? Colors.white : seedColor).withValues(
          alpha: alpha.clamp(0.05, 0.55),
        );
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 3) * 1.1, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DynamicScenePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.bgType != bgType ||
        oldDelegate.seedColor != seedColor ||
        oldDelegate.isDark != isDark;
  }
}

/// 统一毛玻璃卡片组件，保证任何动态/图片/视频背景下文字清晰可读
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double? opacityOverride;
  final VoidCallback? onTap;
  final Border? border;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 18,
    this.opacityOverride,
    this.onTap,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final alpha = opacityOverride ?? (isDark ? 0.72 : 0.80);
    final bgColor = isDark
        ? const Color(0xFF151E24).withValues(alpha: alpha)
        : Colors.white.withValues(alpha: alpha);
    final defaultBorder = Border.all(
      color: isDark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.white.withValues(alpha: 0.72),
      width: 1,
    );

    Widget content = Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: border ?? defaultBorder,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadius),
          onTap: onTap,
          child: content,
        ),
      );
    }

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }
    return content;
  }
}
