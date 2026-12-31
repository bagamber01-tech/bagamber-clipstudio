import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/media_engine/ass_subtitle_writer.dart';
import '../core/media_engine/clip_source_helper.dart';
import '../core/media_engine/crop_expression_builder.dart';
import '../core/media_engine/media_models.dart';
import 'app_providers.dart';
import 'clip_request_mapper.dart';
import 'clip_state.dart';
import 'settings_controller.dart';

/// Typed Riverpod controller orchestrating AI Clip & Creator Studio workflows.
class ClipController extends Notifier<ClipStudioState> {
  static const String _activeJobId = 'active_clip_render';
  bool _cancelFlag = false;

  @override
  ClipStudioState build() => const ClipStudioState();

  ClipSourceHelper get _sourceHelper => ClipSourceHelper(
        runtime: ref.read(engineRuntimeProvider),
        storagePaths: ref.read(storagePathsProvider),
        validator: ref.read(urlValidatorProvider),
      );

  void setSourceMode({required bool fromLink}) => state = state.copyWith(fromLink: fromLink);
  void setSourceUrl(String url) => state = state.copyWith(sourceUrl: url);
  void loadHandoffUrl(String url) => state = state.copyWith(fromLink: true, sourceUrl: url);
  void loadHandoffFile(String path) => state = state.copyWith(fromLink: false, localVideoPath: path);
  void setClipLength(ClipLengthOption len) => state = state.copyWith(clipLength: len);
  void setHookCount(int n) => state = state.copyWith(hookCount: n.clamp(3, 12));
  void setAspect(AspectRatioPreset aspect) => state = state.copyWith(aspect: aspect);
  void setCropFocus(CropFocusMode mode) => state = state.copyWith(cropFocus: mode);
  void applyPlatformPreset(PlatformPresetId id) =>
      state = state.copyWith(platformPreset: id, aspect: AspectRatioPreset.vertical9x16);
  void toggleSafeZoneGuide(bool show) => state = state.copyWith(showSafeZoneGuide: show);
  void setSplitFraction(double v) => state = state.copyWith(splitMainFraction: v.clamp(0.35, 0.70));
  void setSplitMainOnTop(bool top) => state = state.copyWith(splitMainOnTop: top);
  void setSplitAudioGains(double mainGain, double bgGain) =>
      state = state.copyWith(splitMainAudioGain: mainGain, splitBgAudioGain: bgGain);
  void setHookBannerEnabled(bool on) => state = state.copyWith(enableHookBanner: on);
  void setHookBannerText(String text) => state = state.copyWith(hookBannerText: text);
  void setHookBannerDuration(double sec) => state = state.copyWith(hookBannerDurationSec: sec);
  void setHookBannerTheme(HookBannerTheme t) => state = state.copyWith(hookBannerTheme: t);
  void setCaptionsEnabled(bool on) => state = state.copyWith(enableCaptions: on);
  void setCaptionLanguage(CaptionLanguage l) => state = state.copyWith(captionLanguage: l);
  void setCaptionStyle(CaptionStylePreset s) => state = state.copyWith(captionStyle: s);
  void setCaptionPosition(CaptionPosition p) => state = state.copyWith(captionPosition: p);
  void setWatermarkText(String t) => state = state.copyWith(watermarkText: t);
  void setWatermarkPosition(WatermarkPosition p) => state = state.copyWith(watermarkPosition: p);
  void setWatermarkOpacity(double v) => state = state.copyWith(watermarkOpacity: v.clamp(0.1, 1.0));
  void setWatermarkScale(double v) => state = state.copyWith(watermarkScaleFraction: v.clamp(0.05, 0.30));
  void setClipTitle(String t) => state = state.copyWith(clipTitle: t);
  void setTrimBounds(double start, double end) =>
      state = state.copyWith(startSec: start.clamp(0, 36000), endSec: end.clamp(1, 36000));
  void setSocialFields(String caption, String hashtags) =>
      state = state.copyWith(socialCaption: caption, socialHashtags: hashtags);

  Future<void> pasteSourceUrl() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    final check = ref.read(urlValidatorProvider).validateMediaUrl(text);
    if (!check.isValid) {
      state = state.copyWith(statusMessage: check.error);
      return;
    }
    state = state.copyWith(fromLink: true, sourceUrl: check.uri!.toString());
  }

  Future<void> pickLocalVideo() async {
    final res = await FilePicker.pickFiles(type: FileType.video);
    if (res.isNotEmpty && res.first.path != null) {
      state = state.copyWith(fromLink: false, localVideoPath: res.first.path, statusMessage: 'Local video loaded.');
    }
  }

  Future<void> pickSplitBackgroundVideo() async {
    final res = await FilePicker.pickFiles(type: FileType.video);
    if (res.isNotEmpty && res.first.path != null) {
      state = state.copyWith(splitBgVideoPath: res.first.path, statusMessage: 'Background loop selected.');
    }
  }

  Future<void> pickWatermarkImage() async {
    final res = await FilePicker.pickFiles(type: FileType.image);
    if (res.isNotEmpty && res.first.path != null) {
      state = state.copyWith(watermarkImagePath: res.first.path, statusMessage: 'Watermark logo selected.');
    }
  }

  void toggleHookSelection(String hookId) {
    final next = Set<String>.from(state.selectedHookIds);
    if (!next.add(hookId)) next.remove(hookId);
    state = state.copyWith(selectedHookIds: next);
  }

  void toggleAllHooks(bool selectAll) => state = state.copyWith(
        selectedHookIds: selectAll ? state.hooks.map((h) => h.id).toSet() : const <String>{},
      );

  void applyHookToEditor(String hookId) {
    final matches = state.hooks.where((h) => h.id == hookId);
    if (matches.isEmpty) return;
    final hook = matches.first;
    state = state.copyWith(
      startSec: hook.startSec,
      endSec: hook.endSec,
      clipTitle: hook.title,
      hookBannerText: hook.hookBannerText,
      socialCaption: hook.captionText,
      socialHashtags: hook.hashtags.join(' '),
      statusMessage: 'Loaded hook into editor.',
    );
  }

  Future<void> copyText(String text, String toast) async {
    await Clipboard.setData(ClipboardData(text: text));
    state = state.copyWith(statusMessage: toast);
  }

  Future<void> generateSocialMeta() async {
    state = state.copyWith(isBusy: true, progressLabel: 'Generating viral caption & hashtags...');
    final llm = await ref.read(settingsControllerProvider.notifier).buildLlmClient();
    final bundle = await ref.read(socialMetaGeneratorProvider).generate(
          clipTitle: state.clipTitle,
          hookBannerText: state.hookBannerText,
          llm: llm,
        );
    state = state.copyWith(
      isBusy: false,
      socialCaption: bundle.caption,
      socialHashtags: bundle.hashtags.join(' '),
      statusMessage: 'Caption & hashtags ready.',
    );
  }

  Future<void> findViralHooks() async {
    state = state.copyWith(isBusy: true, progress: 0.1, progressLabel: 'Preparing transcript...', clearCaptionNotice: true);
    try {
      var cues = const <TimedCaptionCue>[];
      var durationSec = 180.0;
      if (state.fromLink) {
        final check = ref.read(urlValidatorProvider).validateMediaUrl(state.sourceUrl);
        if (!check.isValid) {
          state = state.copyWith(isBusy: false, statusMessage: check.error);
          return;
        }
        final meta = await ref.read(metadataFetcherProvider).fetch(
              check.uri!.toString(),
              cookiesFilePath: ref.read(settingsControllerProvider).cookiesFilePath,
            );
        if (meta != null) {
          durationSec = meta.durationSec ?? durationSec;
          final subUrl = meta.subtitleUrls[state.captionLanguage.code] ??
              meta.subtitleUrls['en'] ??
              (meta.subtitleUrls.isNotEmpty ? meta.subtitleUrls.values.first : null);
          if (subUrl != null) cues = await ref.read(transcriptProviderRef).fetchFromSubtitleUrl(subUrl);
        }
      } else if (state.localVideoPath != null) {
        final probe = await ref.read(renderExecutorProvider).probeMedia(state.localVideoPath!);
        if (probe != null) durationSec = probe.durationSec;
        final stt = await ref.read(settingsControllerProvider.notifier).buildSttProvider();
        final (resolved, _) = await _sourceHelper.resolveRenderCaptions(
          existingCues: const <TimedCaptionCue>[],
          hasAudioTrack: probe?.hasAudio ?? true,
          stt: stt,
          inputPath: state.localVideoPath!,
          startSec: state.startSec,
          endSec: state.endSec,
          language: state.captionLanguage,
        );
        cues = resolved;
      }

      final llm = await ref.read(settingsControllerProvider.notifier).buildLlmClient();
      final (hooks, usedFallback) = await ref.read(hookFinderProvider).findHooks(
            totalDurationSec: durationSec,
            targetLengthSec: state.clipLength.targetSeconds,
            count: state.hookCount,
            cues: cues,
            llm: llm,
            transcriptProvider: ref.read(transcriptProviderRef),
          );
      final notice = cues.isEmpty && state.enableCaptions
          ? 'Auto-Captions require existing subtitles or a configured STT provider (Groq/OpenAI Whisper or Gemini) in Settings.'
          : null;
      state = state.copyWith(
        isBusy: false,
        progress: 1.0,
        hooks: hooks,
        cues: cues,
        selectedHookIds: hooks.take(3).map((h) => h.id).toSet(),
        captionNotice: notice,
        statusMessage: usedFallback ? 'Found ${hooks.length} hooks (offline heuristic).' : 'Found ${hooks.length} AI hooks!',
      );
    } catch (_) {
      state = state.copyWith(isBusy: false, statusMessage: 'Hook analysis failed.');
    }
  }

  Future<void> renderCurrentClip() async {
    if (state.endSec <= state.startSec + 0.9) {
      state = state.copyWith(statusMessage: 'End time must be at least 1s after start time.');
      return;
    }
    _cancelFlag = false;
    state = state.copyWith(isBusy: true, progress: 0.02, progressLabel: 'Starting render...');
    String? inputPath = state.localVideoPath;
    if (state.fromLink) {
      state = state.copyWith(progressLabel: 'Fetching source video...');
      final (dlPath, dlErr) = await _sourceHelper.downloadSourceForClip(
        rawUrl: state.sourceUrl,
        jobId: _activeJobId,
        cookiesFilePath: ref.read(settingsControllerProvider).cookiesFilePath,
      );
      if (dlPath == null) {
        state = state.copyWith(isBusy: false, statusMessage: dlErr ?? 'Download failed.');
        return;
      }
      inputPath = dlPath;
    }
    if (inputPath == null) {
      state = state.copyWith(isBusy: false, statusMessage: 'Pick a local video or enter a link.');
      return;
    }

    var activeCues = _sourceHelper.sliceCuesForTrim(state.cues, state.startSec, state.endSec);
    if (state.enableCaptions && activeCues.isEmpty) {
      final probe = await ref.read(renderExecutorProvider).probeMedia(inputPath);
      final stt = await ref.read(settingsControllerProvider.notifier).buildSttProvider();
      final (resolved, notice) = await _sourceHelper.resolveRenderCaptions(
        existingCues: const <TimedCaptionCue>[],
        hasAudioTrack: probe?.hasAudio ?? false,
        stt: stt,
        inputPath: inputPath,
        startSec: state.startSec,
        endSec: state.endSec,
        language: state.captionLanguage,
      );
      if (notice != null) state = state.copyWith(captionNotice: notice);
      activeCues = resolved;
    }

    final samples = state.cropFocus == CropFocusMode.autoFace
        ? await ref.read(faceTrackerProvider).sampleFaces(videoPath: inputPath, startSec: state.startSec, endSec: state.endSec)
        : const <FaceTrackSample>[];
    final outcome = await ref.read(renderExecutorProvider).render(
          buildClipRenderRequest(
            jobId: _activeJobId,
            inputPath: inputPath,
            state: state,
            faceSamples: samples,
            captionCues: activeCues,
          ),
          onProgress: (p, label) => state = state.copyWith(progress: p, progressLabel: label),
        );
    state = state.copyWith(
      isBusy: false,
      lastOutputPath: outcome.outputPath,
      statusMessage: outcome.isSuccess ? 'Clip saved to Library!' : outcome.errorMessage,
    );
  }

  Future<void> renderSelectedBatch() async {
    final selected = state.hooks.where((h) => state.selectedHookIds.contains(h.id)).toList();
    if (selected.isEmpty) {
      state = state.copyWith(statusMessage: 'Select at least one hook first.');
      return;
    }
    var done = 0;
    for (final hook in selected) {
      if (_cancelFlag) break;
      applyHookToEditor(hook.id);
      await renderCurrentClip();
      done++;
    }
    state = state.copyWith(statusMessage: 'Batch finished: $done / ${selected.length} clip(s).');
  }

  Future<void> cancelActiveRender() async {
    _cancelFlag = true;
    await ref.read(engineRuntimeProvider).cancelJob(_activeJobId);
    state = state.copyWith(isBusy: false, progress: 0, statusMessage: 'Render cancelled.');
  }
}

final clipControllerProvider =
    NotifierProvider<ClipController, ClipStudioState>(ClipController.new);
