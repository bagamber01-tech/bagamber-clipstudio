import 'package:bagamber_clipstudio/core/downloader/download_models.dart';
import 'package:bagamber_clipstudio/core/downloader/download_state_machine.dart';
import 'package:bagamber_clipstudio/core/downloader/ytdlp_args_builder.dart';
import 'package:bagamber_clipstudio/core/media_engine/ass_subtitle_writer.dart';
import 'package:bagamber_clipstudio/core/media_engine/filtergraph_builder.dart';
import 'package:bagamber_clipstudio/core/media_engine/media_models.dart';
import 'package:bagamber_clipstudio/core/security/url_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DownloadStateMachine & YtDlpArgsBuilder', () {
    const sm = DownloadStateMachine();
    const argsBuilder = YtDlpArgsBuilder();

    DownloadJob makeJob(DownloadStatus status) => DownloadJob(
          id: 'j1',
          url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          platform: MediaPlatform.youtube,
          title: 'Test',
          format: DownloadFormatPreset.mp41080,
          status: status,
          createdAtMs: 0,
        );

    test('enforces valid lifecycle transitions and restart recovery', () {
      final downloading = sm.transition(makeJob(DownloadStatus.queued), DownloadStatus.downloading);
      final paused = sm.transition(downloading, DownloadStatus.paused);
      expect(paused.status, DownloadStatus.paused);
      expect(sm.recoverAfterRestart(downloading, hasPartFile: true).status, DownloadStatus.paused);
      expect(sm.recoverAfterRestart(downloading, hasPartFile: false).status, DownloadStatus.queued);
      expect(
        () => sm.transition(makeJob(DownloadStatus.completed), DownloadStatus.queued),
        throwsStateError,
      );
    });

    test('always inserts -- before URL in yt-dlp arg list', () {
      final args = argsBuilder.buildDownloadArgs(
        url: '-malicious-flag',
        outputTemplate: '/tmp/out.%(ext)s',
        format: DownloadFormatPreset.mp3192,
      );
      final delim = args.indexOf('--');
      expect(delim, greaterThan(0));
      expect(args[delim + 1], '-malicious-flag');
      expect(args, contains('-x'));
    });
  });

  group('FiltergraphBuilder & AssSubtitleWriter (Zero drawtext)', () {
    const fg = FiltergraphBuilder();
    const ass = AssSubtitleWriter();

    test('never uses drawtext even with hook banner, watermark, split-screen, and RTL ASS', () {
      final built = fg.build(
        const ClipRenderConfig(
          inputPath: '/tmp/in.mp4',
          outputPath: '/tmp/out.mp4',
          startSec: 0,
          endSec: 60,
          probe: ProbeResult(durationSec: 120, width: 1920, height: 1080, hasAudio: true),
          cropFocus: CropFocusMode.splitScreen,
          splitScreen: SplitScreenSpec(backgroundVideoPath: '/tmp/bg.mp4', bgAudioGain: 0.2),
          hookBannerPngPath: '/tmp/hook.png',
          watermarkPngPath: '/tmp/wm.png',
          assSubtitlePath: '/tmp/sub.ass',
          fontsDir: '/tmp/fonts',
        ),
      );
      expect(built.filterComplex, isNot(contains('drawtext')));
      expect(built.filterComplex, contains('vstack=inputs=2'));
      expect(built.filterComplex, contains('overlay='));
      expect(built.filterComplex, contains('subtitles='));
      expect(built.filterComplex, contains('amix=inputs=2'));
      expect(built.audioOutLabel, 'a_out');
    });

    test('omits audio graph safely when source has no audio track', () {
      final built = fg.build(
        const ClipRenderConfig(
          inputPath: '/tmp/silent.mp4',
          outputPath: '/tmp/out.mp4',
          startSec: 0,
          endSec: 15,
          probe: ProbeResult(durationSec: 30, width: 1920, height: 1080, hasAudio: false),
        ),
      );
      expect(built.audioOutLabel, isNull);
      expect(built.filterComplex, isNot(contains('loudnorm')));
      expect(built.filterComplex, isNot(contains('[0:a]')));
    });

    test('writes BOM-prefixed ASS with RTL Urdu font and top-boxed HookBanner', () {
      final content = ass.buildAss(
        cues: const <TimedCaptionCue>[
          TimedCaptionCue(startSec: 1.0, endSec: 4.5, text: 'یہ ایک ٹیسٹ ہے'),
        ],
        language: CaptionLanguage.urdu,
        style: CaptionStylePreset.boldYellow,
        position: CaptionPosition.bottomSafe,
        playResX: 1080,
        playResY: 1920,
        hookBannerText: 'اہم کلپ 🔥',
      );
      expect(content.startsWith('\uFEFF'), isTrue);
      expect(content, contains('Noto Nastaliq Urdu'));
      expect(content, contains('Style: HookBanner,'));
      expect(content, contains('Dialogue: 2,0:00:00.00,0:00:03.80,HookBanner'));
      expect(content, contains('\u2067یہ ایک ٹیسٹ ہے\u2069'));
    });
  });
}
