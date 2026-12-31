import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Manages scoped ASCII UUID temp workspaces with guaranteed cleanup.
class TempWorkspace {
  TempWorkspace._(this.directory);

  final Directory directory;
  static const Uuid _uuid = Uuid();

  String get path => directory.path;

  /// Creates an isolated ASCII-only UUID directory under [baseTempDir].
  static Future<TempWorkspace> create(String baseTempDir) async {
    final id = _uuid.v4().replaceAll('-', '');
    final dir = Directory(p.join(baseTempDir, 'bc_$id'));
    await dir.create(recursive: true);
    return TempWorkspace._(dir);
  }

  /// Resolves an ASCII safe filename inside this workspace.
  String file(String asciiFileName) => p.join(directory.path, asciiFileName);

  /// Runs [action] inside a scoped temp workspace, always cleaning up afterwards.
  static Future<T> withWorkspace<T>(
    String baseTempDir,
    Future<T> Function(TempWorkspace ws) action,
  ) async {
    final ws = await create(baseTempDir);
    try {
      return await action(ws);
    } finally {
      await ws.dispose();
    }
  }

  Future<void> dispose() async {
    try {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    } catch (_) {
      // Best-effort cleanup; stale dirs are purged on startup.
    }
  }
}
