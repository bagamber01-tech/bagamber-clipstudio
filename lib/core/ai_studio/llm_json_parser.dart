import 'dart:convert';

import 'ai_models.dart';

/// Defensive JSON extractor stripping code fences and bounding hook timestamps safely.
class LlmJsonParser {
  const LlmJsonParser();

  List<ViralHookSuggestion> parseHooks(
    String rawText, {
    required double maxDurationSec,
    int maxCount = 12,
  }) {
    final slice = _extractJsonArray(rawText);
    if (slice == null) return const <ViralHookSuggestion>[];
    try {
      final decoded = jsonDecode(slice);
      if (decoded is! List) return const <ViralHookSuggestion>[];
      final out = <ViralHookSuggestion>[];
      var i = 0;
      for (final item in decoded) {
        if (item is! Map<String, Object?>) continue;
        final start = ((item['start'] as num?)?.toDouble() ?? 0).clamp(0.0, maxDurationSec);
        final end = ((item['end'] as num?)?.toDouble() ?? (start + 60)).clamp(0.0, maxDurationSec);
        if (end <= start + 3.0) continue;
        final rawTags = item['hashtags'];
        final tags = rawTags is List
            ? rawTags.whereType<String>().map((t) => t.trim()).where((t) => t.isNotEmpty).toList()
            : <String>['#shorts', '#viral'];
        final title = ((item['title'] as String?) ?? 'Viral Clip ${i + 1}').trim();
        out.add(
          ViralHookSuggestion(
            id: 'hook_${DateTime.now().microsecondsSinceEpoch}_$i',
            title: title.isEmpty ? 'Viral Clip ${i + 1}' : title,
            startSec: start,
            endSec: end,
            score: ((item['score'] as num?)?.toInt() ?? 80).clamp(1, 100),
            reasoning: ((item['reason'] as String?) ?? 'High-retention segment.').trim(),
            hookBannerText: ((item['banner'] as String?) ?? title).trim(),
            captionText: ((item['caption'] as String?) ?? title).trim(),
            hashtags: tags,
          ),
        );
        i++;
        if (out.length >= maxCount) break;
      }
      out.sort((a, b) => b.score.compareTo(a.score));
      return out;
    } catch (_) {
      return const <ViralHookSuggestion>[];
    }
  }

  String? _extractJsonArray(String raw) {
    final cleaned = raw.replaceAll('```json', '').replaceAll('```', '').trim();
    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']');
    if (start < 0 || end <= start) return null;
    return cleaned.substring(start, end + 1);
  }
}
