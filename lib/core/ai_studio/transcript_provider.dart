import 'dart:convert';

import 'package:http/http.dart' as http;

import '../media_engine/ass_subtitle_writer.dart';
import '../security/url_validator.dart';

/// Parses WebVTT and YouTube json3 subtitles into sorted [TimedCaptionCue]s.
class TranscriptProvider {
  TranscriptProvider({http.Client? client, UrlValidator? validator})
      : _client = client ?? http.Client(),
        _validator = validator ?? const UrlValidator();

  final http.Client _client;
  final UrlValidator _validator;

  Future<List<TimedCaptionCue>> fetchFromSubtitleUrl(String subtitleUrl) async {
    final check = _validator.validateHttpsEndpoint(subtitleUrl);
    if (!check.isValid) return const <TimedCaptionCue>[];
    try {
      final resp = await _client.get(check.uri!).timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return const <TimedCaptionCue>[];
      final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
      if (body.trimLeft().startsWith('{')) {
        return parseJson3(body);
      }
      return parseVtt(body);
    } catch (_) {
      return const <TimedCaptionCue>[];
    }
  }

  /// Parses WebVTT cue blocks cleanly, stripping inline HTML/position tags.
  List<TimedCaptionCue> parseVtt(String rawVtt) {
    final lines = rawVtt.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final cues = <TimedCaptionCue>[];
    final timeRx = RegExp(
      r'^((?:\d{2}:)?\d{2}:\d{2}\.\d{3})\s+-->\s+((?:\d{2}:)?\d{2}:\d{2}\.\d{3})',
    );
    var i = 0;
    while (i < lines.length) {
      final m = timeRx.firstMatch(lines[i].trim());
      if (m == null) {
        i++;
        continue;
      }
      final start = _parseVttSec(m.group(1)!);
      final end = _parseVttSec(m.group(2)!);
      i++;
      final textLines = <String>[];
      while (i < lines.length && lines[i].trim().isNotEmpty) {
        final cleaned = lines[i].replaceAll(RegExp(r'<[^>]+>'), '').trim();
        if (cleaned.isNotEmpty) textLines.add(cleaned);
        i++;
      }
      final text = textLines.join(' ').trim();
      if (text.isNotEmpty && end > start) {
        if (cues.isEmpty || cues.last.text != text) {
          cues.add(TimedCaptionCue(startSec: start, endSec: end, text: text));
        }
      }
    }
    return cues;
  }

  /// Parses YouTube json3 caption tracks into timed cues.
  List<TimedCaptionCue> parseJson3(String rawJson) {
    final cues = <TimedCaptionCue>[];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, Object?>) return cues;
      final events = decoded['events'];
      if (events is! List) return cues;
      for (final ev in events) {
        if (ev is! Map<String, Object?>) continue;
        final segs = ev['segs'];
        if (segs is! List) continue;
        final startMs = (ev['tStartMs'] as num?)?.toDouble() ?? 0;
        final durMs = (ev['dDurationMs'] as num?)?.toDouble() ?? 2000;
        final text = segs
            .whereType<Map<String, Object?>>()
            .map((s) => (s['utf8'] as String?) ?? '')
            .join('')
            .replaceAll('\n', ' ')
            .trim();
        if (text.isNotEmpty && durMs > 0) {
          cues.add(
            TimedCaptionCue(
              startSec: startMs / 1000.0,
              endSec: (startMs + durMs) / 1000.0,
              text: text,
            ),
          );
        }
      }
    } catch (_) {
      return cues;
    }
    return cues;
  }

  String toTimestampedText(List<TimedCaptionCue> cues) {
    final buf = StringBuffer();
    for (final c in cues) {
      buf.writeln('[${c.startSec.toStringAsFixed(1)}s - ${c.endSec.toStringAsFixed(1)}s] ${c.text}');
    }
    return buf.toString();
  }

  double _parseVttSec(String ts) {
    final parts = ts.split(':');
    if (parts.length == 3) {
      return (double.tryParse(parts[0]) ?? 0) * 3600 +
          (double.tryParse(parts[1]) ?? 0) * 60 +
          (double.tryParse(parts[2]) ?? 0);
    }
    if (parts.length == 2) {
      return (double.tryParse(parts[0]) ?? 0) * 60 + (double.tryParse(parts[1]) ?? 0);
    }
    return 0;
  }
}
