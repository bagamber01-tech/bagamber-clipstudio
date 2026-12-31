import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/downloader/download_models.dart';
import '../core/downloader/download_scheduler.dart';
import '../core/downloader/ytdlp_args_builder.dart';
import 'app_providers.dart';
import 'settings_controller.dart';

enum QueueFilter { all, active, queued, paused, completed, failed }

class DownloaderState {
  const DownloaderState({
    this.jobs = const <DownloadJob>[],
    this.filter = QueueFilter.all,
    this.selectedFormat = DownloadFormatPreset.mp41080,
    this.maxConcurrency = 4,
    this.statusMessage,
    this.isBusy = false,
  });

  final List<DownloadJob> jobs;
  final QueueFilter filter;
  final DownloadFormatPreset selectedFormat;
  final int maxConcurrency;
  final String? statusMessage;
  final bool isBusy;

  List<DownloadJob> get filteredJobs => switch (filter) {
        QueueFilter.all => jobs,
        QueueFilter.active => jobs.where((j) => j.status == DownloadStatus.downloading).toList(),
        QueueFilter.queued => jobs.where((j) => j.status == DownloadStatus.queued).toList(),
        QueueFilter.paused => jobs.where((j) => j.status == DownloadStatus.paused).toList(),
        QueueFilter.completed => jobs.where((j) => j.status == DownloadStatus.completed).toList(),
        QueueFilter.failed => jobs.where((j) => j.status == DownloadStatus.failed).toList(),
      };

  int get activeCount => jobs.where((j) => j.status == DownloadStatus.downloading).length;

  DownloaderState copyWith({
    List<DownloadJob>? jobs,
    QueueFilter? filter,
    DownloadFormatPreset? selectedFormat,
    int? maxConcurrency,
    String? statusMessage,
    bool clearMessage = false,
    bool? isBusy,
  }) =>
      DownloaderState(
        jobs: jobs ?? this.jobs,
        filter: filter ?? this.filter,
        selectedFormat: selectedFormat ?? this.selectedFormat,
        maxConcurrency: maxConcurrency ?? this.maxConcurrency,
        statusMessage: clearMessage ? null : (statusMessage ?? this.statusMessage),
        isBusy: isBusy ?? this.isBusy,
      );
}

class DownloaderController extends Notifier<DownloaderState> {
  DownloadScheduler? _scheduler;
  final YtDlpArgsBuilder _args = const YtDlpArgsBuilder();

  @override
  DownloaderState build() {
    ref.onDispose(() {
      _scheduler = null;
    });
    return const DownloaderState();
  }

  DownloadScheduler _ensureScheduler() {
    if (_scheduler != null) return _scheduler!;
    final runtime = ref.read(engineRuntimeProvider);
    final paths = ref.read(storagePathsProvider);
    _scheduler = DownloadScheduler(
      repository: ref.read(queueRepositoryProvider),
      storagePaths: paths,
      maxConcurrency: ref.read(settingsControllerProvider).maxConcurrency,
      validator: (raw) {
        final check = ref.read(urlValidatorProvider).validateMediaUrl(raw);
        if (!check.isValid) return null;
        return (check.uri!.toString(), check.platform!, check.uri!.host);
      },
      executor: (job, outTemplate, onLine) {
        final settings = ref.read(settingsControllerProvider);
        final args = _args.buildDownloadArgs(
          url: job.url,
          outputTemplate: outTemplate,
          format: job.format,
          cookiesFilePath: settings.cookiesFilePath,
          ffmpegLocation: runtime.cachedStatus?.ffmpegExecutable,
          jsRuntimePath: runtime.cachedStatus?.qjsExecutable,
        );
        return runtime.runYtDlp(jobId: job.id, args: args, onOutputLine: onLine);
      },
      cancelExecutor: runtime.cancelJob,
      onJobsChanged: (jobs) {
        state = state.copyWith(jobs: jobs);
      },
    );
    return _scheduler!;
  }

  Future<void> initialize() async {
    try {
      await _ensureScheduler().initialize();
    } catch (_) {
      state = state.copyWith(statusMessage: 'Unable to open queue database.');
    }
  }

  void setFilter(QueueFilter filter) => state = state.copyWith(filter: filter);
  void setFormat(DownloadFormatPreset fmt) => state = state.copyWith(selectedFormat: fmt);

  void setMaxConcurrency(int count) {
    final safe = count.clamp(1, 4);
    ref.read(settingsControllerProvider.notifier).setMaxConcurrency(safe);
    _ensureScheduler().setMaxConcurrency(safe);
    state = state.copyWith(maxConcurrency: safe);
  }

  Future<String?> readClipboardUrl() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      state = state.copyWith(statusMessage: 'Clipboard is empty.');
      return null;
    }
    return text;
  }

  Future<void> enqueueRawText(String rawText, {bool startImmediately = true}) async {
    final lines = rawText
        .split(RegExp(r'[\r\n\s]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      state = state.copyWith(statusMessage: 'Please enter one or more video links.');
      return;
    }
    state = state.copyWith(isBusy: true);
    final added = await _ensureScheduler().enqueueUrls(
      lines,
      state.selectedFormat,
      startImmediately: startImmediately,
    );
    state = state.copyWith(
      isBusy: false,
      statusMessage: added > 0
          ? 'Added $added link(s) to queue (${state.selectedFormat.label}).'
          : 'No new valid http/https links found.',
    );
  }

  Future<void> importUrlListFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['txt'],
    );
    final path = picked.isNotEmpty ? picked.first.path : null;
    if (path == null) return;
    final content = await File(path).readAsString();
    await enqueueRawText(content, startImmediately: true);
  }

  Future<void> inspectUrl(String rawUrl) async {
    final check = ref.read(urlValidatorProvider).validateMediaUrl(rawUrl);
    if (!check.isValid) {
      state = state.copyWith(statusMessage: check.error);
      return;
    }
    state = state.copyWith(isBusy: true, statusMessage: 'Inspecting link metadata...');
    final meta = await ref.read(metadataFetcherProvider).fetch(
          check.uri!.toString(),
          cookiesFilePath: ref.read(settingsControllerProvider).cookiesFilePath,
        );
    state = state.copyWith(
      isBusy: false,
      statusMessage: meta != null
          ? 'Found: ${meta.title}'
          : 'Could not inspect link metadata (private/blocked or timeout).',
    );
  }

  Future<void> pauseItem(String id) => _ensureScheduler().pauseItem(id);
  Future<void> resumeItem(String id) => _ensureScheduler().resumeItem(id);
  Future<void> retryItem(String id) => _ensureScheduler().retryItem(id);
  Future<void> cancelItem(String id) => _ensureScheduler().cancelItem(id);
  Future<void> removeItem(String id) => _ensureScheduler().removeItem(id);
  Future<void> pauseAll() => _ensureScheduler().pauseAll();
  Future<void> resumeAll() => _ensureScheduler().resumeAll();
  Future<void> retryAllFailed() => _ensureScheduler().retryAllFailed();
  Future<void> cancelAll() => _ensureScheduler().cancelAll();
  Future<void> clearCompleted() => _ensureScheduler().clearCompleted();
}

final downloaderControllerProvider =
    NotifierProvider<DownloaderController, DownloaderState>(DownloaderController.new);
