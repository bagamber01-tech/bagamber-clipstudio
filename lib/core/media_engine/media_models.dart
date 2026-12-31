/// Target aspect ratios for clipping and reframing.
enum AspectRatioPreset {
  vertical9x16('9:16', 1080, 1920),
  square1x1('1:1', 1080, 1080),
  landscape16x9('16:9', 1920, 1080);

  const AspectRatioPreset(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;
}

/// Reframing modes supported by the composable filtergraph builder.
enum CropFocusMode { autoFace, splitScreen, blurFit, center, left, right }

/// Social platform encoding preset IDs.
enum PlatformPresetId { tiktok, instagramReels, youtubeShorts }

/// Caption & hook banner language options.
enum CaptionLanguage {
  english('en', 'English', 'Noto Sans', isRtl: false),
  urdu('ur', 'Urdu (اردو)', 'Noto Nastaliq Urdu', isRtl: true),
  romanUrdu('roman_ur', 'Roman Urdu', 'Noto Sans', isRtl: false),
  hindi('hi', 'Hindi (हिन्दी)', 'Noto Sans Devanagari', isRtl: false),
  arabic('ar', 'Arabic (العربية)', 'Noto Sans Arabic', isRtl: true),
  spanish('es', 'Spanish (Español)', 'Noto Sans', isRtl: false);

  const CaptionLanguage(
    this.code,
    this.label,
    this.fontFamily, {
    required this.isRtl,
  });

  final String code;
  final String label;
  final String fontFamily;
  final bool isRtl;
}

enum CaptionStylePreset { boldYellow, cleanWhite, neonCyan }

enum CaptionPosition { bottomSafe, center }

enum HookBannerTheme { boldYellow, darkPill, redAlert, cleanWhite }

enum WatermarkPosition {
  topLeft,
  topCenter,
  topRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

/// Metadata extracted via ffprobe before building the render graph.
class ProbeResult {
  const ProbeResult({
    required this.durationSec,
    required this.width,
    required this.height,
    required this.hasAudio,
    this.startTimeSec = 0,
    this.fps = 30,
  });

  final double durationSec;
  final int width;
  final int height;
  final bool hasAudio;
  final double startTimeSec;
  final double fps;
}

/// Split-screen composition configuration (main clip + looping BG/gameplay).
class SplitScreenSpec {
  const SplitScreenSpec({
    required this.backgroundVideoPath,
    this.mainFraction = 0.55,
    this.mainOnTop = true,
    this.mainAudioGain = 1.0,
    this.bgAudioGain = 0.1,
  });

  final String backgroundVideoPath;
  final double mainFraction;
  final bool mainOnTop;
  final double mainAudioGain;
  final double bgAudioGain;
}

/// Immutable clip render specification consumed by pure filtergraph builders.
class ClipRenderConfig {
  const ClipRenderConfig({
    required this.inputPath,
    required this.outputPath,
    required this.startSec,
    required this.endSec,
    required this.probe,
    this.aspect = AspectRatioPreset.vertical9x16,
    this.cropFocus = CropFocusMode.autoFace,
    this.platformPreset = PlatformPresetId.youtubeShorts,
    this.splitScreen,
    this.assSubtitlePath,
    this.fontsDir,
    this.hookBannerPngPath,
    this.hookBannerDurationSec = 3.8,
    this.watermarkPngPath,
    this.watermarkPosition = WatermarkPosition.bottomRight,
    this.watermarkOpacity = 0.7,
    this.watermarkScaleFraction = 0.14,
    this.autoFaceCropXExpr,
  });

  final String inputPath;
  final String outputPath;
  final double startSec;
  final double endSec;
  final ProbeResult probe;
  final AspectRatioPreset aspect;
  final CropFocusMode cropFocus;
  final PlatformPresetId platformPreset;
  final SplitScreenSpec? splitScreen;
  final String? assSubtitlePath;
  final String? fontsDir;
  final String? hookBannerPngPath;
  final double hookBannerDurationSec;
  final String? watermarkPngPath;
  final WatermarkPosition watermarkPosition;
  final double watermarkOpacity;
  final double watermarkScaleFraction;
  final String? autoFaceCropXExpr;

  double get clipDurationSec => (endSec - startSec).clamp(0.5, 36000.0);
}
