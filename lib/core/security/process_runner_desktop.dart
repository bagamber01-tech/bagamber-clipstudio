import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'process_runner.dart';
import 'windows_job_object.dart';

/// Desktop parameterized ProcessRunner (`runInShell: false`) with Job Object & tree kill.
class DesktopProcessRunner implements ProcessRunner {
  final Map<String, Process> _active = <String, Process>{};
  final Map<String, WindowsJobObject> _jobs = <String, WindowsJobObject>{};
  final Set<String> _cancelled = <String>{};

  @override
  Future<ProcessExecutionResult> run({
    required String jobId,
    required String executable,
    required List<String> args,
    Map<String, String> env = const <String, String>{},
    Duration timeout = const Duration(minutes: 10),
    void Function(String line)? onOutputLine,
  }) async {
    _cancelled.remove(jobId);
    final outBuf = StringBuffer();
    Process? proc;
    StreamSubscription<String>? stdoutSub;
    StreamSubscription<String>? stderrSub;
    Timer? timer;
    var timedOut = false;

    try {
      proc = await Process.start(
        executable,
        args,
        environment: env.isEmpty ? null : env,
        runInShell: false,
      );
      _active[jobId] = proc;
      final job = WindowsJobObject.create();
      if (job != null && job.assignPid(proc.pid)) {
        _jobs[jobId] = job;
      } else {
        job?.terminateAndClose();
      }

      void collect(String line) {
        if (outBuf.length < 32768) {
          outBuf.writeln(line);
        }
        onOutputLine?.call(line);
      }

      stdoutSub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(collect);
      stderrSub = proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(collect);

      timer = Timer(timeout, () {
        timedOut = true;
        unawaited(_killTree(jobId, proc!));
      });

      final code = await proc.exitCode;
      return ProcessExecutionResult(
        exitCode: code,
        output: outBuf.toString(),
        timedOut: timedOut,
        cancelled: _cancelled.contains(jobId),
      );
    } on ProcessException catch (err) {
      return ProcessExecutionResult(
        exitCode: -1,
        output: outBuf.toString(),
        error: err.message,
      );
    } finally {
      timer?.cancel();
      await stdoutSub?.cancel();
      await stderrSub?.cancel();
      _active.remove(jobId);
      _jobs.remove(jobId)?.terminateAndClose();
    }
  }

  @override
  Future<bool> cancel(String jobId) async {
    _cancelled.add(jobId);
    final proc = _active[jobId];
    if (proc == null) return false;
    await _killTree(jobId, proc);
    return true;
  }

  @override
  Future<void> cancelAll() async {
    final ids = _active.keys.toList();
    for (final id in ids) {
      await cancel(id);
    }
  }

  Future<void> _killTree(String jobId, Process proc) async {
    final job = _jobs.remove(jobId);
    if (job != null) {
      job.terminateAndClose();
      return;
    }
    if (Platform.isWindows) {
      try {
        await Process.run(
          'taskkill',
          <String>['/T', '/F', '/PID', '${proc.pid}'],
          runInShell: false,
        );
      } catch (_) {
        proc.kill(ProcessSignal.sigkill);
      }
    } else {
      proc.kill(ProcessSignal.sigterm);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      proc.kill(ProcessSignal.sigkill);
    }
  }
}
