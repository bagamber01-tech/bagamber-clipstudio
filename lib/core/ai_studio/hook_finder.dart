import '../media_engine/ass_subtitle_writer.dart';
import 'ai_models.dart';
import 'hook_cue_snapper.dart';
import 'hook_offline_fallback.dart';
import 'llm_json_parser.dart';
import 'provider_llm.dart';
import 'transcript_provider.dart';

/// Orchestrates 60s+ full-context viral hook discovery with safe offline fallback.
class HookFinder {
  const HookFinder({
    HookOfflineFallback? fallback,
    LlmJsonParser? parser,
    HookCueSnapper? snapper,
  })  : _fallback = fallback ?? const HookOfflineFallback(),
        _parser = parser ?? const LlmJsonParser(),
        _snapper = snapper ?? const HookCueSnapper();

  final HookOfflineFallback _fallback;
  final LlmJsonParser _parser;
  final HookCueSnapper _snapper;

  Future<(List<ViralHookSuggestion> hooks, bool usedFallback)> findHooks({
    required double totalDurationSec,
    required double targetLengthSec,
    required int count,
    required List<TimedCaptionCue> cues,
    required LlmClient llm,
    required TranscriptProvider transcriptProvider,
  }) async {
    final safeTotal = totalDurationSec <= 5 ? targetLengthSec : totalDurationSec;
    if (llm.isConfigured && cues.isNotEmpty) {
      final transcript = transcriptProvider.toTimestampedText(cues);
      final trimmed = transcript.length > 24000 ? transcript.substring(0, 24000) : transcript;
      final prompt = '''
You are a short-form viral video editor. Analyze the timestamped transcript below and return the top $count high-retention segments targeting ~$targetLengthSec seconds (60s+ full context when requested).
Return ONLY a JSON array:
[{"start":0,"end":60,"title":"Short catchy title","score":92,"reason":"Why it retains viewers","banner":"Top hook banner text","caption":"Ready-to-post description","hashtags":["#shorts","#viral"]}]

Transcript (duration ${safeTotal.toStringAsFixed(0)}s):
$trimmed
''';
      final raw = await llm.complete(prompt);
      if (raw != null && raw.isNotEmpty) {
        final parsed = _parser.parseHooks(raw, maxDurationSec: safeTotal, maxCount: count);
        if (parsed.isNotEmpty) {
          return (_snapper.snapAll(parsed, cues), false);
        }
      }
    }
    final offline = _fallback.generate(
      totalDurationSec: safeTotal,
      targetLengthSec: targetLengthSec,
      count: count,
      cues: cues,
    );
    return (_snapper.snapAll(offline, cues), true);
  }
}
