import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Renders Hook Banners and Text Watermarks into transparent PNG bytes using Flutter's
/// HarfBuzz/Skia text shaping (full Urdu, Arabic, Hindi, and emoji support; zero drawtext).
class OverlayPngRenderer {
  const OverlayPngRenderer();

  Future<Uint8List> renderHookBannerPng({
    required String text,
    required Color backgroundColor,
    required Color textColor,
    required String fontFamily,
    required bool isRtl,
    double maxWidth = 920,
    double fontSize = 40,
  }) async {
    const padX = 32.0;
    const padY = 18.0;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: textColor,
          height: 1.25,
        ),
      ),
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: maxWidth - (padX * 2));

    final w = (tp.width + padX * 2).ceil().clamp(64, maxWidth.ceil());
    final h = (tp.height + padY * 2).ceil().clamp(48, 420);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final rect = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      const ui.Radius.circular(20),
    );
    canvas.drawRRect(rect, ui.Paint()..color = backgroundColor);
    tp.paint(canvas, ui.Offset((w - tp.width) / 2, (h - tp.height) / 2));
    final img = await recorder.endRecording().toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<Uint8List> renderTextWatermarkPng({
    required String text,
    required String fontFamily,
    required bool isRtl,
    Color textColor = const Color(0xFFFFFFFF),
    double fontSize = 36,
  }) async {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: textColor,
          shadows: const <ui.Shadow>[
            ui.Shadow(color: Color(0xAA000000), blurRadius: 8, offset: ui.Offset(1, 2)),
          ],
        ),
      ),
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout(maxWidth: 640);

    final w = (tp.width + 24).ceil().clamp(32, 680);
    final h = (tp.height + 16).ceil().clamp(24, 180);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    tp.paint(canvas, const ui.Offset(12, 8));
    final img = await recorder.endRecording().toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return bytes!.buffer.asUint8List();
  }
}
