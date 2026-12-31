import '../media_engine/ass_subtitle_writer.dart';
import '../media_engine/media_models.dart';
import 'ai_models.dart';
import 'stt_provider.dart';

/// Resolves captions from platform subtitles first, then configured STT;
/// never silently produces empty captions when neither is available.
class CaptionGenerator {
  const CaptionGenerator({required this._sttProvider});

  final SttProvider _sttProvider;

  Future<CaptionGenerationResult> resolveCaptions({
    required bool hasAudioTrack,
    required List<TimedCaptionCue> existingSubtitleCues,
    required String? extractedAudioPath,
    required CaptionLanguage language,
  }) async {
    if (existingSubtitleCues.isNotEmpty) {
      return CaptionGenerationResult(
        cues: existingSubtitleCues,
        language: language,
      );
    }
    if (!hasAudioTrack) {
      return CaptionGenerationResult(
        cues: const <TimedCaptionCue>[],
        language: language,
        unavailableReason: CaptionsUnavailableReason.noAudioTrack,
        userMessage: 'No audio track detected — auto-captions are unavailable for this video.',
      );
    }
    if (!_sttProvider.isConfigured || extractedAudioPath == null || extractedAudioPath.isEmpty) {
      return CaptionGenerationResult(
        cues: const <TimedCaptionCue>[],
        language: language,
        unavailableReason: CaptionsUnavailableReason.noSubtitlesOrSttProvider,
        userMessage:
            'Auto-Captions require existing subtitles or a configured STT provider '
            '(Groq Whisper, OpenAI Whisper, or Gemini) in Settings.',
      );
    }
    final res = await _sttProvider.transcribe(
      audioFilePath: extractedAudioPath,
      language: language,
    );
    if (!res.isSuccess) {
      return CaptionGenerationResult(
        cues: const <TimedCaptionCue>[],
        language: language,
        unavailableReason: res.isConfigured
            ? CaptionsUnavailableReason.sttRequestFailed
            : CaptionsUnavailableReason.noSubtitlesOrSttProvider,
        userMessage: res.errorMessage ?? 'Speech transcription failed.',
      );
    }
    return CaptionGenerationResult(cues: res.cues, language: language);
  }
}
