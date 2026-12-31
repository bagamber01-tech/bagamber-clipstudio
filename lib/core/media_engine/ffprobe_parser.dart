import 'dart:convert';

import 'media_models.dart';

/// Parses JSON output from `ffprobe -v quiet -print_format json -show_format -show_streams`.
class FfprobeParser {
  const FfprobeParser();

  ProbeResult? parseJson(String rawOutput) {
    final start = rawOutput.indexOf('{');
    final end = rawOutput.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    try {
      final decoded = jsonDecode(rawOutput.substring(start, end + 1));
      if (decoded is! Map<String, Object?>) return null;
      final format = decoded['format'] as Map<String, Object?>?;
      final streams = decoded['streams'];
      var width = 0;
      var height = 0;
      var hasAudio = false;
      var fps = 30.0;
      double? streamStart;

      if (streams is List) {
        for (final s in streams) {
          if (s is! Map<String, Object?>) continue;
          final codecType = s['codec_type'] as String?;
          if (codecType == 'video' && width == 0) {
            width = (s['width'] as num?)?.toInt() ?? 0;
            height = (s['height'] as num?)?.toInt() ?? 0;
            fps = _parseFrameRate(s['avg_frame_rate'] as String?) ??
                _parseFrameRate(s['r_frame_rate'] as String?) ??
                30.0;
            streamStart = _parseDouble(s['start_time']);
          } else if (codecType == 'audio') {
            hasAudio = true;
          }
        }
      }
      final duration = _parseDouble(format?['duration']) ?? 0.0;
      final fmtStart = _parseDouble(format?['start_time']) ?? 0.0;
      final startTime = (streamStart != null && streamStart > 0) ? streamStart : fmtStart;

      if (width <= 0 || height <= 0) return null;
      return ProbeResult(
        durationSec: duration,
        width: width,
        height: height,
        hasAudio: hasAudio,
        startTimeSec: startTime < 0 ? 0 : startTime,
        fps: fps.clamp(1.0, 120.0),
      );
    } catch (_) {
      return null;
    }
  }

  double? _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  double? _parseFrameRate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('/');
    if (parts.length == 2) {
      final numVal = double.tryParse(parts[0]);
      final denVal = double.tryParse(parts[1]);
      if (numVal != null && denVal != null && denVal > 0) {
        return numVal / denVal;
      }
    }
    return double.tryParse(raw);
  }
}
