import 'dart:async';

import 'package:flutter/services.dart';

import 'process_runner.dart';

/// Android MethodChannel bridge delegating binary execution to Kotlin SafeProcessRunner.
class AndroidProcessRunner implements ProcessRunner {
  AndroidProcessRunner({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    Stream<dynamic>? eventStream,
  })  : _method = methodChannel ??
            const MethodChannel('com.bagamber.clipstudio/engine'),
        _events = eventChannel ??
            const EventChannel('com.bagamber.clipstudio/events'),
        _sharedStream = eventStream;

  final MethodChannel _method;
  final EventChannel _events;
  Stream<dynamic>? _sharedStream;

  Stream<dynamic> get _eventStream => _sharedStream ??= _events.receiveBroadcastStream();

  @override
  Future<ProcessExecutionResult> run({
    required String jobId,
    required String executable,
    required List<String> args,
    Map<String, String> env = const <String, String>{},
    Duration timeout = const Duration(minutes: 10),
    void Function(String line)? onOutputLine,
  }) async {
    StreamSubscription<dynamic>? sub;
    if (onOutputLine != null) {
      sub = _eventStream.listen((dynamic event) {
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
        'runProcess',
        <String, Object?>{
          'jobId': jobId,
          'executable': executable,
          'args': args,
          'env': env,
          'timeoutSec': timeout.inSeconds,
        },
      );
      if (raw == null) {
        return const ProcessExecutionResult(
          exitCode: -1,
          output: '',
          error: 'Empty native runner response.',
        );
      }
      return ProcessExecutionResult(
        exitCode: (raw['exitCode'] as int?) ?? -1,
        output: (raw['output'] as String?) ?? '',
        timedOut: (raw['timedOut'] as bool?) ?? false,
        error: raw['error'] as String?,
      );
    } on PlatformException catch (err) {
      return ProcessExecutionResult(
        exitCode: -1,
        output: '',
        error: err.message ?? err.code,
      );
    } finally {
      await sub?.cancel();
    }
  }

  @override
  Future<bool> cancel(String jobId) async {
    final result = await _method.invokeMethod<bool>(
      'cancelProcess',
      <String, Object?>{'jobId': jobId},
    );
    return result ?? false;
  }

  @override
  Future<void> cancelAll() async {
    await _method.invokeMethod<bool>('cancelAllProcesses');
  }
}
