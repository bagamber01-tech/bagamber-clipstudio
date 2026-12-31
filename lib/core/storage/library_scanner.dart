import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'storage_paths.dart';

enum LibraryCategory { all, downloads, clips, audio }

enum LibrarySortMode { newest, oldest, largest, name }

/// Indexed media entry inside Bagamber ClipStudio authorized folders.
class LibraryMediaItem {
  const LibraryMediaItem({
    required this.id,
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isClip,
    required this.isAudio,
    this.srtPath,
    this.socialCaption,
    this.socialHashtags = const <String>[],
  });

  final String id;
  final String name;
  final String path;
  final int sizeBytes;
  final DateTime modifiedAt;
  final bool isClip;
  final bool isAudio;
  final String? srtPath;
  final String? socialCaption;
  final List<String> socialHashtags;

  String get sizeLabel {
    if (sizeBytes >= 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(sizeBytes / 1024).round()} KB';
  }
}

/// Scans Downloads/BagamberClipStudio and Clips subfolder + optional sidecars.
class LibraryScanner {
  LibraryScanner({StoragePaths? storagePaths})
      : _paths = storagePaths ?? const StoragePaths();

  final StoragePaths _paths;

  static const Set<String> _videoExts = <String>{'.mp4', '.mov', '.mkv', '.webm', '.m4v'};
  static const Set<String> _audioExts = <String>{'.mp3', '.m4a', '.opus', '.wav'};

  Future<List<LibraryMediaItem>> scanAll() async {
    final dlDir = await _paths.downloadsDir();
    final clipsDir = await _paths.clipsDir();
    final items = <LibraryMediaItem>[];
    items.addAll(await _scanDir(dlDir, isClip: false));
    items.addAll(await _scanDir(clipsDir, isClip: true));
    items.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return items;
  }

  Future<void> deleteWithSidecars(LibraryMediaItem item) async {
    for (final target in <String>[
      item.path,
      if (item.srtPath != null) item.srtPath!,
      p.setExtension(item.path, '.meta.json'),
    ]) {
      try {
        final f = File(target);
        if (await f.exists()) await f.delete();
      } catch (_) {
        // Ignore already removed files cleanly.
      }
    }
  }

  Future<List<LibraryMediaItem>> _scanDir(Directory dir, {required bool isClip}) async {
    final out = <LibraryMediaItem>[];
    if (!await dir.exists()) return out;
    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (entity is! File) continue;
      final ext = p.extension(entity.path).toLowerCase();
      final isVideo = _videoExts.contains(ext);
      final isAudio = _audioExts.contains(ext);
      if (!isVideo && !isAudio) continue;
      try {
        final stat = await entity.stat();
        final srtCandidate = p.setExtension(entity.path, '.srt');
        final srtExists = await File(srtCandidate).exists();
        String? caption;
        var tags = const <String>[];
        final metaFile = File(p.setExtension(entity.path, '.meta.json'));
        if (await metaFile.exists()) {
          final parsed = jsonDecode(await metaFile.readAsString());
          if (parsed is Map<String, Object?>) {
            caption = parsed['caption'] as String?;
            final rawTags = parsed['hashtags'];
            if (rawTags is List) {
              tags = rawTags.whereType<String>().toList();
            }
          }
        }
        out.add(
          LibraryMediaItem(
            id: entity.path,
            name: p.basename(entity.path),
            path: entity.path,
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
            isClip: isClip,
            isAudio: isAudio,
            srtPath: srtExists ? srtCandidate : null,
            socialCaption: caption,
            socialHashtags: tags,
          ),
        );
      } catch (_) {
        // Skip unreadable entries gracefully.
      }
    }
    return out;
  }
}
