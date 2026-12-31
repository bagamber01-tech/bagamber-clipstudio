import '../core/media_engine/ass_subtitle_writer.dart';
import '../core/media_engine/crop_expression_builder.dart';
import '../core/media_engine/media_models.dart';
import '../core/media_engine/render_executor.dart';
import 'clip_state.dart';

/// Pure mapper converting ClipStudioState into an immutable ClipRenderRequest.
ClipRenderRequest buildClipRenderRequest({
  required String jobId,
  required String inputPath,
  required ClipStudioState state,
  required List<FaceTrackSample> faceSamples,
  required List<TimedCaptionCue> captionCues,
}) {
  final split = state.cropFocus == CropFocusMode.splitScreen &&
          state.splitBgVideoPath != null
      ? SplitScreenSpec(
          backgroundVideoPath: state.splitBgVideoPath!,
          mainFraction: state.splitMainFraction,
          mainOnTop: state.splitMainOnTop,
          mainAudioGain: state.splitMainAudioGain,
          bgAudioGain: state.splitBgAudioGain,
        )
      : null;
  return ClipRenderRequest(
    jobId: jobId,
    inputPath: inputPath,
    title: state.clipTitle,
    startSec: state.startSec,
    endSec: state.endSec,
    aspect: state.aspect,
    cropFocus: state.cropFocus,
    platformPreset: state.platformPreset,
    splitScreen: split,
    faceSamples: faceSamples,
    captionCues: state.enableCaptions ? captionCues : const <TimedCaptionCue>[],
    captionLanguage: state.captionLanguage,
    captionStyle: state.captionStyle,
    captionPosition: state.captionPosition,
    hookBannerText: state.enableHookBanner ? state.hookBannerText : null,
    hookBannerDurationSec: state.hookBannerDurationSec,
    hookBannerTheme: state.hookBannerTheme,
    watermarkText: state.watermarkText,
    watermarkImagePath: state.watermarkImagePath,
    watermarkPosition: state.watermarkPosition,
    watermarkOpacity: state.watermarkOpacity,
    watermarkScaleFraction: state.watermarkScaleFraction,
    socialMeta: <String, Object?>{
      'title': state.clipTitle,
      'caption': state.socialCaption,
      'hashtags': state.socialHashtags.split(' ').where((s) => s.isNotEmpty).toList(),
    },
  );
}
