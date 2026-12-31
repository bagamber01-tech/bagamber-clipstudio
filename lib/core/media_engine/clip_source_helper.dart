import 'dart:io';

import '../ai_studio/caption_generator.dart';
import '../ai_studio/stt_provider.dart';
import '../downloader/download_models.dart';
import '../downloader/ytdlp_args_builder.dart';
import '../security/engine_runtime.dart';
import '../security/url_validator.dart';
import '../storage/storage_paths.dart';
import '../storage/temp_workspace.dart';
import 'ass_subtitle_writer.dart';
import 'ffmpeg_args_builder.dart';
import 'media_models.dart';

/// Stateless helper handling clip source downloads, audio extraction, and caption cue resolution.
class ClipSourceHelper {
  const ClipSourceHelper({
    required this.runtime,
    required this.storagePaths,
    this.validator = const UrlValidator(),
  });

  final EngineRuntime runtime;
  final StoragePaths storagePaths;
  final UrlValidator validator;

  List<TimedCaptionCue> sliceCuesForTrim(
    List<TimedCaptionCue> cues,
    double startSec,
    double endSec,
  ) =>
      cues
          .where((c) => c.endSec >= startSec && c.startSec <= endSec)
          .map(
            (c) => TimedCaptionCue(
              startSec: (c.startSec - startSec).clamp(0, 36000),
              endSec: (c.endSec - startSec).clamp(0.1, 36000),
              text: c.text,
            ),
          )
          .toList();

  Future<String?> extractTempAudio({
    required String videoPath,
    required double startSec,
    required double endSec,
  }) async {
    final root = await storagePaths.tempRoot();
    final ws = await TempWorkspace.create(root.path);
    final outMp3 = ws.file('stt_audio.mp3');
    final args = const FfmpegArgsBuilder().buildAudioExtractArgs(
      inputPath: videoPath,
      outputMp3Path: outMp3,
      startSec: startSec,
      durationSec: (endSec - startSec).clamp(5.0, 900.0),
    );
    final res = await runtime.processRunner.run(
      jobId: 'stt_extract',
      executable: runtime.cachedStatus?.ffmpegExecutable ?? 'ffmpeg',
      args: args,
      env: runtime.ffmpegEnv(),
      timeout: const Duration(minutes: 3),
    );
    return res.isSuccess ? outMp3 : null;
  }

  Future<(List<TimedCaptionCue> cues, String? notice)> resolveRenderCaptions({
    required List<TimedCaptionCue> existingCues,
    required bool hasAudioTrack,
    required SttProvider stt,
    required String inputPath,
    required double startSec,
    required double endSec,
    required CaptionLanguage language,
  }) async {
    if (existingCues.isNotEmpty) return (existingCues, null);
    final audio = stt.isConfigured
        ? await extractTempAudio(videoPath: inputPath, startSec: startSec, endSec: endSec)
        : null;
    final res = await CaptionGenerator(sttProvider: stt).resolveCaptions(
      hasAudioTrack: hasAudioTrack,
      existingSubtitleCues: const <TimedCaptionCue>[],
      extractedAudioPath: audio,
      language: language,
    );
    return res.isAvailable ? (res.cues, null) : (const <TimedCaptionCue>[], res.userMessage);
  }

  Future<(String? path, String? error)> downloadSourceForClip({
    required String rawUrl,
    required String jobId,
    String? cookiesFilePath,
  }) async {
    final check = validator.validateMediaUrl(rawUrl);
    if (!check.isValid) return (null, check.error);
    final root = await storagePaths.tempRoot();
    final ws = await TempWorkspace.create(root.path);
    final args = const YtDlpArgsBuilder().buildDownloadArgs(
      url: check.uri!.toString(),
      outputTemplate: ws.file('src.%(ext)s'),
      format: DownloadFormatPreset.mp41080,
      cookiesFilePath: cookiesFilePath,
      ffmpegLocation: runtime.cachedStatus?.ffmpegExecutable,
      jsRuntimePath: runtime.cachedStatus?.qjsExecutable,
    );
    final res = await runtime.runYtDlp(jobId: jobId, args: args);
    if (!res.isSuccess) return (null, 'Could not download source link.');
    await for (final entity in ws.directory.list(recursive: false)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.mp4')) {
        return (entity.path, null);
      }
    }
    return (null, 'Downloaded MP4 missing.');
  }
}
