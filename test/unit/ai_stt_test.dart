import 'package:bagamber_clipstudio/core/ai_studio/ai_models.dart';
import 'package:bagamber_clipstudio/core/ai_studio/caption_generator.dart';
import 'package:bagamber_clipstudio/core/ai_studio/stt_provider.dart';
import 'package:bagamber_clipstudio/core/media_engine/ass_subtitle_writer.dart';
import 'package:bagamber_clipstudio/core/media_engine/media_models.dart';
import 'package:bagamber_clipstudio/core/updater/update_checker.dart';
import 'package:bagamber_clipstudio/core/updater/update_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CaptionGenerator explains explicitly when offline with no subtitles', () async {
    const generator = CaptionGenerator(sttProvider: UnconfiguredSttProvider());
    final res = await generator.resolveCaptions(
      hasAudioTrack: true,
      existingSubtitleCues: const <TimedCaptionCue>[],
      extractedAudioPath: '/tmp/audio.mp3',
      language: CaptionLanguage.english,
    );
    expect(res.isAvailable, isFalse);
    expect(res.unavailableReason, CaptionsUnavailableReason.noSubtitlesOrSttProvider);
    expect(res.userMessage, contains('STT provider'));
  });

  test('CaptionGenerator uses existing subtitles without requiring STT', () async {
    const generator = CaptionGenerator(sttProvider: UnconfiguredSttProvider());
    final res = await generator.resolveCaptions(
      hasAudioTrack: true,
      existingSubtitleCues: const <TimedCaptionCue>[
        TimedCaptionCue(startSec: 0, endSec: 2, text: 'Hello'),
      ],
      extractedAudioPath: null,
      language: CaptionLanguage.english,
    );
    expect(res.isAvailable, isTrue);
    expect(res.cues.single.text, 'Hello');
  });

  test('UpdateChecker is gracefully disabled when endpoint is blank', () async {
    final checker = UpdateChecker();
    final res = await checker.check(
      currentVersion: '1.0.0',
      configuredManifestUrl: '',
    );
    expect(res.status, UpdateStatus.disabled);
    expect(compareSemver('1.2.0', '1.1.9'), greaterThan(0));
  });
}
