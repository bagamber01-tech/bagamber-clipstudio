import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'process_runner.dart';
import 'process_runner_android.dart';
import 'process_runner_desktop.dart';

/// Runtime engine status snapshot returned by platform bootstrap & capability probes.
class EngineStatus {
  const EngineStatus({
    required this.ready,
    this.ytDlpVersion,
    this.ffmpegExecutable,
    this.ffprobeExecutable,
    this.ffmpegLibDir,
    this.qjsExecutable,
    this.fontsDir,
    this.fontconfigPath,
    this.error,
    this.capabilities = const <String, bool>{},
  });

  final bool ready;
  final String? ytDlpVersion;
  final String? ffmpegExecutable;
  final String? ffprobeExecutable;
  final String? ffmpegLibDir;
  final String? qjsExecutable;
  final String? fontsDir;
  final String? fontconfigPath;
  final String? error;
  final Map<String, bool> capabilities;
}

/// Unified platform bridge for bundled yt-dlp, FFmpeg, ffprobe, fonts, and events.
class EngineRuntime {
  EngineRuntime({
    ProcessRunner? processRunner,
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ??
            const MethodChannel('com.bagamber.clipstudio/engine'),
        _events = eventChannel ??
            const EventChannel('com.bagamber.clipstudio/events'),
        processRunner = processRunner ??
            (Platform.isAndroid
                ? AndroidProcessRunner(
                    methodChannel: methodChannel,
                    eventChannel: eventChannel,
                  )
                : DesktopProcessRunner());

  final MethodChannel _method;
  final EventChannel _events;
  final ProcessRunner processRunner;
  EngineStatus? _cached;

  EngineStatus? get cachedStatus => _cached;
  Stream<dynamic> get nativeEvents => _events.receiveBroadcastStream();

  Future<EngineStatus> initialize() async {
    if (Platform.isAndroid) {
      final raw = await _method.invokeMapMethod<String, Object?>('initEngine');
      final capsRaw = await _method.invokeMapMethod<String, Object?>('probeCapabilities');
      final caps = <String, bool>{};
      capsRaw?.forEach((k, v) {
        if (v is bool) caps[k] = v;
      });
      _cached = EngineStatus(
        ready: (raw?['ready'] as bool?) ?? false,
        ytDlpVersion: raw?['ytDlpVersion'] as String?,
        ffmpegExecutable: raw?['ffmpegExecutable'] as String?,
        ffprobeExecutable: raw?['ffprobeExecutable'] as String?,
        ffmpegLibDir: raw?['ffmpegLibDir'] as String?,
        qjsExecutable: raw?['qjsExecutable'] as String?,
        fontsDir: raw?['fontsDir'] as String?,
        fontconfigPath: raw?['fontconfigPath'] as String?,
        error: raw?['error'] as String?,
        capabilities: caps,
      );
      return _cached!;
    }
    _cached = _probeDesktopBinaries();
    return _cached!;
  }

  Future<ProcessExecutionResult> runYtDlp({
    required String jobId,
    required List<String> args,
    Duration timeout = const Duration(minutes: 20),
    void Function(String line)? onOutputLine,
  }) async {
    if (Platform.isAndroid) {
      StreamSubscription<dynamic>? sub;
      if (onOutputLine != null) {
        sub = _events.receiveBroadcastStream().listen((dynamic event) {
          if (event is Map &&
              event['type'] == 'line' &&
              event['jobId'] == jobId &&
              event['line'] is String) {
            onOutputLine(event['line'] as String);
          }
        });
      }
      try {
        final raw = await _method.invokeMapMethod<String, Object?>(
          'runYtDlp',
          <String, Object?>{'jobId': jobId, 'args': args},
        );
        return ProcessExecutionResult(
          exitCode: (raw?['exitCode'] as int?) ?? -1,
          output: (raw?['output'] as String?) ?? '',
          timedOut: (raw?['timedOut'] as bool?) ?? false,
          error: raw?['error'] as String?,
        );
      } finally {
        await sub?.cancel();
      }
    }
    final exe = _resolveDesktopTool('yt-dlp');
    return processRunner.run(
      jobId: jobId,
      executable: exe,
      args: args,
      timeout: timeout,
      onOutputLine: onOutputLine,
    );
  }

  Future<bool> cancelJob(String jobId) async {
    if (Platform.isAndroid) {
      final res = await _method.invokeMethod<bool>(
        'cancelProcess',
        <String, Object?>{'jobId': jobId},
      );
      return res ?? false;
    }
    return processRunner.cancel(jobId);
  }

  Future<void> cancelAll() async {
    if (Platform.isAndroid) {
      await _method.invokeMethod<bool>('cancelAllProcesses');
    } else {
      await processRunner.cancelAll();
    }
  }

  Future<Map<String, Object?>> updateYtDlp() async {
    if (!Platform.isAndroid) {
      final res = await runYtDlp(jobId: 'ytdlp_update', args: const <String>['-U']);
      return <String, Object?>{
        'ok': res.isSuccess,
        'status': res.isSuccess ? 'Updated' : (res.error ?? res.output),
      };
    }
    final raw = await _method.invokeMapMethod<String, Object?>('updateYtDlp');
    return raw ?? const <String, Object?>{'ok': false, 'error': 'No response'};
  }

  Future<String?> consumeSharedText() async {
    if (!Platform.isAndroid) return null;
    return _method.invokeMethod<String>('consumeSharedText');
  }

  Future<bool> openSystemFile(String path, String mimeType) async {
    if (Platform.isAndroid) {
      return (await _method.invokeMethod<bool>(
            'openFile',
            <String, Object?>{'path': path, 'mimeType': mimeType},
          )) ??
          false;
    }
    if (Platform.isWindows) {
      await Process.start('explorer', <String>[path], runInShell: false);
      return true;
    }
    return false;
  }

  Map<String, String> ffmpegEnv() {
    final env = <String, String>{};
    final status = _cached;
    if (status?.ffmpegLibDir != null && status!.ffmpegLibDir!.isNotEmpty) {
      env['LD_LIBRARY_PATH'] = status.ffmpegLibDir!;
    }
    if (status?.fontconfigPath != null && status!.fontconfigPath!.isNotEmpty) {
      env['FONTCONFIG_FILE'] = status.fontconfigPath!;
    }
    return env;
  }

  EngineStatus _probeDesktopBinaries() {
    final ffmpeg = _resolveDesktopTool('ffmpeg');
    final ffprobe = _resolveDesktopTool('ffprobe');
    final qjs = _resolveDesktopTool('qjs');
    return EngineStatus(
      ready: true,
      ffmpegExecutable: ffmpeg,
      ffprobeExecutable: ffprobe,
      qjsExecutable: File(qjs).existsSync() ? qjs : null,
      capabilities: <String, bool>{
        'desktopBinPath': File(ffmpeg).existsSync(),
      },
    );
  }

  String _resolveDesktopTool(String baseName) {
    final ext = Platform.isWindows ? '.exe' : '';
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final bundled = p.join(exeDir, 'bin', '$baseName$ext');
    if (File(bundled).existsSync()) return bundled;
    return '$baseName$ext';
  }
}
