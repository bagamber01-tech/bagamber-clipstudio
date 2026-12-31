import '../media_engine/ass_subtitle_writer.dart';
import 'ai_models.dart';

/// Zero-key offline heuristic hook finder producing ranked 60s+ full-context segments
/// from local transcript density or evenly spaced chapters when no AI key is configured.
class HookOfflineFallback {
  const HookOfflineFallback();

  static const List<String> _hookWords = <String>[
    'secret',
    'mistake',
    'truth',
    'stop',
    'never',
    'why',
    'how',
    'important',
    'best',
    'viral',
    'shock',
    'tip',
    'story',
    'lesson',
    'money',
    'warning',
  ];

  List<ViralHookSuggestion> generate({
    required double totalDurationSec,
    required double targetLengthSec,
    required int count,
    required List<TimedCaptionCue> cues,
  }) {
    final safeTotal = totalDurationSec <= 5 ? targetLengthSec : totalDurationSec;
    final clipLen = targetLengthSec.clamp(15.0, safeTotal);
    final maxCount = count.clamp(1, 12);
    if (cues.isEmpty) {
      return _evenlySpaced(safeTotal, clipLen, maxCount);
    }

    final step = (clipLen * 0.65).clamp(15.0, 90.0);
    final scored = <ViralHookSuggestion>[];
    var idx = 0;
    for (double start = 0; start + 10.0 < safeTotal; start += step) {
      final end = (start + clipLen).clamp(start + 10.0, safeTotal);
      final windowCues = cues.where((c) => c.endSec >= start && c.startSec <= end).toList();
      final text = windowCues.map((c) => c.text).join(' ');
      final score = _scoreText(text, windowCues.length);
      final lead = windowCues.isNotEmpty
          ? windowCues.first.text.split(' ').take(8).join(' ')
          : 'Highlight Clip ${idx + 1}';
      scored.add(
        ViralHookSuggestion(
          id: 'offline_${idx++}',
          title: lead,
          startSec: start,
          endSec: end,
          score: score,
          reasoning: 'Offline heuristic: speech density + high-retention keywords.',
          hookBannerText: lead,
          captionText: '$lead — Watch till the end!',
          hashtags: const <String>['#shorts', '#reels', '#viral', '#clips'],
        ),
      );
      if (end >= safeTotal) break;
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(maxCount).toList();
  }

  int _scoreText(String raw, int cueCount) {
    final low = raw.toLowerCase();
    var hits = 0;
    for (final w in _hookWords) {
      if (low.contains(w)) hits++;
    }
    final questionBonus = raw.contains('?') ? 8 : 0;
    final densityBonus = (cueCount * 2).clamp(0, 20);
    return (55 + hits * 6 + questionBonus + densityBonus).clamp(40, 96);
  }

  List<ViralHookSuggestion> _evenlySpaced(double total, double len, int count) {
    final out = <ViralHookSuggestion>[];
    final maxStart = (total - len).clamp(0.0, total);
    final actualCount = total <= len ? 1 : count;
    for (var i = 0; i < actualCount; i++) {
      final start = actualCount == 1 ? 0.0 : (maxStart * i / (actualCount - 1));
      final end = (start + len).clamp(start + 5.0, total);
      out.add(
        ViralHookSuggestion(
          id: 'chapter_$i',
          title: 'Highlight Segment ${i + 1}',
          startSec: start,
          endSec: end,
          score: (88 - i * 4).clamp(50, 90),
          reasoning: 'Offline chapter split (add subtitles or AI key for transcript analysis).',
          hookBannerText: 'Wait for this moment',
          captionText: 'Highlight #${i + 1} — Save & share!',
          hashtags: const <String>['#shorts', '#reels', '#tiktok'],
        ),
      );
    }
    return out;
  }
}
