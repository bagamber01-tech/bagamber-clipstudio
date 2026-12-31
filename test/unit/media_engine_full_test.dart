import 'package:bagamber_clipstudio/core/media_engine/ass_subtitle_writer.dart';
import 'package:bagamber_clipstudio/core/media_engine/crop_expression_builder.dart';
import 'package:bagamber_clipstudio/core/media_engine/ffmpeg_args_builder.dart';
import 'package:bagamber_clipstudio/core/media_engine/ffprobe_parser.dart';
import 'package:bagamber_clipstudio/core/media_engine/filtergraph_builder.dart';
import 'package:bagamber_clipstudio/core/media_engine/media_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FfprobeParser & CropExpressionBuilder', () {
    const parser = FfprobeParser();
    const crop = CropExpressionBuilder();

    test('parses pre-roll start_time, fps fraction, and missing audio track', () {
      const json = '''
      {"format":{"duration":"95.5","start_time":"0.400"},
       "streams":[{"codec_type":"video","width":1920,"height":1080,"avg_frame_rate":"60000/1001","start_time":"1.250"}]}
      ''';
      final probe = parser.parseJson(json);
      expect(probe, isNotNull);
      expect(probe!.hasAudio, isFalse);
      expect(probe.startTimeSec, closeTo(1.25, 0.001));
      expect(probe.fps, closeTo(59.94, 0.05));
    });

    test('builds bounded smoothed piecewise face-track expression', () {
      final samples = List<FaceTrackSample>.generate(
        24,
        (i) => FaceTrackSample(timeSec: i * 2.0, centerX: (i % 2 == 0) ? 0.3 : 0.7),
      );
      final expr = crop.buildCropXExpr(samples: samples, clipStartSec: 4.0, cropWidth: 1080);
      expect(expr, contains('if(lt(t,'));
      expect(expr, contains('clip(iw*'));
      expect('if(lt(t,'.allMatches(expr).length, lessThanOrEqualTo(16));
    });
  });

  group('FfmpegArgsBuilder & Special-Char Filtergraph Matrix', () {
    const argsBuilder = FfmpegArgsBuilder();
    const fg = FiltergraphBuilder();
    const ass = AssSubtitleWriter();

    test('adds pre-roll offset to -ss and sets TikTok/Shorts bitrate & faststart', () {
      final args = argsBuilder.buildRenderArgs(
        const ClipRenderConfig(
          inputPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          startSec: 10.0,
          endSec: 70.0,
          probe: ProbeResult(durationSec: 200, width: 1920, height: 1080, hasAudio: true, startTimeSec: 1.5, fps: 60),
          platformPreset: PlatformPresetId.youtubeShorts,
        ),
      );
      final ssIdx = args.indexOf('-ss');
      expect(args[ssIdx + 1], '11.500');
      expect(args, contains('libx264'));
      expect(args, contains('+faststart'));
      expect(args, contains('10000k'));
    });

    test('handles quotes, colons, brackets, %, emojis across Urdu/Arabic/Hindi ASS + PNG overlays', () {
      const trickyPath = r"C:\Clips\User's [Test] 100%:clip\sub.ass";
      final built = fg.build(
        const ClipRenderConfig(
          inputPath: '/tmp/in.mp4',
          outputPath: '/tmp/out.mp4',
          startSec: 0,
          endSec: 45,
          probe: ProbeResult(durationSec: 90, width: 1920, height: 1080, hasAudio: true),
          cropFocus: CropFocusMode.autoFace,
          autoFaceCropXExpr: 'clip(iw*0.45-1080/2,0,iw-1080)',
          hookBannerPngPath: '/tmp/hk.png',
          watermarkPngPath: '/tmp/wm.png',
          assSubtitlePath: trickyPath,
          fontsDir: r'C:\fonts\dir:1',
        ),
      );
      expect(built.filterComplex, isNot(contains('drawtext')));
      expect(built.filterComplex, contains(r'\[Test\]'));
      expect(built.filterComplex, contains(r'100\%'));

      for (final lang in <CaptionLanguage>[
        CaptionLanguage.urdu,
        CaptionLanguage.arabic,
        CaptionLanguage.hindi,
      ]) {
        final doc = ass.buildAss(
          cues: const <TimedCaptionCue>[
            TimedCaptionCue(startSec: 0, endSec: 2.5, text: r'Test {override}\bad: 100% 🔥'),
          ],
          language: lang,
          style: CaptionStylePreset.neonCyan,
          position: CaptionPosition.center,
          playResX: 1080,
          playResY: 1920,
        );
        expect(doc, contains(lang.fontFamily));
        expect(doc, contains(r'\{override\}\\bad'));
      }
      expect(argsBuilder.parseProgressLine('out_time_us=30000000', 60), closeTo(0.5, 0.001));
    });
  });
}
