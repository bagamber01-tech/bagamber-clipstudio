import 'download_models.dart';

/// Pure transition validator for the download queue state machine.
class DownloadStateMachine {
  const DownloadStateMachine();

  static const Map<DownloadStatus, Set<DownloadStatus>> _allowed =
      <DownloadStatus, Set<DownloadStatus>>{
    DownloadStatus.queued: <DownloadStatus>{
      DownloadStatus.downloading,
      DownloadStatus.paused,
      DownloadStatus.cancelled,
      DownloadStatus.failed,
    },
    DownloadStatus.downloading: <DownloadStatus>{
      DownloadStatus.paused,
      DownloadStatus.completed,
      DownloadStatus.failed,
      DownloadStatus.queued,
      DownloadStatus.cancelled,
    },
    DownloadStatus.paused: <DownloadStatus>{
      DownloadStatus.queued,
      DownloadStatus.cancelled,
    },
    DownloadStatus.failed: <DownloadStatus>{
      DownloadStatus.queued,
      DownloadStatus.cancelled,
    },
    DownloadStatus.cancelled: <DownloadStatus>{
      DownloadStatus.queued,
    },
    DownloadStatus.completed: <DownloadStatus>{},
  };

  bool canTransition(DownloadStatus from, DownloadStatus to) {
    if (from == to) return true;
    return _allowed[from]?.contains(to) ?? false;
  }

  DownloadJob transition(
    DownloadJob job,
    DownloadStatus next, {
    String? errorMessage,
    String? outputPath,
    double? progress,
  }) {
    if (!canTransition(job.status, next)) {
      throw StateError(
        'Invalid download transition: ${job.status.name} -> ${next.name}',
      );
    }
    return job.copyWith(
      status: next,
      errorMessage: errorMessage,
      clearError: next == DownloadStatus.queued || next == DownloadStatus.completed,
      outputPath: outputPath,
      progress: next == DownloadStatus.completed ? 1.0 : (progress ?? job.progress),
      speedLabel: next == DownloadStatus.downloading ? job.speedLabel : '',
      etaLabel: next == DownloadStatus.downloading ? job.etaLabel : '',
    );
  }

  /// Normalizes interrupted DOWNLOADING rows loaded after a crash or app restart.
  DownloadJob recoverAfterRestart(DownloadJob job, {required bool hasPartFile}) {
    if (job.status != DownloadStatus.downloading) return job;
    return job.copyWith(
      status: hasPartFile ? DownloadStatus.paused : DownloadStatus.queued,
      speedLabel: '',
      etaLabel: '',
    );
  }
}
