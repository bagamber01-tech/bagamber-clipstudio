import 'media_models.dart';

/// Builds PNG overlay filter stages for Hook Banners and Watermarks.
/// Never uses FFmpeg drawtext so Urdu, Arabic, Hindi, and emojis always render intact.
class OverlayFilterBuilder {
  const OverlayFilterBuilder();

  (String chain, String outLabel) buildHookBannerOverlay({
    required String baseLabel,
    required int hookInputIndex,
    required int canvasWidth,
    required int canvasHeight,
    required double durationSec,
    required String outLabel,
  }) {
    final maxW = (canvasWidth * 0.88).round();
    final topY = (canvasHeight * 0.08).round();
    final clampedDur = durationSec.clamp(0.5, 3600.0).toStringAsFixed(2);
    final chain =
        '[$hookInputIndex:v]scale=$maxW:-1:flags=lanczos[hk_s];'
        '[$baseLabel][hk_s]overlay=(W-w)/2:$topY:enable=\'between(t,0,$clampedDur)\'[$outLabel]';
    return (chain, outLabel);
  }

  (String chain, String outLabel) buildWatermarkOverlay({
    required String baseLabel,
    required int wmInputIndex,
    required int canvasWidth,
    required WatermarkPosition position,
    required double opacity,
    required double scaleFraction,
    required String outLabel,
  }) {
    final targetW = (canvasWidth * scaleFraction.clamp(0.05, 0.35)).round();
    final alpha = opacity.clamp(0.1, 1.0).toStringAsFixed(2);
    final coords = _coordsFor(position);
    final chain =
        '[$wmInputIndex:v]scale=$targetW:-1:flags=lanczos,format=rgba,'
        'colorchannelmixer=aa=$alpha[wm_s];'
        '[$baseLabel][wm_s]overlay=${coords.$1}:${coords.$2}[$outLabel]';
    return (chain, outLabel);
  }

  (String, String) _coordsFor(WatermarkPosition pos) => switch (pos) {
        WatermarkPosition.topLeft => ('36', '36'),
        WatermarkPosition.topCenter => ('(W-w)/2', '36'),
        WatermarkPosition.topRight => ('W-w-36', '36'),
        WatermarkPosition.bottomLeft => ('36', 'H-h-180'),
        WatermarkPosition.bottomCenter => ('(W-w)/2', 'H-h-180'),
        WatermarkPosition.bottomRight => ('W-w-36', 'H-h-180'),
      };
}
