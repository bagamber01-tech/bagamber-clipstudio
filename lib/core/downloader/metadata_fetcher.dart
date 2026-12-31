import 'dart:convert';

import '../security/engine_runtime.dart';
import 'ytdlp_args_builder.dart';

/// Parsed video info returned by yt-dlp `--dump-single-json`.
class VideoMetadata {
  const VideoMetadata({
    required this.url,
    required this.title,
    this.durationSec,
    this.thumbnailUrl,
    this.directVideoUrl,
    this.subtitleUrls = const <String, String>{},
  });

  final String url;
  final String title;
  final double? durationSec;
  final String? thumbnailUrl;
  final String? directVideoUrl;
  final Map<String, String> subtitleUrls;
}

/// Fetches metadata/subtitles and caches resolved stream URLs for batch clipping.
class MetadataFetcher {
  MetadataFetcher({
    required this.runtime,
    YtDlpArgsBuilder? argsBuilder,
  }) : _argsBuilder = argsBuilder ?? const YtDlpArgsBuilder();

  final EngineRuntime runtime;
  final YtDlpArgsBuilder _argsBuilder;
  final Map<String, (DateTime, VideoMetadata)> _cache = <String, (DateTime, VideoMetadata)>{};
  static const Duration _cacheTtl = Duration(minutes: 20);

  Future<VideoMetadata?> fetch(
    String url, {
    String? cookiesFilePath,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final hit = _cache[url];
      if (hit != null && DateTime.now().difference(hit.$1) < _cacheTtl) {
        return hit.$2;
      }
    }
    final args = _argsBuilder.buildMetadataArgs(
      url: url,
      cookiesFilePath: cookiesFilePath,
      jsRuntimePath: runtime.cachedStatus?.qjsExecutable,
    );
    final res = await runtime.runYtDlp(
      jobId: 'meta_${url.hashCode}',
      args: args,
      timeout: const Duration(seconds: 25),
    );
    if (!res.isSuccess) return null;
    final parsed = parseMetadataJson(url, res.output);
    if (parsed != null) {
      _cache[url] = (DateTime.now(), parsed);
    }
    return parsed;
  }

  void clearCache() => _cache.clear();

  /// Pure JSON parser extracting title, duration, thumbnail, direct URL, and subtitle links.
  static VideoMetadata? parseMetadataJson(String sourceUrl, String rawOutput) {
    final start = rawOutput.indexOf('{');
    final end = rawOutput.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    try {
      final decoded = jsonDecode(rawOutput.substring(start, end + 1));
      if (decoded is! Map<String, Object?>) return null;
      final title = (decoded['title'] as String?)?.trim() ?? 'Video';
      final duration = (decoded['duration'] as num?)?.toDouble();
      final thumb = decoded['thumbnail'] as String?;
      final direct = _pickBestProgressiveUrl(decoded);
      final subs = _extractSubtitleUrls(decoded);
      return VideoMetadata(
        url: sourceUrl,
        title: title.isEmpty ? 'Video' : title,
        durationSec: duration,
        thumbnailUrl: thumb,
        directVideoUrl: direct,
        subtitleUrls: subs,
      );
    } catch (_) {
      return null;
    }
  }

  static String? _pickBestProgressiveUrl(Map<String, Object?> json) {
    final direct = json['url'];
    if (direct is String && direct.startsWith('http')) return direct;
    final formats = json['formats'];
    if (formats is! List) return null;
    String? bestUrl;
    var bestHeight = 0;
    for (final item in formats) {
      if (item is! Map<String, Object?>) continue;
      final vcodec = (item['vcodec'] as String?) ?? 'none';
      final acodec = (item['acodec'] as String?) ?? 'none';
      final u = item['url'];
      if (vcodec == 'none' || acodec == 'none' || u is! String) continue;
      final h = (item['height'] as num?)?.toInt() ?? 0;
      if (h <= 1080 && h >= bestHeight) {
        bestHeight = h;
        bestUrl = u;
      }
    }
    return bestUrl;
  }

  static Map<String, String> _extractSubtitleUrls(Map<String, Object?> json) {
    final out = <String, String>{};
    for (final key in const <String>['subtitles', 'automatic_captions']) {
      final map = json[key];
      if (map is! Map<String, Object?>) continue;
      for (final entry in map.entries) {
        if (out.containsKey(entry.key)) continue;
        final list = entry.value;
        if (list is! List) continue;
        for (final track in list) {
          if (track is! Map<String, Object?>) continue;
          final ext = track['ext'] as String?;
          final u = track['url'] as String?;
          if ((ext == 'vtt' || ext == 'json3') && u is String && u.startsWith('https://')) {
            out[entry.key] = u;
            break;
          }
        }
      }
    }
    return out;
  }
}
