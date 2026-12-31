import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resolves authorized Downloads, Clips, Temp, and Font directories per OS.
class StoragePaths {
  const StoragePaths();

  static const String appFolderName = 'BagamberClipStudio';

  Future<Directory> downloadsDir() async {
    Directory? base;
    if (Platform.isWindows) {
      base = await getDownloadsDirectory();
    } else if (Platform.isAndroid) {
      base = await getExternalStorageDirectory();
    }
    base ??= await getApplicationDocumentsDirectory();
    final target = Directory(p.join(base.path, appFolderName));
    if (!await target.exists()) {
      await target.create(recursive: true);
    }
    return target;
  }

  Future<Directory> clipsDir() async {
    final base = await downloadsDir();
    final target = Directory(p.join(base.path, 'Clips'));
    if (!await target.exists()) {
      await target.create(recursive: true);
    }
    return target;
  }

  Future<Directory> tempRoot() async {
    final cache = await getTemporaryDirectory();
    final target = Directory(p.join(cache.path, 'bc_work'));
    if (!await target.exists()) {
      await target.create(recursive: true);
    }
    return target;
  }

  Future<int> purgeTempRoot() async {
    final root = await tempRoot();
    var reclaimed = 0;
    if (!await root.exists()) return 0;
    await for (final entity in root.list(recursive: false, followLinks: false)) {
      try {
        if (entity is File) {
          reclaimed += await entity.length();
          await entity.delete();
        } else if (entity is Directory) {
          await for (final f in entity.list(recursive: true, followLinks: false)) {
            if (f is File) reclaimed += await f.length();
          }
          await entity.delete(recursive: true);
        }
      } catch (_) {
        // Ignore locked entries cleanly.
      }
    }
    return reclaimed;
  }
}
