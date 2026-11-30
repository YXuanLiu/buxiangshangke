import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

/// 无损长方形原图自由缩放与裁切页
/// 彻底修复原图被提前截成正方形的问题：完整保留原始长宽比展示整张照片，
/// 框外区域半透明压暗但完整可见，支持任意上下/左右拖动与双指缩放后精准截取框内区域。
class ImageCropPage extends StatefulWidget {
  final String sourcePath;
  final double aspectRatio; // 头像传 1.0，壁纸传屏幕宽高比
  final String title;
  final bool circularMask;

  const ImageCropPage({
    super.key,
    required this.sourcePath,
    required this.aspectRatio,
    required this.title,
    this.circularMask = false,
  });

  @override
  State<ImageCropPage> createState() => _ImageCropPageState();
}

class _ImageCropPageState extends State<ImageCropPage> {
  final GlobalKey _stageBoundaryKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();
  Size? _intrinsicImageSize;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadImageDimensions();
  }

  Future<void> _loadImageDimensions() async {
    try {
      final bytes = await File(widget.sourcePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _intrinsicImageSize = Size(
            frame.image.width.toDouble(),
            frame.image.height.toDouble(),
          );
        });
      }
      frame.image.dispose();
    } catch (_) {
      if (mounted) {
        setState(() => _intrinsicImageSize = const Size(1000, 1000));
      }
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Rect _computeCropRect(Size stageSize) {
    final maxW = stageSize.width - 40;
    final maxH = stageSize.height - 48;
    double cropW = maxW;
    double cropH = cropW / widget.aspectRatio;
    if (cropH > maxH) {
      cropH = maxH;
      cropW = cropH * widget.aspectRatio;
    }
    final left = (stageSize.width - cropW) / 2;
    final top = (stageSize.height - cropH) / 2;
    return Rect.fromLTWH(left, top, cropW, cropH);
  }

  Future<void> _confirmCrop(Size stageSize) async {
    setState(() => _saving = true);
    try {
      final boundary =
          _stageBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      const double ratio = 2.6;
      final ui.Image fullImg = await boundary.toImage(pixelRatio: ratio);
      final cropRect = _computeCropRect(stageSize);

      final srcRect = Rect.fromLTWH(
        cropRect.left * ratio,
        cropRect.top * ratio,
        cropRect.width * ratio,
        cropRect.height * ratio,
      );
      final outW = (cropRect.width * ratio).round().clamp(64, 4096);
      final outH = (cropRect.height * ratio).round().clamp(64, 4096);
      final dstRect = Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(fullImg, srcRect, dstRect, Paint());
      final picture = recorder.endRecording();
      final croppedUiImg = await picture.toImage(outW, outH);
      fullImg.dispose();

      final byteData = await croppedUiImg.toByteData(
        format: ui.ImageByteFormat.png,
      );
      croppedUiImg.dispose();
      if (byteData == null) return;

      final tmp = await getTemporaryDirectory();
      final outPath =
          '${tmp.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(
        outPath,
      ).writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (mounted) Navigator.of(context).pop(outPath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('裁切保存失败：$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070C12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF070C12),
        foregroundColor: Colors.white,
        title: Text(
          widget.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _transformCtrl.value = Matrix4.identity(),
            child: const Text('复位', style: TextStyle(color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Builder(
              builder: (ctx) => FilledButton(
                onPressed: _saving || _intrinsicImageSize == null
                    ? null
                    : () {
                        final box =
                            _stageBoundaryKey.currentContext?.findRenderObject()
                                as RenderBox?;
                        if (box != null) {
                          _confirmCrop(box.size);
                        }
                      },
                child: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('完成裁切'),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '已完整展开原图长宽比例 · 单指自由拖动、双指缩放选取区域',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
            Expanded(
              child: _intrinsicImageSize == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final stageSize = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final cropRect = _computeCropRect(stageSize);
                        final imgW = _intrinsicImageSize!.width;
                        final imgH = _intrinsicImageSize!.height;

                        // 按完整原图比例计算初始尺寸：短边刚好贴合取景框，长边完整延伸在框外可见！
                        final baseScale = math.max(
                          cropRect.width / imgW,
                          cropRect.height / imgH,
                        );
                        final dispW = imgW * baseScale;
                        final dispH = imgH * baseScale;

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            // 1. 纯净图像舞台（无遮罩污染，完整长方形原图可任意拖入取景框）
                            ClipRect(
                              child: RepaintBoundary(
                                key: _stageBoundaryKey,
                                child: ColoredBox(
                                  color: const Color(0xFF070C12),
                                  child: InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    clipBehavior: Clip.none,
                                    constrained: false,
                                    minScale: 0.55,
                                    maxScale: 6.0,
                                    boundaryMargin: EdgeInsets.symmetric(
                                      horizontal: stageSize.width * 0.85,
                                      vertical: stageSize.height * 0.85,
                                    ),
                                    child: SizedBox(
                                      width: stageSize.width,
                                      height: stageSize.height,
                                      child: Center(
                                        child: SizedBox(
                                          width: dispW,
                                          height: dispH,
                                          child: Image.file(
                                            File(widget.sourcePath),
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // 2. 半透明暗角镂空遮罩层（框外原图内容清晰可见，不遮挡手势）
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _CropMaskOverlayPainter(
                                  cropRect: cropRect,
                                  circular: widget.circularMask,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropMaskOverlayPainter extends CustomPainter {
  final Rect cropRect;
  final bool circular;

  const _CropMaskOverlayPainter({
    required this.cropRect,
    required this.circular,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(circular ? cropRect.width / 2 : 20);
    final rrect = RRect.fromRectAndRadius(cropRect, radius);

    // 框外 58% 柔和压暗，完整露出底层长方形原图剩余部分
    final maskPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rrect);
    canvas.drawPath(maskPath, Paint()..color = const Color(0x94000000));

    // 三分构图细辅助线
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 2; i++) {
      final dx = cropRect.left + cropRect.width * (i / 3);
      final dy = cropRect.top + cropRect.height * (i / 3);
      canvas.drawLine(
        Offset(dx, cropRect.top),
        Offset(dx, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, dy),
        Offset(cropRect.right, dy),
        gridPaint,
      );
    }

    // 亮白取景框描边
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CropMaskOverlayPainter oldDelegate) {
    return oldDelegate.cropRect != cropRect || oldDelegate.circular != circular;
  }
}
