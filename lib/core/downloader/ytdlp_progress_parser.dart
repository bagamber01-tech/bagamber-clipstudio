import '../security/redacted_logger.dart';

/// Parsed yt-dlp stdout progress snapshot.
class YtDlpProgressSnapshot {
  const YtDlpProgressSnapshot({
    this.progress,
    this.speedLabel,
    this.etaLabel,
    this.destinationPath,
  });

  final double? progress;
  final String? speedLabel;
  final String? etaLabel;
  final String? destinationPath;
}

/// High-level error classification for actionable UI messages and retry policy.
enum DownloadErrorKind {
  rateLimited,
  extractorOutdated,
  formatUnavailable,
  privateOrGeoBlocked,
  networkDropped,
  sslError,
  diskFull,
  unsupportedOrRemoved,
  unknown,
}

class ClassifiedDownloadError {
  const ClassifiedDownloadError({
    required this.kind,
    required this.userMessage,
    required this.isRetryable,
  });

  final DownloadErrorKind kind;
  final String userMessage;
  final bool isRetryable;
}

/// Parses yt-dlp progress output lines and classifies runtime failures safely.
class YtDlpProgressParser {
  const YtDlpProgressParser();

  static final RegExp _ansiRx = RegExp(r'\x1B\[[0-9;]*[A-Za-z]');
  static final RegExp _percentRx = RegExp(r'\[download\]\s+(\d+(?:\.\d+)?)%');
  static final RegExp _speedRx = RegExp(r'\bat\s+([^\s]+\/s)');
  static final RegExp _etaRx = RegExp(r'\bETA\s+(\d{1,2}:\d{2}(?::\d{2})?|Unknown)');
  static final RegExp _destRx = RegExp(r'\[(?:download|Merger|ExtractAudio)\]\s+(?:Destination:\s+|Merging formats into\s+"?)([^"\r\n]+)');

  YtDlpProgressSnapshot? parseLine(String rawLine) {
    final line = rawLine.replaceAll(_ansiRx, '').trim();
    if (line.isEmpty) return null;
    final pctMatch = _percentRx.firstMatch(line);
    final destMatch = _destRx.firstMatch(line);
    if (pctMatch == null && destMatch == null) return null;
    final pct = pctMatch != null ? double.tryParse(pctMatch.group(1)!) : null;
    return YtDlpProgressSnapshot(
      progress: pct == null ? null : (pct / 100.0).clamp(0.0, 1.0),
      speedLabel: _speedRx.firstMatch(line)?.group(1),
      etaLabel: _etaRx.firstMatch(line)?.group(1),
      destinationPath: destMatch?.group(1)?.trim(),
    );
  }

  ClassifiedDownloadError classifyError(String rawOutput) {
    final low = rawOutput.toLowerCase();
    if (low.contains('http error 429') || low.contains('too many requests')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.rateLimited,
        userMessage: 'Platform temporarily rate-limited requests (HTTP 429). Retrying shortly.',
        isRetryable: true,
      );
    }
    if (low.contains('no space left') || low.contains('disk full')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.diskFull,
        userMessage: 'Not enough storage space to finish saving this file.',
        isRetryable: false,
      );
    }
    if (low.contains('http error 403') ||
        low.contains('n challenge') ||
        low.contains('signature extraction') ||
        low.contains('unable to extract player')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.extractorOutdated,
        userMessage:
            'YouTube rejected this extractor version (403/signature). Open Settings → Update yt-dlp, then tap Retry.',
        isRetryable: false,
      );
    }
    if (low.contains('requested format is not available') ||
        low.contains('format is not available')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.formatUnavailable,
        userMessage: 'Selected quality is unavailable for this video. Try Best MP4 or 480p MP4.',
        isRetryable: false,
      );
    }
    if (low.contains('certificate_verify_failed') ||
        low.contains('sslerror') ||
        low.contains('ssl: ')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.sslError,
        userMessage: 'SSL certificate error. Check your device date/time and network.',
        isRetryable: false,
      );
    }
    if (low.contains('private video') ||
        low.contains('sign in to confirm') ||
        low.contains('not available in your country') ||
        low.contains('geo-restricted') ||
        low.contains('age-restricted') ||
        low.contains('login required')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.privateOrGeoBlocked,
        userMessage:
            'Video is private, geo-blocked, or requires sign-in cookies (optional import in Settings).',
        isRetryable: false,
      );
    }
    if (low.contains('connection reset') ||
        low.contains('timed out') ||
        low.contains('network is unreachable') ||
        low.contains('temporary failure in name resolution') ||
        low.contains('broken pipe')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.networkDropped,
        userMessage: 'Connection dropped. Tap Resume or Retry to continue from saved progress.',
        isRetryable: true,
      );
    }
    if (low.contains('video unavailable') ||
        low.contains('has been removed') ||
        low.contains('unsupported url') ||
        low.contains('http error 404')) {
      return const ClassifiedDownloadError(
        kind: DownloadErrorKind.unsupportedOrRemoved,
        userMessage: 'Video link is unavailable, removed, or unsupported.',
        isRetryable: false,
      );
    }
    final detail = _extractConciseErrorLine(rawOutput);
    return ClassifiedDownloadError(
      kind: DownloadErrorKind.unknown,
      userMessage: detail != null
          ? 'Download failed: $detail'
          : 'Download failed. Check the link and connection, then tap Retry.',
      isRetryable: false,
    );
  }

  String? _extractConciseErrorLine(String raw) {
    final redactor = RedactedLogger();
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return null;
    final picked = lines.lastWhere(
      (l) => l.toUpperCase().startsWith('ERROR:') || l.toLowerCase().contains('error:'),
      orElse: () => lines.last,
    );
    final safe = redactor.redact(picked).replaceAll(RegExp(r'^ERROR:\s*'), '').trim();
    if (safe.isEmpty) return null;
    return safe.length > 140 ? '${safe.substring(0, 137)}...' : safe;
  }
}
