import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

/// 纯 Flutter 丝滑图片自由缩放与裁切页（支持 1:1 圆形/圆角头像裁切 与 屏幕比例壁纸裁切）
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
  final GlobalKey _cropBoundaryKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();
  bool _saving = false;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmCrop() async {
    setState(() => _saving = true);
    try {
      final boundary =
          _cropBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final ui.Image img = await boundary.toImage(pixelRatio: 2.5);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;

      final tmp = await getTemporaryDirectory();
      final outPath =
          '${tmp.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(outPath).writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      if (mounted) Navigator.of(context).pop(outPath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('裁切保存失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1218),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1218),
        foregroundColor: Colors.white,
        title: Text(
          widget.title,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        actions: [
          TextButton(
            onPressed: () => _transformCtrl.value = Matrix4.identity(),
            child: const Text('重置', style: TextStyle(color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _saving ? null : _confirmCrop,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('完成裁切'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '双指缩放或单指拖动调整画面区域',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AspectRatio(
                    aspectRatio: widget.aspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            widget.circularMask ? 999 : 18,
                          ),
                          child: RepaintBoundary(
                            key: _cropBoundaryKey,
                            child: ColoredBox(
                              color: Colors.black,
                              child: InteractiveViewer(
                                transformationController: _transformCtrl,
                                minScale: 1.0,
                                maxScale: 6.0,
                                boundaryMargin: const EdgeInsets.all(180),
                                child: SizedBox.expand(
                                  child: Image.file(
                                    File(widget.sourcePath),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                widget.circularMask ? 999 : 18,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.85),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
