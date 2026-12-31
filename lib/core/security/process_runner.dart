import 'dart:async';

/// Result returned from a parameterized child-process invocation.
class ProcessExecutionResult {
  const ProcessExecutionResult({
    required this.exitCode,
    required this.output,
    this.timedOut = false,
    this.cancelled = false,
    this.error,
  });

  final int exitCode;
  final String output;
  final bool timedOut;
  final bool cancelled;
  final String? error;

  bool get isSuccess => exitCode == 0 && !timedOut && !cancelled && error == null;
}

/// Safe process execution contract (parameterized arg arrays, shell: false).
abstract class ProcessRunner {
  Future<ProcessExecutionResult> run({
    required String jobId,
    required String executable,
    required List<String> args,
    Map<String, String> env = const <String, String>{},
    Duration timeout = const Duration(minutes: 10),
    void Function(String line)? onOutputLine,
  });

  Future<bool> cancel(String jobId);

  Future<void> cancelAll();
}
