import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/common.dart';

class CroppedImageResult {
  const CroppedImageResult(this.path, this.mimeType);
  final String path;
  final String mimeType;
}

/// Fullscreen pure-Flutter crop & 90° rotate page (zero native Activity risk).
Future<CroppedImageResult?> showImageCropScreen(
  BuildContext context, {
  required String imagePath,
  String? mimeType,
  required bool aiOnline,
}) =>
    Navigator.of(context).push<CroppedImageResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _ImageCropScreen(
          imagePath: imagePath,
          mimeType: mimeType,
          aiOnline: aiOnline,
        ),
      ),
    );

class _ImageCropScreen extends StatefulWidget {
  const _ImageCropScreen({
    required this.imagePath,
    this.mimeType,
    required this.aiOnline,
  });

  final String imagePath;
  final String? mimeType;
  final bool aiOnline;

  @override
  State<_ImageCropScreen> createState() => _ImageCropScreenState();
}

enum _Handle { none, topLeft, topRight, bottomLeft, bottomRight, move }

class _ImageCropScreenState extends State<_ImageCropScreen> {
  ui.Image? _image;
  int _quarterTurns = 0; // 0, 1, 2, 3 (clockwise 90 deg)
  // Normalized crop rectangle in rotated display space [0..1]
  Rect _crop = const Rect.fromLTRB(0.04, 0.04, 0.96, 0.96);
  bool _edited = false;
  bool _saving = false;
  String? _loadError;

  _Handle _dragHandle = _Handle.none;
  Offset _lastFocal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(bytes, completer.complete);
      final img = await completer.future;
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => _image = img);
    } catch (_) {
      if (mounted) setState(() => _loadError = 'ဓာတ်ပုံ ဖွင့်မရပါ');
    }
  }

  double get _displayWidth {
    final img = _image;
    if (img == null) return 1;
    return _quarterTurns.isOdd ? img.height.toDouble() : img.width.toDouble();
  }

  double get _displayHeight {
    final img = _image;
    if (img == null) return 1;
    return _quarterTurns.isOdd ? img.width.toDouble() : img.height.toDouble();
  }

  void _rotate90() {
    HapticFeedback.selectionClick();
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      _crop = const Rect.fromLTRB(0.04, 0.04, 0.96, 0.96);
      _edited = _quarterTurns != 0;
    });
  }

  void _resetCrop() {
    HapticFeedback.selectionClick();
    setState(() {
      _crop = const Rect.fromLTRB(0.0, 0.0, 1.0, 1.0);
      _edited = _quarterTurns != 0;
    });
  }

  String _guessMime() {
    if (widget.mimeType != null && widget.mimeType!.isNotEmpty) {
      return widget.mimeType!;
    }
    final lower = widget.imagePath.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _confirm({required bool useFull}) async {
    if (_saving) return;
    final img = _image;
    final noTransform =
        _quarterTurns == 0 && (useFull || (!_edited && _crop.width > 0.91 && _crop.height > 0.91));
    if (img == null || noTransform) {
      Navigator.of(context).pop(CroppedImageResult(widget.imagePath, _guessMime()));
      return;
    }

    setState(() => _saving = true);
    try {
      final dw = _displayWidth;
      final dh = _displayHeight;
      final rect = useFull ? const Rect.fromLTRB(0, 0, 1, 1) : _crop;

      final cropLeft = rect.left * dw;
      final cropTop = rect.top * dh;
      final cropW = math.max(32.0, rect.width * dw);
      final cropH = math.max(32.0, rect.height * dh);

      // Cap max dimension at 2048px for sharp OCR with reasonable file size.
      final scale = math.min(1.0, 2048.0 / math.max(cropW, cropH));
      final outW = math.max(1, (cropW * scale).round());
      final outH = math.max(1, (cropH * scale).round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(scale, scale);
      canvas.translate(-cropLeft, -cropTop);

      // Apply clockwise rotation so (0..dw, 0..dh) holds the upright image.
      switch (_quarterTurns) {
        case 1:
          canvas.translate(dw, 0);
          canvas.rotate(math.pi / 2);
        case 2:
          canvas.translate(dw, dh);
          canvas.rotate(math.pi);
        case 3:
          canvas.translate(0, dh);
          canvas.rotate(-math.pi / 2);
      }

      canvas.drawImage(
        img,
        Offset.zero,
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final rendered = await picture.toImage(outW, outH);
      final byteData =
          await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();
      picture.dispose();

      if (byteData == null) {
        throw StateError('Failed to encode cropped image');
      }
      final tmp = await getTemporaryDirectory();
      final outFile = File(
        '${tmp.path}/rb_crop_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(
        Uint8List.view(byteData.buffer, byteData.offsetInBytes, byteData.lengthInBytes),
        flush: true,
      );
      if (!mounted) return;
      Navigator.of(context).pop(CroppedImageResult(outFile.path, 'image/png'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(CroppedImageResult(widget.imagePath, _guessMime()));
    }
  }

  _Handle _hitTest(Offset pos, Rect imageRect) {
    final box = Rect.fromLTRB(
      imageRect.left + _crop.left * imageRect.width,
      imageRect.top + _crop.top * imageRect.height,
      imageRect.left + _crop.right * imageRect.width,
      imageRect.top + _crop.bottom * imageRect.height,
    );
    const r = 34.0;
    if ((pos - box.topLeft).distance <= r) return _Handle.topLeft;
    if ((pos - box.topRight).distance <= r) return _Handle.topRight;
    if ((pos - box.bottomLeft).distance <= r) return _Handle.bottomLeft;
    if ((pos - box.bottomRight).distance <= r) return _Handle.bottomRight;
    if (box.contains(pos)) return _Handle.move;
    return _Handle.none;
  }

  void _onPanUpdate(Offset pos, Rect imageRect) {
    if (_dragHandle == _Handle.none) return;
    final dx = (pos.dx - _lastFocal.dx) / imageRect.width;
    final dy = (pos.dy - _lastFocal.dy) / imageRect.height;
    _lastFocal = pos;

    const minSize = 0.14;
    var l = _crop.left;
    var t = _crop.top;
    var r = _crop.right;
    var b = _crop.bottom;

    switch (_dragHandle) {
      case _Handle.topLeft:
        l = (l + dx).clamp(0.0, r - minSize);
        t = (t + dy).clamp(0.0, b - minSize);
      case _Handle.topRight:
        r = (r + dx).clamp(l + minSize, 1.0);
        t = (t + dy).clamp(0.0, b - minSize);
      case _Handle.bottomLeft:
        l = (l + dx).clamp(0.0, r - minSize);
        b = (b + dy).clamp(t + minSize, 1.0);
      case _Handle.bottomRight:
        r = (r + dx).clamp(l + minSize, 1.0);
        b = (b + dy).clamp(t + minSize, 1.0);
      case _Handle.move:
        final w = r - l;
        final h = b - t;
        l = (l + dx).clamp(0.0, 1.0 - w);
        t = (t + dy).clamp(0.0, 1.0 - h);
        r = l + w;
        b = t + h;
      case _Handle.none:
        return;
    }

    setState(() {
      _crop = Rect.fromLTRB(l, t, r, b);
      _edited = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rb;
    return Scaffold(
      backgroundColor: const Color(0xFF141210),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141210),
        foregroundColor: Colors.white,
        title: Text(
          '✂️ ဖတ်ချင်တဲ့စာပိုဒ်ကို ဘောင်ဆွဲရွေးပါ',
          style: mm(14, weight: FontWeight.w700, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: '၉၀° လှည့်ရန်',
            onPressed: _saving ? null : _rotate90,
            icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
          ),
          IconButton(
            tooltip: 'အပြည့်ပြန်ထားရန်',
            onPressed: _saving ? null : _resetCrop,
            icon: const Icon(Icons.crop_free_rounded, color: Colors.white70),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.aiOnline
                      ? '✨ Gemini Vision OCR • စာပိုဒ်ကိုပဲ ဘောင်ဆွဲဖြတ်ရင် ပိုတိကျပါတယ်'
                      : '📱 Offline OCR • ဘေးကလက်ရေး/ပုံတွေဖယ်ပြီး စာပိုဒ်ကိုပဲ ဘောင်ဆွဲဖြတ်ပါ',
                  textAlign: TextAlign.center,
                  style: mm(12, color: Colors.white70, height: 1.45),
                ),
              ),
            ),
            Expanded(
              child: _loadError != null
                  ? Center(
                      child: Text(
                        _loadError!,
                        style: mm(15, color: Colors.white70),
                      ),
                    )
                  : _image == null
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.orange),
                        )
                      : LayoutBuilder(
                          builder: (ctx, box) {
                            const pad = 16.0;
                            final availW = math.max(1.0, box.maxWidth - pad * 2);
                            final availH = math.max(1.0, box.maxHeight - pad * 2);
                            final imgAspect = _displayWidth / _displayHeight;
                            final boxAspect = availW / availH;

                            late final double drawW, drawH;
                            if (imgAspect > boxAspect) {
                              drawW = availW;
                              drawH = availW / imgAspect;
                            } else {
                              drawH = availH;
                              drawW = availH * imgAspect;
                            }
                            final imageRect = Rect.fromLTWH(
                              (box.maxWidth - drawW) / 2,
                              (box.maxHeight - drawH) / 2,
                              drawW,
                              drawH,
                            );

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (d) {
                                _dragHandle =
                                    _hitTest(d.localPosition, imageRect);
                                _lastFocal = d.localPosition;
                              },
                              onPanUpdate: (d) =>
                                  _onPanUpdate(d.localPosition, imageRect),
                              onPanEnd: (_) => _dragHandle = _Handle.none,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fromRect(
                                    rect: imageRect,
                                    child: RotatedBox(
                                      quarterTurns: _quarterTurns,
                                      child: RawImage(
                                        image: _image,
                                        fit: BoxFit.fill,
                                      ),
                                    ),
                                  ),
                                  CustomPaint(
                                    painter: _CropOverlayPainter(
                                      imageRect: imageRect,
                                      crop: _crop,
                                      accent: c.primary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              color: const Color(0xFF1E1B18),
              child: Row(
                children: [
                  Expanded(
                    child: RbButton(
                      label: '📄 စာမျက်နှာအပြည့်',
                      height: 50,
                      fontSize: 13,
                      color: const Color(0xFF332E29),
                      foreground: Colors.white,
                      onTap: _saving ? null : () => _confirm(useFull: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: RbButton(
                      label: _saving ? '⏳ ဖြတ်နေပါတယ်...' : '✂️ ဖြတ်ပြီးဖတ်မယ်',
                      height: 50,
                      fontSize: 14,
                      onTap: _saving ? null : () => _confirm(useFull: false),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter({
    required this.imageRect,
    required this.crop,
    required this.accent,
  });

  final Rect imageRect;
  final Rect crop;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTRB(
      imageRect.left + crop.left * imageRect.width,
      imageRect.top + crop.top * imageRect.height,
      imageRect.left + crop.right * imageRect.width,
      imageRect.top + crop.bottom * imageRect.height,
    );

    // Dim area outside crop box
    final dim = Paint()..color = const Color(0x99000000);
    final path = Path()
      ..addRect(imageRect)
      ..addRect(box)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, dim);

    // Subtle rule-of-thirds grid
    final grid = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      final gx = box.left + box.width * i / 3;
      final gy = box.top + box.height * i / 3;
      canvas.drawLine(Offset(gx, box.top), Offset(gx, box.bottom), grid);
      canvas.drawLine(Offset(box.left, gy), Offset(box.right, gy), grid);
    }

    // Crisp orange border
    canvas.drawRect(
      box,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Large kid/parent-friendly corner handles
    final handleFill = Paint()..color = accent;
    final handleBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final pt in [
      box.topLeft,
      box.topRight,
      box.bottomLeft,
      box.bottomRight,
    ]) {
      canvas.drawCircle(pt, 11, handleFill);
      canvas.drawCircle(pt, 11, handleBorder);
    }
  }

  @override
  bool shouldRepaint(_CropOverlayPainter old) =>
      old.crop != crop || old.imageRect != imageRect;
}
