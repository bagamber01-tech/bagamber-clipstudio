import 'dart:async';

import '../storage/disk_space_guard.dart';
import '../storage/media_publisher.dart';
import '../storage/storage_paths.dart';
import 'background_notifier.dart';
import 'download_job_runner.dart';
import 'download_models.dart';
import 'download_state_machine.dart';
import 'queue_repository.dart';
import 'ytdlp_args_builder.dart';
import 'ytdlp_progress_parser.dart';
import '../security/url_validator.dart';

export 'download_job_runner.dart' show DownloadExecutorFn;

/// 1..4 parallel bulk download scheduler backed by SQLite queue and state machine.
class DownloadScheduler {
  DownloadScheduler({
    required this.repository,
    required DownloadExecutorFn executor,
    required this.cancelExecutor,
    StoragePaths? storagePaths,
    MediaPublisher? publisher,
    DiskSpaceGuard? diskGuard,
    BackgroundNotifier? notifier,
    this._validator,
    DownloadStateMachine? stateMachine,
    YtDlpProgressParser? parser,
    int maxConcurrency = 4,
    this.onJobsChanged,
  })  : _notifier = notifier ?? BackgroundNotifier(),
        _sm = stateMachine ?? const DownloadStateMachine(),
        _runner = DownloadJobRunner(
          executor: executor,
          paths: storagePaths ?? const StoragePaths(),
          publisher: publisher ?? MediaPublisher(storagePaths: storagePaths),
          diskGuard: diskGuard ?? const DiskSpaceGuard(),
          parser: parser ?? const YtDlpProgressParser(),
        ),
        _maxConcurrency = maxConcurrency.clamp(1, 4);

  final QueueRepository repository;
  final Future<void> Function(String jobId) cancelExecutor;
  final BackgroundNotifier _notifier;
  final DownloadStateMachine _sm;
  final DownloadJobRunner _runner;
  final UrlValidatorLike? _validator;
  final void Function(List<DownloadJob> jobs)? onJobsChanged;

  final List<DownloadJob> _jobs = <DownloadJob>[];
  final Set<String> _runningIds = <String>{};
  final Set<String> _pauseRequested = <String>{};
  final Set<String> _cancelRequested = <String>{};
  int _maxConcurrency;
  static const int _maxAutoRetries = 2;

  List<DownloadJob> get jobs => List<DownloadJob>.unmodifiable(_jobs);
  int get maxConcurrency => _maxConcurrency;
  int get activeCount => _runningIds.length;

  Future<void> initialize() async {
    final loaded = await repository.loadAll();
    _jobs
      ..clear()
      ..addAll(loaded.map((j) => _sm.recoverAfterRestart(j, hasPartFile: false)));
    await repository.upsertAll(_jobs);
    _emit();
  }

  void setMaxConcurrency(int count) {
    _maxConcurrency = count.clamp(1, 4);
    _pump();
  }

  Future<int> enqueueUrls(
    List<String> rawUrls,
    DownloadFormatPreset format, {
    bool startImmediately = true,
  }) async {
    final added = <DownloadJob>[];
    final seen = _jobs.map((j) => j.url).toSet();
    for (final raw in rawUrls) {
      final res = _validator != null ? _validator(raw) : _defaultValidate(raw);
      if (res == null || seen.contains(res.$1)) continue;
      seen.add(res.$1);
      final id = 'dl_${DateTime.now().microsecondsSinceEpoch}_${added.length}';
      added.add(
        DownloadJob(
          id: id,
          url: res.$1,
          platform: res.$2,
          title: res.$3,
          format: format,
          status: startImmediately ? DownloadStatus.queued : DownloadStatus.paused,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
    if (added.isEmpty) return 0;
    _jobs.insertAll(0, added);
    await repository.upsertAll(added);
    _emit();
    if (startImmediately) _pump();
    return added.length;
  }

  Future<void> pauseItem(String id) async {
    final idx = _indexOf(id);
    if (idx < 0) return;
    final job = _jobs[idx];
    if (job.status == DownloadStatus.queued) {
      await _finishStatus(id, DownloadStatus.paused);
    } else if (job.status == DownloadStatus.downloading) {
      _pauseRequested.add(id);
      await cancelExecutor(id);
    }
  }

  Future<void> resumeItem(String id) async {
    final idx = _indexOf(id);
    if (idx < 0 || _jobs[idx].status != DownloadStatus.paused) return;
    await _finishStatus(id, DownloadStatus.queued);
    _pump();
  }

  Future<void> retryItem(String id) async {
    final idx = _indexOf(id);
    if (idx < 0) return;
    final st = _jobs[idx].status;
    if (st == DownloadStatus.failed || st == DownloadStatus.cancelled) {
      _jobs[idx] = _sm.transition(_jobs[idx], DownloadStatus.queued).copyWith(retryCount: 0, progress: 0);
      await repository.upsert(_jobs[idx]);
      _emit();
      _pump();
    }
  }

  Future<void> cancelItem(String id) async {
    final idx = _indexOf(id);
    if (idx < 0) return;
    final job = _jobs[idx];
    if (job.status == DownloadStatus.downloading) {
      _cancelRequested.add(id);
      await cancelExecutor(id);
    } else if (_sm.canTransition(job.status, DownloadStatus.cancelled)) {
      await _finishStatus(id, DownloadStatus.cancelled);
    }
  }

  Future<void> pauseAll() async {
    for (final id in _jobs.map((j) => j.id).toList()) {
      await pauseItem(id);
    }
  }

  Future<void> resumeAll() async {
    for (final j in _jobs.where((j) => j.status == DownloadStatus.paused).toList()) {
      await resumeItem(j.id);
    }
  }

  Future<void> retryAllFailed() async {
    for (final j in _jobs.where((j) => j.status == DownloadStatus.failed).toList()) {
      await retryItem(j.id);
    }
  }

  Future<void> cancelAll() async {
    for (final j in _jobs.toList()) {
      if (j.status != DownloadStatus.completed && j.status != DownloadStatus.cancelled) {
        await cancelItem(j.id);
      }
    }
  }

  Future<void> clearCompleted() async {
    _jobs.removeWhere(
      (j) => j.status == DownloadStatus.completed || j.status == DownloadStatus.cancelled,
    );
    await repository.deleteByStatuses(
      const <DownloadStatus>{DownloadStatus.completed, DownloadStatus.cancelled},
    );
    _emit();
  }

  Future<void> removeItem(String id) async {
    await cancelItem(id);
    _jobs.removeWhere((j) => j.id == id);
    await repository.deleteById(id);
    _emit();
  }

  void _pump() {
    while (_runningIds.length < _maxConcurrency) {
      final nextIdx = _jobs.indexWhere((j) => j.status == DownloadStatus.queued);
      if (nextIdx < 0) break;
      final job = _jobs[nextIdx];
      _jobs[nextIdx] = _sm.transition(job, DownloadStatus.downloading);
      _runningIds.add(job.id);
      unawaited(repository.upsert(_jobs[nextIdx]));
      unawaited(_runJob(_jobs[nextIdx]));
    }
    _emit();
    _syncNotification();
  }

  Future<void> _runJob(DownloadJob initial) async {
    int lastNotifyMs = 0;
    final result = await _runner.execute(
      initial,
      onProgress: (snap) {
        final idx = _indexOf(initial.id);
        if (idx < 0) return;
        _jobs[idx] = _jobs[idx].copyWith(
          progress: snap.progress ?? _jobs[idx].progress,
          speedLabel: snap.speedLabel ?? _jobs[idx].speedLabel,
          etaLabel: snap.etaLabel ?? _jobs[idx].etaLabel,
        );
        _emit();
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastNotifyMs >= 400 || (snap.progress ?? 0) >= 1.0) {
          lastNotifyMs = now;
          _syncNotification();
        }
      },
    );

    if (_cancelRequested.remove(initial.id)) {
      await _finishStatus(initial.id, DownloadStatus.cancelled);
    } else if (_pauseRequested.remove(initial.id)) {
      await _finishStatus(initial.id, DownloadStatus.paused);
    } else if (result.isSuccess) {
      await _finishStatus(initial.id, DownloadStatus.completed, outputPath: result.outputPath);
    } else if (result.isRetryable && initial.retryCount < _maxAutoRetries) {
      final idx = _indexOf(initial.id);
      if (idx >= 0) {
        _jobs[idx] = _sm.transition(_jobs[idx], DownloadStatus.queued).copyWith(
              retryCount: initial.retryCount + 1,
              errorMessage: result.error,
            );
        await repository.upsert(_jobs[idx]);
      }
      await Future<void>.delayed(Duration(milliseconds: 200 * (initial.retryCount + 1)));
    } else {
      await _finishStatus(initial.id, DownloadStatus.failed, error: result.error);
    }
    _runningIds.remove(initial.id);
    _pump();
  }

  Future<void> _finishStatus(
    String id,
    DownloadStatus status, {
    String? error,
    String? outputPath,
  }) async {
    final idx = _indexOf(id);
    if (idx < 0) return;
    final next = _sm.transition(_jobs[idx], status, errorMessage: error, outputPath: outputPath);
    _jobs[idx] = next;
    await repository.upsert(next);
    _emit();
  }

  int _indexOf(String id) => _jobs.indexWhere((j) => j.id == id);
  void _emit() => onJobsChanged?.call(List<DownloadJob>.unmodifiable(_jobs));

  void _syncNotification() {
    final active = _runningIds.length;
    final avgPct = active == 0
        ? -1
        : (_jobs.where((j) => j.status == DownloadStatus.downloading).map((j) => j.progress).fold<double>(0, (a, b) => a + b) / active * 100).round();
    unawaited(_notifier.update(activeCount: active, title: 'Bagamber ClipStudio', text: active == 0 ? 'Idle' : 'Downloading $active item(s)...', percent: avgPct));
  }
}

typedef UrlValidatorLike = (String normalized, MediaPlatform platform, String host)? Function(String raw);

(String, MediaPlatform, String)? _defaultValidate(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  final s = uri.scheme.toLowerCase();
  if (s != 'http' && s != 'https') return null;
  return (uri.toString(), const UrlValidator().detectPlatform(uri.host), uri.host);
}

YtDlpArgsBuilder defaultYtDlpArgsBuilder() => const YtDlpArgsBuilder();
