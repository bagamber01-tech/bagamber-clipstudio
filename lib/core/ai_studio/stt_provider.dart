import '../media_engine/ass_subtitle_writer.dart';
import '../media_engine/media_models.dart';
import 'ai_models.dart';

/// Audio-to-Text transcription result returned by a configured STT adapter.
class SttTranscriptionResult {
  const SttTranscriptionResult.success(this.cues)
      : errorMessage = null,
        isConfigured = true;

  const SttTranscriptionResult.unconfigured(this.errorMessage)
      : cues = const <TimedCaptionCue>[],
        isConfigured = false;

  const SttTranscriptionResult.failure(this.errorMessage)
      : cues = const <TimedCaptionCue>[],
        isConfigured = true;

  final List<TimedCaptionCue> cues;
  final bool isConfigured;
  final String? errorMessage;

  bool get isSuccess => errorMessage == null && cues.isNotEmpty;
}

/// Dedicated Audio-to-Text contract for local videos and subtitle-less links
/// (Groq Whisper, OpenAI Whisper, or Gemini multimodal audio upload).
abstract class SttProvider {
  AiProviderId get providerId;
  bool get isConfigured;

  Future<SttTranscriptionResult> transcribe({
    required String audioFilePath,
    required CaptionLanguage language,
    Duration timeout = const Duration(minutes: 3),
  });
}

/// Default offline placeholder explicitly explaining why STT cannot run without a key.
class UnconfiguredSttProvider implements SttProvider {
  const UnconfiguredSttProvider();

  @override
  AiProviderId get providerId => AiProviderId.offlineHeuristic;

  @override
  bool get isConfigured => false;

  @override
  Future<SttTranscriptionResult> transcribe({
    required String audioFilePath,
    required CaptionLanguage language,
    Duration timeout = const Duration(minutes: 3),
  }) async {
    return const SttTranscriptionResult.unconfigured(
      'Auto-Captions require existing subtitles or a configured STT provider '
      '(Groq Whisper, OpenAI Whisper, or Gemini) in Settings.',
    );
  }
}
