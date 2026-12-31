import 'dart:io';

/// Preflight storage check guarding against disk-full crashes before downloads/renders.
class DiskSpaceCheckResult {
  const DiskSpaceCheckResult({
    required this.allowed,
    required this.freeBytes,
    this.warningMessage,
  });

  final bool allowed;
  final int? freeBytes;
  final String? warningMessage;

  double? get freeMb => freeBytes == null ? null : freeBytes! / (1024 * 1024);
}

class DiskSpaceGuard {
  const DiskSpaceGuard();

  static const int minFreeBytesDefault = 300 * 1024 * 1024; // 300 MB floor

  Future<DiskSpaceCheckResult> checkDirectory(
    String directoryPath, {
    int requiredBytes = minFreeBytesDefault,
  }) async {
    try {
      if (Platform.isWindows) {
        final drive = directoryPath.length >= 2 && directoryPath[1] == ':'
            ? directoryPath.substring(0, 2)
            : '';
        if (drive.isNotEmpty) {
          final res = await Process.run(
            'powershell',
            <String>[
              '-NoProfile',
              '-Command',
              '(Get-PSDrive -Name ${drive[0]}).Free',
            ],
            runInShell: false,
          );
          final parsed = int.tryParse(res.stdout.toString().trim());
          return _evaluate(parsed, requiredBytes);
        }
      } else {
        final res = await Process.run(
          'df',
          <String>['-k', directoryPath],
          runInShell: false,
        );
        final lines = res.stdout.toString().trim().split('\n');
        if (lines.length >= 2) {
          final cols = lines[1].trim().split(RegExp(r'\s+'));
          if (cols.length >= 4) {
            final kb = int.tryParse(cols[3]);
            if (kb != null) {
              return _evaluate(kb * 1024, requiredBytes);
            }
          }
        }
      }
    } catch (_) {
      // If OS probe unavailable, allow gracefully rather than blocking valid renders.
    }
    return const DiskSpaceCheckResult(allowed: true, freeBytes: null);
  }

  DiskSpaceCheckResult _evaluate(int? freeBytes, int requiredBytes) {
    if (freeBytes == null) {
      return const DiskSpaceCheckResult(allowed: true, freeBytes: null);
    }
    if (freeBytes < requiredBytes) {
      final freeMb = (freeBytes / (1024 * 1024)).round();
      final reqMb = (requiredBytes / (1024 * 1024)).round();
      return DiskSpaceCheckResult(
        allowed: false,
        freeBytes: freeBytes,
        warningMessage:
            'Not enough storage space ($freeMb MB free, need at least $reqMb MB). Free space and retry.',
      );
    }
    return DiskSpaceCheckResult(allowed: true, freeBytes: freeBytes);
  }
}
