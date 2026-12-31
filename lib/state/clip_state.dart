import '../core/ai_studio/ai_models.dart';
import '../core/media_engine/ass_subtitle_writer.dart';
import '../core/media_engine/media_models.dart';

enum ClipLengthOption {
  s30('30s Short', 30),
  s45('45s Reel', 45),
  s60('60s Short', 60),
  s90('90s Story', 90),
  context60Plus('60s+ Full Context', 75);

  const ClipLengthOption(this.label, this.targetSeconds);
  final String label;
  final double targetSeconds;
}

/// Immutable UI state for AI Clip & Creator Studio.
class ClipStudioState {
  const ClipStudioState({
    this.fromLink = true,
    this.sourceUrl = '',
    this.localVideoPath,
    this.clipLength = ClipLengthOption.s60,
    this.hookCount = 5,
    this.aspect = AspectRatioPreset.vertical9x16,
    this.cropFocus = CropFocusMode.autoFace,
    this.platformPreset = PlatformPresetId.youtubeShorts,
    this.showSafeZoneGuide = false,
    this.splitBgVideoPath,
    this.splitMainFraction = 0.55,
    this.splitMainOnTop = true,
    this.splitMainAudioGain = 1.0,
    this.splitBgAudioGain = 0.1,
    this.enableHookBanner = true,
    this.hookBannerText = '',
    this.hookBannerDurationSec = 3.8,
    this.hookBannerTheme = HookBannerTheme.boldYellow,
    this.enableCaptions = true,
    this.captionLanguage = CaptionLanguage.english,
    this.captionStyle = CaptionStylePreset.boldYellow,
    this.captionPosition = CaptionPosition.bottomSafe,
    this.watermarkText = '',
    this.watermarkImagePath,
    this.watermarkPosition = WatermarkPosition.bottomRight,
    this.watermarkOpacity = 0.7,
    this.watermarkScaleFraction = 0.14,
    this.clipTitle = 'Bagamber_Viral_Clip',
    this.startSec = 0,
    this.endSec = 60,
    this.socialCaption = '',
    this.socialHashtags = '#shorts #reels #viral',
    this.hooks = const <ViralHookSuggestion>[],
    this.selectedHookIds = const <String>{},
    this.cues = const <TimedCaptionCue>[],
    this.captionNotice,
    this.isBusy = false,
    this.progress = 0,
    this.progressLabel = '',
    this.statusMessage,
    this.lastOutputPath,
  });

  final bool fromLink;
  final String sourceUrl;
  final String? localVideoPath;
  final ClipLengthOption clipLength;
  final int hookCount;
  final AspectRatioPreset aspect;
  final CropFocusMode cropFocus;
  final PlatformPresetId platformPreset;
  final bool showSafeZoneGuide;
  final String? splitBgVideoPath;
  final double splitMainFraction;
  final bool splitMainOnTop;
  final double splitMainAudioGain;
  final double splitBgAudioGain;
  final bool enableHookBanner;
  final String hookBannerText;
  final double hookBannerDurationSec;
  final HookBannerTheme hookBannerTheme;
  final bool enableCaptions;
  final CaptionLanguage captionLanguage;
  final CaptionStylePreset captionStyle;
  final CaptionPosition captionPosition;
  final String watermarkText;
  final String? watermarkImagePath;
  final WatermarkPosition watermarkPosition;
  final double watermarkOpacity;
  final double watermarkScaleFraction;
  final String clipTitle;
  final double startSec;
  final double endSec;
  final String socialCaption;
  final String socialHashtags;
  final List<ViralHookSuggestion> hooks;
  final Set<String> selectedHookIds;
  final List<TimedCaptionCue> cues;
  final String? captionNotice;
  final bool isBusy;
  final double progress;
  final String progressLabel;
  final String? statusMessage;
  final String? lastOutputPath;

  ClipStudioState copyWith({
    bool? fromLink,
    String? sourceUrl,
    String? localVideoPath,
    ClipLengthOption? clipLength,
    int? hookCount,
    AspectRatioPreset? aspect,
    CropFocusMode? cropFocus,
    PlatformPresetId? platformPreset,
    bool? showSafeZoneGuide,
    String? splitBgVideoPath,
    double? splitMainFraction,
    bool? splitMainOnTop,
    double? splitMainAudioGain,
    double? splitBgAudioGain,
    bool? enableHookBanner,
    String? hookBannerText,
    double? hookBannerDurationSec,
    HookBannerTheme? hookBannerTheme,
    bool? enableCaptions,
    CaptionLanguage? captionLanguage,
    CaptionStylePreset? captionStyle,
    CaptionPosition? captionPosition,
    String? watermarkText,
    String? watermarkImagePath,
    WatermarkPosition? watermarkPosition,
    double? watermarkOpacity,
    double? watermarkScaleFraction,
    String? clipTitle,
    double? startSec,
    double? endSec,
    String? socialCaption,
    String? socialHashtags,
    List<ViralHookSuggestion>? hooks,
    Set<String>? selectedHookIds,
    List<TimedCaptionCue>? cues,
    String? captionNotice,
    bool clearCaptionNotice = false,
    bool? isBusy,
    double? progress,
    String? progressLabel,
    String? statusMessage,
    String? lastOutputPath,
  }) =>
      ClipStudioState(
        fromLink: fromLink ?? this.fromLink,
        sourceUrl: sourceUrl ?? this.sourceUrl,
        localVideoPath: localVideoPath ?? this.localVideoPath,
        clipLength: clipLength ?? this.clipLength,
        hookCount: hookCount ?? this.hookCount,
        aspect: aspect ?? this.aspect,
        cropFocus: cropFocus ?? this.cropFocus,
        platformPreset: platformPreset ?? this.platformPreset,
        showSafeZoneGuide: showSafeZoneGuide ?? this.showSafeZoneGuide,
        splitBgVideoPath: splitBgVideoPath ?? this.splitBgVideoPath,
        splitMainFraction: splitMainFraction ?? this.splitMainFraction,
        splitMainOnTop: splitMainOnTop ?? this.splitMainOnTop,
        splitMainAudioGain: splitMainAudioGain ?? this.splitMainAudioGain,
        splitBgAudioGain: splitBgAudioGain ?? this.splitBgAudioGain,
        enableHookBanner: enableHookBanner ?? this.enableHookBanner,
        hookBannerText: hookBannerText ?? this.hookBannerText,
        hookBannerDurationSec: hookBannerDurationSec ?? this.hookBannerDurationSec,
        hookBannerTheme: hookBannerTheme ?? this.hookBannerTheme,
        enableCaptions: enableCaptions ?? this.enableCaptions,
        captionLanguage: captionLanguage ?? this.captionLanguage,
        captionStyle: captionStyle ?? this.captionStyle,
        captionPosition: captionPosition ?? this.captionPosition,
        watermarkText: watermarkText ?? this.watermarkText,
        watermarkImagePath: watermarkImagePath ?? this.watermarkImagePath,
        watermarkPosition: watermarkPosition ?? this.watermarkPosition,
        watermarkOpacity: watermarkOpacity ?? this.watermarkOpacity,
        watermarkScaleFraction: watermarkScaleFraction ?? this.watermarkScaleFraction,
        clipTitle: clipTitle ?? this.clipTitle,
        startSec: startSec ?? this.startSec,
        endSec: endSec ?? this.endSec,
        socialCaption: socialCaption ?? this.socialCaption,
        socialHashtags: socialHashtags ?? this.socialHashtags,
        hooks: hooks ?? this.hooks,
        selectedHookIds: selectedHookIds ?? this.selectedHookIds,
        cues: cues ?? this.cues,
        captionNotice: clearCaptionNotice ? null : (captionNotice ?? this.captionNotice),
        isBusy: isBusy ?? this.isBusy,
        progress: progress ?? this.progress,
        progressLabel: progressLabel ?? this.progressLabel,
        statusMessage: statusMessage ?? this.statusMessage,
        lastOutputPath: lastOutputPath ?? this.lastOutputPath,
      );
}
