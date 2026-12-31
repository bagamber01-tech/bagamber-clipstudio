import 'dart:io';

import 'package:flutter/services.dart';

import '../media_engine/crop_expression_builder.dart';

/// Unified offline face tracker: ML Kit BlazeFace/FSSD on Android;
/// clean center-weighted fallback on desktop (zero fragile C++ ONNX runner glue).
class FaceTracker {
  FaceTracker({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.bagamber.clipstudio/engine');

  final MethodChannel _channel;

  Future<List<FaceTrackSample>> sampleFaces({
    required String videoPath,
    required double startSec,
    required double endSec,
    int sampleCount = 10,
  }) async {
    if (!Platform.isAndroid) {
      return const <FaceTrackSample>[];
    }
    try {
      final raw = await _channel.invokeListMethod<Object?>(
        'sampleFaces',
        <String, Object?>{
          'videoPath': videoPath,
          'startSec': startSec,
          'endSec': endSec,
          'sampleCount': sampleCount.clamp(2, 20),
        },
      );
      if (raw == null) return const <FaceTrackSample>[];
      final out = <FaceTrackSample>[];
      for (final item in raw) {
        if (item is Map) {
          final t = (item['t'] as num?)?.toDouble();
          final cx = (item['cx'] as num?)?.toDouble();
          if (t != null && cx != null) {
            out.add(
              FaceTrackSample(
                timeSec: t,
                centerX: cx.clamp(0.0, 1.0),
                confidence: ((item['conf'] as num?)?.toDouble() ?? 1.0),
              ),
            );
          }
        }
      }
      return out;
    } catch (_) {
      return const <FaceTrackSample>[];
    }
  }
}
