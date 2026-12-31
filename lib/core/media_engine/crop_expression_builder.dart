/// Sampled normalized horizontal face center (0.0 left .. 1.0 right) at [timeSec].
class FaceTrackSample {
  const FaceTrackSample({
    required this.timeSec,
    required this.centerX,
    this.confidence = 1.0,
  });

  final double timeSec;
  final double centerX;
  final double confidence;
}

/// Converts sampled face positions into smooth piecewise FFmpeg crop X expressions.
class CropExpressionBuilder {
  const CropExpressionBuilder();

  /// Returns a safe FFmpeg crop X expression operating on scaled input width `iw` and target `cropW`.
  String buildCropXExpr({
    required List<FaceTrackSample> samples,
    required double clipStartSec,
    required int cropWidth,
  }) {
    if (samples.isEmpty) return '(iw-$cropWidth)/2';
    final sorted = List<FaceTrackSample>.from(samples)
      ..sort((a, b) => a.timeSec.compareTo(b.timeSec));

    // Exponential smoothing prevents jittery horizontal camera whipping.
    final smoothed = <FaceTrackSample>[];
    var prevCx = sorted.first.centerX.clamp(0.0, 1.0);
    for (final s in sorted) {
      final nextCx = (prevCx * 0.65) + (s.centerX.clamp(0.0, 1.0) * 0.35);
      prevCx = nextCx;
      smoothed.add(
        FaceTrackSample(
          timeSec: (s.timeSec - clipStartSec).clamp(0.0, 36000.0),
          centerX: nextCx,
          confidence: s.confidence,
        ),
      );
    }

    // Build nested if(lt(t,T),X_i,...) expression capped to <= 16 segments for FFmpeg parser safety.
    final step = (smoothed.length / 16).ceil().clamp(1, smoothed.length);
    final reduced = <FaceTrackSample>[];
    for (var i = 0; i < smoothed.length; i += step) {
      reduced.add(smoothed[i]);
    }
    if (reduced.length == 1) {
      final cx = reduced.first.centerX.toStringAsFixed(3);
      return 'clip(iw*$cx-$cropWidth/2,0,iw-$cropWidth)';
    }

    var expr = 'clip(iw*${reduced.last.centerX.toStringAsFixed(3)}-$cropWidth/2,0,iw-$cropWidth)';
    for (var i = reduced.length - 2; i >= 0; i--) {
      final tEnd = reduced[i + 1].timeSec.toStringAsFixed(2);
      final cx = reduced[i].centerX.toStringAsFixed(3);
      expr = 'if(lt(t,$tEnd),clip(iw*$cx-$cropWidth/2,0,iw-$cropWidth),$expr)';
    }
    return expr;
  }
}
