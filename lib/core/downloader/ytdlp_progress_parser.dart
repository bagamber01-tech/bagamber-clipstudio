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
  privateOrGeoBlocked,
  networkDropped,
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

  static final RegExp _percentRx = RegExp(r'\[download\]\s+(\d+(?:\.\d+)?)%');
  static final RegExp _speedRx = RegExp(r'\bat\s+([^\s]+\/s)');
  static final RegExp _etaRx = RegExp(r'\bETA\s+(\d{1,2}:\d{2}(?::\d{2})?|Unknown)');
  static final RegExp _destRx = RegExp(r'\[(?:download|Merger|ExtractAudio)\]\s+(?:Destination:\s+|Merging formats into\s+"?)([^"\r\n]+)');

  YtDlpProgressSnapshot? parseLine(String rawLine) {
    final line = rawLine.trim();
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
    return const ClassifiedDownloadError(
      kind: DownloadErrorKind.unknown,
      userMessage: 'Download failed. Check the link and connection, then tap Retry.',
      isRetryable: false,
    );
  }
}
