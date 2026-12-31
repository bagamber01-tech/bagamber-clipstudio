import '../media_engine/ass_subtitle_writer.dart';
import '../media_engine/media_models.dart';

/// Supported BYOK AI / STT providers (offline heuristic requires zero key).
enum AiProviderId {
  offlineHeuristic('offline', 'Offline Heuristic (No Key)'),
  gemini('gemini', 'Google Gemini'),
  openai('openai', 'OpenAI'),
  groq('groq', 'Groq Whisper / LLM'),
  customHttps('custom', 'Custom OpenAI-Compatible');

  const AiProviderId(this.id, this.label);
  final String id;
  final String label;
}

/// Viral clip suggestion returned by the 60s+ Full-Context Hook Finder.
class ViralHookSuggestion {
  const ViralHookSuggestion({
    required this.id,
    required this.title,
    required this.startSec,
    required this.endSec,
    required this.score,
    required this.reasoning,
    required this.hookBannerText,
    required this.captionText,
    required this.hashtags,
  });

  final String id;
  final String title;
  final double startSec;
  final double endSec;
  final int score;
  final String reasoning;
  final String hookBannerText;
  final String captionText;
  final List<String> hashtags;

  double get durationSec => (endSec - startSec).clamp(0, 36000);
}

/// Reason why Auto-Captions could not be generated transparently.
enum CaptionsUnavailableReason {
  none,
  noAudioTrack,
  noSubtitlesOrSttProvider,
  sttRequestFailed,
}

/// Result produced by CaptionGenerator.
class CaptionGenerationResult {
  const CaptionGenerationResult({
    required this.cues,
    required this.language,
    this.unavailableReason = CaptionsUnavailableReason.none,
    this.userMessage,
  });

  final List<TimedCaptionCue> cues;
  final CaptionLanguage language;
  final CaptionsUnavailableReason unavailableReason;
  final String? userMessage;

  bool get isAvailable =>
      cues.isNotEmpty && unavailableReason == CaptionsUnavailableReason.none;
}
