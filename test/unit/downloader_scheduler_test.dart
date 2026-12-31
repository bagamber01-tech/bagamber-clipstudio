import 'dart:async';
import 'dart:io';

import 'package:bagamber_clipstudio/core/downloader/download_models.dart';
import 'package:bagamber_clipstudio/core/downloader/download_scheduler.dart';
import 'package:bagamber_clipstudio/core/downloader/metadata_fetcher.dart';
import 'package:bagamber_clipstudio/core/downloader/queue_repository.dart';
import 'package:bagamber_clipstudio/core/downloader/ytdlp_progress_parser.dart';
import 'package:bagamber_clipstudio/core/security/engine_runtime.dart';
import 'package:bagamber_clipstudio/core/security/process_runner.dart';
import 'package:bagamber_clipstudio/core/storage/disk_space_guard.dart';
import 'package:bagamber_clipstudio/core/storage/media_publisher.dart';
import 'package:bagamber_clipstudio/core/storage/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);
  final Directory root;

  @override
  Future<Directory> downloadsDir() async => Directory(p.join(root.path, 'dl')).create(recursive: true);
  @override
  Future<Directory> clipsDir() async => Directory(p.join(root.path, 'clips')).create(recursive: true);
  @override
  Future<Directory> tempRoot() async => Directory(p.join(root.path, 'tmp')).create(recursive: true);
}

class _AlwaysOkDiskGuard extends DiskSpaceGuard {
  const _AlwaysOkDiskGuard();
  @override
  Future<DiskSpaceCheckResult> checkDirectory(String directoryPath, {int requiredBytes = 0}) async =>
      const DiskSpaceCheckResult(allowed: true, freeBytes: 10 * 1024 * 1024 * 1024);
}

void main() {
  sqfliteFfiInit();

  group('YtDlpProgressParser & MetadataFetcher', () {
    const parser = YtDlpProgressParser();

    test('parses percent, speed, ETA, and destination', () {
      final snap = parser.parseLine('[download]  47.5% of 10.00MiB at 2.30MiB/s ETA 00:05');
      expect(snap?.progress, closeTo(0.475, 0.001));
      expect(snap?.speedLabel, '2.30MiB/s');
      expect(snap?.etaLabel, '00:05');

      final dest = parser.parseLine('[download] Destination: /tmp/abc/item.mp4');
      expect(dest?.destinationPath, '/tmp/abc/item.mp4');
    });

    test('strips ANSI escapes and parses integer percent & structured Android progress', () {
      final ansi = parser.parseLine('\x1B[0;32m[download]  12% of ~10.00MiB at 1.20MiB/s ETA 00:08\x1B[0m');
      expect(ansi?.progress, closeTo(0.12, 0.001));
      expect(ansi?.speedLabel, '1.20MiB/s');
      expect(ansi?.etaLabel, '00:08');

      final synth = EngineRuntime.extractProgressLine(<String, Object?>{
        'line': '',
        'progress': 34.5,
        'etaSec': 75,
      });
      expect(synth, '[download] 34.5% ETA 01:15');
      final parsedSynth = parser.parseLine(synth!);
      expect(parsedSynth?.progress, closeTo(0.345, 0.001));
      expect(parsedSynth?.etaLabel, '01:15');

      final runtime = EngineRuntime();
      expect(identical(runtime.nativeEvents, runtime.nativeEvents), isTrue);
    });

    test('classifies HTTP 429, 403/signature, format, SSL, private/geo, network drop, disk full, and fallback ERROR line', () {
      expect(parser.classifyError('HTTP Error 429: Too Many Requests').isRetryable, isTrue);
      expect(parser.classifyError('HTTP Error 403: Forbidden').kind, DownloadErrorKind.extractorOutdated);
      expect(parser.classifyError('Requested format is not available').kind, DownloadErrorKind.formatUnavailable);
      expect(parser.classifyError('SSL: CERTIFICATE_VERIFY_FAILED').kind, DownloadErrorKind.sslError);
      expect(parser.classifyError('Private video. Sign in if you have access').kind, DownloadErrorKind.privateOrGeoBlocked);
      expect(parser.classifyError('Connection reset by peer').isRetryable, isTrue);
      expect(parser.classifyError('No space left on device').kind, DownloadErrorKind.diskFull);
      final unknown = parser.classifyError("ERROR: [generic] '--no-cache-dir' is not a valid URL");
      expect(unknown.kind, DownloadErrorKind.unknown);
      expect(unknown.userMessage, contains('--no-cache-dir'));
    });

    test('parses metadata JSON progressive stream and subtitles', () {
      const sample = '''
      {"title":"Demo Video","duration":125,"thumbnail":"https://img.example.com/t.jpg",
       "formats":[{"url":"https://cdn.example.com/v.mp4","vcodec":"avc1","acodec":"mp4a","height":1080}],
       "subtitles":{"en":[{"ext":"vtt","url":"https://sub.example.com/en.vtt"}]}}
      ''';
      final meta = MetadataFetcher.parseMetadataJson('https://youtube.com/watch?v=1', sample);
      expect(meta?.title, 'Demo Video');
      expect(meta?.directVideoUrl, 'https://cdn.example.com/v.mp4');
      expect(meta?.subtitleUrls['en'], 'https://sub.example.com/en.vtt');
    });
  });

  group('DownloadScheduler 4-parallel concurrency & lifecycle', () {
    test('enforces maxConcurrency=4 and completes all queued items via SQLite', () async {
      final tmp = await Directory.systemTemp.createTemp('bc_sched_');
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, onCreate: (d, _) => QueueRepository.createSchema(d)),
      );
      final repo = QueueRepository(testDatabase: db);
      final paths = _TempStoragePaths(tmp);
      var running = 0;
      var peak = 0;
      final done = Completer<void>();

      final scheduler = DownloadScheduler(
        repository: repo,
        storagePaths: paths,
        publisher: MediaPublisher(storagePaths: paths),
        diskGuard: const _AlwaysOkDiskGuard(),
        maxConcurrency: 4,
        cancelExecutor: (_) async {},
        executor: (job, outTpl, onLine) async {
          running++;
          if (running > peak) peak = running;
          await Future<void>.delayed(const Duration(milliseconds: 60));
          final target = outTpl.replaceAll('%(ext)s', 'mp4');
          await File(target).writeAsString('video');
          onLine('[download] 100.0% of 1MiB at 1MiB/s ETA 00:00');
          running--;
          return const ProcessExecutionResult(exitCode: 0, output: 'ok');
        },
        onJobsChanged: (jobs) {
          if (jobs.length == 6 && jobs.every((j) => j.status == DownloadStatus.completed)) {
            if (!done.isCompleted) done.complete();
          }
        },
      );

      await scheduler.initialize();
      await scheduler.enqueueUrls(
        List<String>.generate(6, (i) => 'https://youtube.com/watch?v=vid$i'),
        DownloadFormatPreset.mp41080,
      );
      await done.future.timeout(const Duration(seconds: 5));
      expect(peak, lessThanOrEqualTo(4));
      expect(peak, greaterThanOrEqualTo(2));
      expect((await repo.loadAll()).every((j) => j.status == DownloadStatus.completed), isTrue);

      await repo.close();
      await tmp.delete(recursive: true);
    });

    test('emits live intermediate progress updates before completion', () async {
      final tmp = await Directory.systemTemp.createTemp('bc_prog_');
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, onCreate: (d, _) => QueueRepository.createSchema(d)),
      );
      final repo = QueueRepository(testDatabase: db);
      final paths = _TempStoragePaths(tmp);
      final seenProgress = <double>[];
      final done = Completer<void>();

      final scheduler = DownloadScheduler(
        repository: repo,
        storagePaths: paths,
        publisher: MediaPublisher(storagePaths: paths),
        diskGuard: const _AlwaysOkDiskGuard(),
        maxConcurrency: 1,
        cancelExecutor: (_) async {},
        executor: (job, outTpl, onLine) async {
          onLine('[download]  10.0% of 10MiB at 1.0MiB/s ETA 00:09');
          onLine('[download]  55.5% of 10MiB at 2.0MiB/s ETA 00:03');
          onLine('[download] 100.0% of 10MiB at 2.0MiB/s ETA 00:00');
          final target = outTpl.replaceAll('%(ext)s', 'mp4');
          await File(target).writeAsString('video');
          return const ProcessExecutionResult(exitCode: 0, output: 'ok');
        },
        onJobsChanged: (jobs) {
          if (jobs.isEmpty) return;
          seenProgress.add(jobs.first.progress);
          if (jobs.first.status == DownloadStatus.completed && !done.isCompleted) {
            done.complete();
          }
        },
      );

      await scheduler.initialize();
      await scheduler.enqueueUrls(
        const <String>['https://youtube.com/shorts/demoProgress'],
        DownloadFormatPreset.mp41080,
      );
      await done.future.timeout(const Duration(seconds: 5));
      expect(seenProgress.any((v) => v > 0.09 && v < 0.11), isTrue);
      expect(seenProgress.any((v) => v > 0.54 && v < 0.56), isTrue);
      expect(seenProgress.last, closeTo(1.0, 0.001));

      await repo.close();
      await tmp.delete(recursive: true);
    });
  });
}
