import 'dart:io';

import 'package:path/path.dart' as p;

import '../security/process_runner.dart';
import '../storage/disk_space_guard.dart';
import '../storage/media_publisher.dart';
import '../storage/storage_paths.dart';
import '../storage/temp_workspace.dart';
import 'download_models.dart';
import 'ytdlp_progress_parser.dart';

typedef DownloadExecutorFn = Future<ProcessExecutionResult> Function(
  DownloadJob job,
  String outputTemplate,
  void Function(String line) onLine,
);

/// Outcome of executing a single download job inside its scoped temp workspace.
class JobRunResult {
  const JobRunResult.completed(this.outputPath)
      : error = null,
        isRetryable = false;

  const JobRunResult.failed(this.error, {required this.isRetryable})
      : outputPath = null;

  final String? outputPath;
  final String? error;
  final bool isRetryable;

  bool get isSuccess => outputPath != null && error == null;
}

/// Runs one download item inside an isolated temp workspace with disk check & publishing.
class DownloadJobRunner {
  const DownloadJobRunner({
    required this.executor,
    required this.paths,
    required this.publisher,
    required this.diskGuard,
    required this.parser,
  });

  final DownloadExecutorFn executor;
  final StoragePaths paths;
  final MediaPublisher publisher;
  final DiskSpaceGuard diskGuard;
  final YtDlpProgressParser parser;

  Future<JobRunResult> execute(
    DownloadJob job, {
    required void Function(YtDlpProgressSnapshot snap) onProgress,
  }) async {
    final tempRoot = await paths.tempRoot();
    final disk = await diskGuard.checkDirectory(tempRoot.path);
    if (!disk.allowed) {
      return JobRunResult.failed(
        disk.warningMessage ?? 'Not enough storage space.',
        isRetryable: false,
      );
    }
    return TempWorkspace.withWorkspace(tempRoot.path, (ws) async {
      final template = p.join(ws.path, 'item.%(ext)s');
      String? lastDest;
      final res = await executor(job, template, (line) {
        final snap = parser.parseLine(line);
        if (snap == null) return;
        if (snap.destinationPath != null) lastDest = snap.destinationPath;
        onProgress(snap);
      });
      if (!res.isSuccess) {
        final combined = <String>[
          if (res.error != null && res.error!.trim().isNotEmpty) res.error!,
          if (res.output.trim().isNotEmpty) res.output,
        ].join('\n');
        final classified = parser.classifyError(combined);
        return JobRunResult.failed(
          classified.userMessage,
          isRetryable: classified.isRetryable,
        );
      }
      final outFile = await _findOutputFile(ws, lastDest);
      if (outFile == null) {
        return const JobRunResult.failed('Output file not found.', isRetryable: false);
      }
      final ext = p.extension(outFile.path);
      final saved = await publisher.publish(
        sourcePath: outFile.path,
        desiredTitle: job.title,
        extension: ext.isEmpty ? (job.format.isAudioOnly ? '.mp3' : '.mp4') : ext,
        isClip: false,
      );
      return JobRunResult.completed(saved);
    });
  }

  Future<File?> _findOutputFile(TempWorkspace ws, String? hintedPath) async {
    if (hintedPath != null && await File(hintedPath).exists()) return File(hintedPath);
    await for (final entity in ws.directory.list(recursive: false)) {
      if (entity is File && !entity.path.endsWith('.part') && !entity.path.endsWith('.ytdl')) {
        return entity;
      }
    }
    return null;
  }
}
