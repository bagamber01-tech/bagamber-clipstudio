import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../security/path_sanitizer.dart';
import 'storage_paths.dart';

/// Publishes finished downloads/clips + optional .srt & .meta.json sidecars safely.
class MediaPublisher {
  MediaPublisher({
    StoragePaths? storagePaths,
    PathSanitizer? sanitizer,
    MethodChannel? methodChannel,
  })  : _paths = storagePaths ?? const StoragePaths(),
        _sanitizer = sanitizer ?? const PathSanitizer(),
        _method = methodChannel ??
            const MethodChannel('com.bagamber.clipstudio/engine');

  final StoragePaths _paths;
  final PathSanitizer _sanitizer;
  final MethodChannel _method;

  Future<String> publish({
    required String sourcePath,
    required String desiredTitle,
    required String extension,
    required bool isClip,
    String? srtContent,
    Map<String, Object?>? metaJson,
  }) async {
    final safeBase = _sanitizer.sanitizeBaseName(desiredTitle, fallback: isClip ? 'clip' : 'video');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final cleanExt = extension.startsWith('.') ? extension : '.$extension';
    final fileName = '${safeBase}_$stamp$cleanExt';
    final targetDir = isClip ? await _paths.clipsDir() : await _paths.downloadsDir();
    final localDest = _sanitizer.resolveWithin(targetDir.path, fileName);

    final src = File(sourcePath);
    if (!await src.exists()) {
      throw const FileSystemException('Rendered output file missing.');
    }
    try {
      await src.rename(localDest);
    } on FileSystemException {
      await src.copy(localDest);
      await src.delete();
    }

    if (srtContent != null && srtContent.trim().isNotEmpty) {
      await File(p.setExtension(localDest, '.srt')).writeAsString(srtContent);
    }
    if (metaJson != null) {
      await File(p.setExtension(localDest, '.meta.json')).writeAsString(jsonEncode(metaJson));
    }

    if (Platform.isAndroid) {
      final mime = _mimeForExt(cleanExt);
      try {
        await _method.invokeMapMethod<String, Object?>(
          'publishMedia',
          <String, Object?>{
            'sourcePath': localDest,
            'displayName': fileName,
            'mimeType': mime,
            'subfolder': StoragePaths.appFolderName,
          },
        );
      } catch (_) {
        // File remains safely saved in app external folder even if MediaStore fails.
      }
    }
    return localDest;
  }

  String _mimeForExt(String ext) => switch (ext.toLowerCase()) {
        '.mp4' => 'video/mp4',
        '.mov' => 'video/quicktime',
        '.mkv' => 'video/x-matroska',
        '.webm' => 'video/webm',
        '.mp3' => 'audio/mpeg',
        '.m4a' => 'audio/mp4',
        _ => 'application/octet-stream',
      };
}
