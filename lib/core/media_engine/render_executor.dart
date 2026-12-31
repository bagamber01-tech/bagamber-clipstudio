import 'dart:io';
import 'dart:ui';

import '../security/engine_runtime.dart';
import '../storage/asset_font_extractor.dart';
import '../storage/disk_space_guard.dart';
import '../storage/media_publisher.dart';
import '../storage/storage_paths.dart';
import '../storage/temp_workspace.dart';
import 'ass_subtitle_writer.dart';
import 'crop_expression_builder.dart';
import 'ffmpeg_args_builder.dart';
import 'ffprobe_parser.dart';
import 'media_models.dart';
import 'overlay_png_renderer.dart';

/// Complete render request staged inside an ASCII UUID temp workspace.
class ClipRenderRequest {
  const ClipRenderRequest({
    required this.jobId,
    required this.inputPath,
    required this.title,
    required this.startSec,
    required this.endSec,
    required this.aspect,
    required this.cropFocus,
    required this.platformPreset,
    this.splitScreen,
    this.faceSamples = const <FaceTrackSample>[],
    this.captionCues = const <TimedCaptionCue>[],
    this.captionLanguage = CaptionLanguage.english,
    this.captionStyle = CaptionStylePreset.boldYellow,
    this.captionPosition = CaptionPosition.bottomSafe,
    this.hookBannerText,
    this.hookBannerDurationSec = 3.8,
    this.hookBannerTheme = HookBannerTheme.boldYellow,
    this.watermarkText,
    this.watermarkImagePath,
    this.watermarkPosition = WatermarkPosition.bottomRight,
    this.watermarkOpacity = 0.7,
    this.watermarkScaleFraction = 0.14,
    this.socialMeta,
  });

  final String jobId;
  final String inputPath;
  final String title;
  final double startSec;
  final double endSec;
  final AspectRatioPreset aspect;
  final CropFocusMode cropFocus;
  final PlatformPresetId platformPreset;
  final SplitScreenSpec? splitScreen;
  final List<FaceTrackSample> faceSamples;
  final List<TimedCaptionCue> captionCues;
  final CaptionLanguage captionLanguage;
  final CaptionStylePreset captionStyle;
  final CaptionPosition captionPosition;
  final String? hookBannerText;
  final double hookBannerDurationSec;
  final HookBannerTheme hookBannerTheme;
  final String? watermarkText;
  final String? watermarkImagePath;
  final WatermarkPosition watermarkPosition;
  final double watermarkOpacity;
  final double watermarkScaleFraction;
  final Map<String, Object?>? socialMeta;
}

class ClipRenderOutcome {
  const ClipRenderOutcome.success(this.outputPath) : errorMessage = null;
  const ClipRenderOutcome.failure(this.errorMessage) : outputPath = null;
  final String? outputPath;
  final String? errorMessage;
  bool get isSuccess => outputPath != null && errorMessage == null;
}

/// Orchestrates probing, PNG/ASS overlay staging, FFmpeg render, cleanup, and publishing.
class RenderExecutor {
  RenderExecutor({
    required this.runtime,
    StoragePaths? storagePaths,
    MediaPublisher? publisher,
    DiskSpaceGuard? diskGuard,
    FfmpegArgsBuilder? argsBuilder,
    FfprobeParser? probeParser,
    AssSubtitleWriter? assWriter,
    OverlayPngRenderer? pngRenderer,
    AssetFontExtractor? fontExtractor,
    CropExpressionBuilder? cropBuilder,
  })  : _paths = storagePaths ?? const StoragePaths(),
        _publisher = publisher ?? MediaPublisher(storagePaths: storagePaths),
        _diskGuard = diskGuard ?? const DiskSpaceGuard(),
        _args = argsBuilder ?? const FfmpegArgsBuilder(),
        _probeParser = probeParser ?? const FfprobeParser(),
        _assWriter = assWriter ?? const AssSubtitleWriter(),
        _png = pngRenderer ?? const OverlayPngRenderer(),
        _fonts = fontExtractor ?? const AssetFontExtractor(),
        _cropBuilder = cropBuilder ?? const CropExpressionBuilder();

  final EngineRuntime runtime;
  final StoragePaths _paths;
  final MediaPublisher _publisher;
  final DiskSpaceGuard _diskGuard;
  final FfmpegArgsBuilder _args;
  final FfprobeParser _probeParser;
  final AssSubtitleWriter _assWriter;
  final OverlayPngRenderer _png;
  final AssetFontExtractor _fonts;
  final CropExpressionBuilder _cropBuilder;

  Future<ProbeResult?> probeMedia(String inputPath, {String jobId = 'probe'}) async {
    final ffprobeExe = runtime.cachedStatus?.ffprobeExecutable ?? 'ffprobe';
    final res = await runtime.processRunner.run(
      jobId: jobId,
      executable: ffprobeExe,
      args: _args.buildProbeArgs(inputPath),
      env: runtime.ffmpegEnv(),
      timeout: const Duration(seconds: 25),
    );
    if (!res.isSuccess) return null;
    return _probeParser.parseJson(res.output);
  }

  Future<ClipRenderOutcome> render(
    ClipRenderRequest req, {
    required void Function(double progress, String stage) onProgress,
  }) async {
    final tempRoot = await _paths.tempRoot();
    final disk = await _diskGuard.checkDirectory(tempRoot.path);
    if (!disk.allowed) return ClipRenderOutcome.failure(disk.warningMessage!);

    onProgress(0.05, 'Probing source stream...');
    final probe = await probeMedia(req.inputPath, jobId: '${req.jobId}_probe');
    if (probe == null) {
      return const ClipRenderOutcome.failure(
        'Source video stream could not be decoded cleanly.',
      );
    }

    final safeEnd = probe.durationSec > 0
        ? req.endSec.clamp(req.startSec + 1.0, probe.durationSec)
        : req.endSec;

    return TempWorkspace.withWorkspace(tempRoot.path, (ws) async {
      final fontsDir = runtime.cachedStatus?.fontsDir ?? ws.file('fonts');
      try {
        await _fonts.extractTo(fontsDir);
      } catch (_) {
        // Proceed with system fonts if asset extraction unavailable in test.
      }

      String? assPath;
      String? srtContent;
      if (req.captionCues.isNotEmpty) {
        onProgress(0.12, 'Preparing RTL/Unicode captions...');
        final assText = _assWriter.buildAss(
          cues: req.captionCues,
          language: req.captionLanguage,
          style: req.captionStyle,
          position: req.captionPosition,
          playResX: req.aspect.width,
          playResY: req.aspect.height,
        );
        assPath = ws.file('sub.ass');
        await File(assPath).writeAsString(assText);
        srtContent = _assWriter.buildSrt(req.captionCues);
      }

      String? hookPngPath;
      if (req.hookBannerText != null && req.hookBannerText!.trim().isNotEmpty) {
        final (bg, fg) = _hookColors(req.hookBannerTheme);
        final isRtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F]').hasMatch(req.hookBannerText!);
        final bytes = await _png.renderHookBannerPng(
          text: req.hookBannerText!.trim(),
          backgroundColor: bg,
          textColor: fg,
          fontFamily: req.captionLanguage.fontFamily,
          isRtl: isRtl,
          maxWidth: req.aspect.width * 0.88,
        );
        hookPngPath = ws.file('hook.png');
        await File(hookPngPath).writeAsBytes(bytes, flush: true);
      }

      String? wmPngPath;
      if (req.watermarkImagePath != null && await File(req.watermarkImagePath!).exists()) {
        wmPngPath = ws.file('wm_img.png');
        await File(req.watermarkImagePath!).copy(wmPngPath);
      } else if (req.watermarkText != null && req.watermarkText!.trim().isNotEmpty) {
        final isRtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F]').hasMatch(req.watermarkText!);
        final bytes = await _png.renderTextWatermarkPng(
          text: req.watermarkText!.trim(),
          fontFamily: req.captionLanguage.fontFamily,
          isRtl: isRtl,
        );
        wmPngPath = ws.file('wm_txt.png');
        await File(wmPngPath).writeAsBytes(bytes, flush: true);
      }

      final cropExpr = req.cropFocus == CropFocusMode.autoFace
          ? _cropBuilder.buildCropXExpr(
              samples: req.faceSamples,
              clipStartSec: req.startSec,
              cropWidth: req.aspect.width,
            )
          : null;

      final outTmp = ws.file('out.mp4');
      final cfg = ClipRenderConfig(
        inputPath: req.inputPath,
        outputPath: outTmp,
        startSec: req.startSec,
        endSec: safeEnd,
        probe: probe,
        aspect: req.aspect,
        cropFocus: req.cropFocus,
        platformPreset: req.platformPreset,
        splitScreen: req.splitScreen,
        assSubtitlePath: assPath,
        fontsDir: fontsDir,
        hookBannerPngPath: hookPngPath,
        hookBannerDurationSec: req.hookBannerDurationSec,
        watermarkPngPath: wmPngPath,
        watermarkPosition: req.watermarkPosition,
        watermarkOpacity: req.watermarkOpacity,
        watermarkScaleFraction: req.watermarkScaleFraction,
        autoFaceCropXExpr: cropExpr,
      );

      onProgress(0.20, 'Rendering video...');
      final ffmpegExe = runtime.cachedStatus?.ffmpegExecutable ?? 'ffmpeg';
      final res = await runtime.processRunner.run(
        jobId: req.jobId,
        executable: ffmpegExe,
        args: _args.buildRenderArgs(cfg),
        env: runtime.ffmpegEnv(),
        timeout: const Duration(minutes: 25),
        onOutputLine: (line) {
          final pVal = _args.parseProgressLine(line, cfg.clipDurationSec);
          if (pVal != null) onProgress(0.20 + pVal * 0.72, 'Rendering video...');
        },
      );
      if (res.cancelled) return const ClipRenderOutcome.failure('Render cancelled cleanly.');
      if (res.timedOut) return const ClipRenderOutcome.failure('Render timed out and was stopped cleanly.');
      if (!res.isSuccess || !await File(outTmp).exists()) {
        return const ClipRenderOutcome.failure('FFmpeg failed to render this clip.');
      }

      onProgress(0.95, 'Saving clip...');
      final saved = await _publisher.publish(
        sourcePath: outTmp,
        desiredTitle: req.title,
        extension: '.mp4',
        isClip: true,
        srtContent: srtContent,
        metaJson: req.socialMeta,
      );
      onProgress(1.0, 'Completed');
      return ClipRenderOutcome.success(saved);
    });
  }

  (Color, Color) _hookColors(HookBannerTheme theme) => switch (theme) {
        HookBannerTheme.boldYellow => (const Color(0xFFFACC15), const Color(0xFF0A0A0A)),
        HookBannerTheme.darkPill => (const Color(0xDD111827), const Color(0xFFFFFFFF)),
        HookBannerTheme.redAlert => (const Color(0xFFDC2626), const Color(0xFFFFFFFF)),
        HookBannerTheme.cleanWhite => (const Color(0xFFFFFFFF), const Color(0xFF111827)),
      };
}
