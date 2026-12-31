import '../media_engine/ass_subtitle_writer.dart';
import 'ai_models.dart';

/// Snaps AI-suggested hook start/end timestamps to clean transcript cue boundaries
/// so clips do not start or cut mid-word.
class HookCueSnapper {
  const HookCueSnapper();

  List<ViralHookSuggestion> snapAll(
    List<ViralHookSuggestion> hooks,
    List<TimedCaptionCue> cues, {
    double maxToleranceSec = 6.0,
  }) {
    if (cues.isEmpty) return hooks;
    return hooks.map((h) => _snapOne(h, cues, maxToleranceSec)).toList();
  }

  ViralHookSuggestion _snapOne(
    ViralHookSuggestion hook,
    List<TimedCaptionCue> cues,
    double tol,
  ) {
    var bestStart = hook.startSec;
    var bestStartDiff = tol + 0.01;
    var bestEnd = hook.endSec;
    var bestEndDiff = tol + 0.01;

    for (final c in cues) {
      final sd = (c.startSec - hook.startSec).abs();
      if (sd < bestStartDiff) {
        bestStartDiff = sd;
        bestStart = c.startSec;
      }
      final ed = (c.endSec - hook.endSec).abs();
      if (ed < bestEndDiff) {
        bestEndDiff = ed;
        bestEnd = c.endSec;
      }
    }
    if (bestEnd <= bestStart + 3.0) {
      bestEnd = hook.endSec;
    }
    return ViralHookSuggestion(
      id: hook.id,
      title: hook.title,
      startSec: bestStart,
      endSec: bestEnd,
      score: hook.score,
      reasoning: hook.reasoning,
      hookBannerText: hook.hookBannerText,
      captionText: hook.captionText,
      hashtags: hook.hashtags,
    );
  }
}
