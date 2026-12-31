import 'package:flutter/painting.dart';

import 'media_models.dart';

/// Platform encoding specification and safe-zone geometry (normalized 0..1).
class PlatformPresetSpec {
  const PlatformPresetSpec({
    required this.id,
    required this.displayName,
    required this.width,
    required this.height,
    required this.maxFps,
    required this.crf,
    required this.maxBitrateKbps,
    required this.audioBitrateKbps,
    required this.safeTopFraction,
    required this.safeBottomFraction,
    required this.safeRightFraction,
  });

  final PlatformPresetId id;
  final String displayName;
  final int width;
  final int height;
  final int maxFps;
  final int crf;
  final int maxBitrateKbps;
  final int audioBitrateKbps;
  final double safeTopFraction;
  final double safeBottomFraction;
  final double safeRightFraction;

  Rect safeRect(Size canvas) => Rect.fromLTRB(
        0,
        canvas.height * safeTopFraction,
        canvas.width * (1 - safeRightFraction),
        canvas.height * (1 - safeBottomFraction),
      );
}

/// 1-click presets for TikTok, Instagram Reels, and YouTube Shorts.
abstract final class PlatformPresets {
  static const PlatformPresetSpec tiktok = PlatformPresetSpec(
    id: PlatformPresetId.tiktok,
    displayName: 'TikTok',
    width: 1080,
    height: 1920,
    maxFps: 60,
    crf: 20,
    maxBitrateKbps: 8000,
    audioBitrateKbps: 192,
    safeTopFraction: 0.08,
    safeBottomFraction: 0.22,
    safeRightFraction: 0.14,
  );

  static const PlatformPresetSpec instagramReels = PlatformPresetSpec(
    id: PlatformPresetId.instagramReels,
    displayName: 'Instagram Reels',
    width: 1080,
    height: 1920,
    maxFps: 60,
    crf: 20,
    maxBitrateKbps: 8000,
    audioBitrateKbps: 192,
    safeTopFraction: 0.11,
    safeBottomFraction: 0.24,
    safeRightFraction: 0.13,
  );

  static const PlatformPresetSpec youtubeShorts = PlatformPresetSpec(
    id: PlatformPresetId.youtubeShorts,
    displayName: 'YouTube Shorts',
    width: 1080,
    height: 1920,
    maxFps: 60,
    crf: 19,
    maxBitrateKbps: 10000,
    audioBitrateKbps: 192,
    safeTopFraction: 0.07,
    safeBottomFraction: 0.20,
    safeRightFraction: 0.12,
  );

  static PlatformPresetSpec byId(PlatformPresetId id) => switch (id) {
        PlatformPresetId.tiktok => tiktok,
        PlatformPresetId.instagramReels => instagramReels,
        PlatformPresetId.youtubeShorts => youtubeShorts,
      };
}
