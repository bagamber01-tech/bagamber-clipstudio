import '../security/url_validator.dart';

/// Lifecycle states for a bulk download queue item.
enum DownloadStatus {
  queued,
  downloading,
  paused,
  completed,
  failed,
  cancelled,
}

/// Output format preset for downloads.
enum DownloadFormatPreset {
  mp4Best('best', 'Best MP4', isAudioOnly: false, maxHeight: null, audioKbps: null),
  mp41080('1080p', '1080p MP4', isAudioOnly: false, maxHeight: 1080, audioKbps: null),
  mp4720('720p', '720p MP4', isAudioOnly: false, maxHeight: 720, audioKbps: null),
  mp4480('480p', '480p MP4', isAudioOnly: false, maxHeight: 480, audioKbps: null),
  mp3192('mp3_192', 'MP3 192k', isAudioOnly: true, maxHeight: null, audioKbps: 192),
  mp3320('mp3_320', 'MP3 320k', isAudioOnly: true, maxHeight: null, audioKbps: 320);

  const DownloadFormatPreset(
    this.id,
    this.label, {
    required this.isAudioOnly,
    required this.maxHeight,
    required this.audioKbps,
  });

  final String id;
  final String label;
  final bool isAudioOnly;
  final int? maxHeight;
  final int? audioKbps;
}

/// Immutable queue item model persisted in SQLite.
class DownloadJob {
  const DownloadJob({
    required this.id,
    required this.url,
    required this.platform,
    required this.title,
    required this.format,
    required this.status,
    required this.createdAtMs,
    this.progress = 0,
    this.speedLabel = '',
    this.etaLabel = '',
    this.outputPath,
    this.errorMessage,
    this.retryCount = 0,
    this.thumbnailUrl,
    this.durationSec,
  });

  final String id;
  final String url;
  final MediaPlatform platform;
  final String title;
  final DownloadFormatPreset format;
  final DownloadStatus status;
  final int createdAtMs;
  final double progress;
  final String speedLabel;
  final String etaLabel;
  final String? outputPath;
  final String? errorMessage;
  final int retryCount;
  final String? thumbnailUrl;
  final double? durationSec;

  DownloadJob copyWith({
    String? title,
    DownloadFormatPreset? format,
    DownloadStatus? status,
    double? progress,
    String? speedLabel,
    String? etaLabel,
    String? outputPath,
    String? errorMessage,
    bool clearError = false,
    int? retryCount,
    String? thumbnailUrl,
    double? durationSec,
  }) {
    return DownloadJob(
      id: id,
      url: url,
      platform: platform,
      title: title ?? this.title,
      format: format ?? this.format,
      status: status ?? this.status,
      createdAtMs: createdAtMs,
      progress: progress ?? this.progress,
      speedLabel: speedLabel ?? this.speedLabel,
      etaLabel: etaLabel ?? this.etaLabel,
      outputPath: outputPath ?? this.outputPath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      retryCount: retryCount ?? this.retryCount,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      durationSec: durationSec ?? this.durationSec,
    );
  }
}
