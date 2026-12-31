import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Copies bundled SIL-OFL static TTF fonts from Flutter assets into a real filesystem
/// directory so FFmpeg libass/fontconfig can shape Urdu, Arabic, Hindi, and Latin offline.
class AssetFontExtractor {
  const AssetFontExtractor();

  static const List<String> bundledFonts = <String>[
    'NotoSans-Regular.ttf',
    'NotoSans-Bold.ttf',
    'NotoSansArabic-Regular.ttf',
    'NotoSansArabic-Bold.ttf',
    'NotoNastaliqUrdu-Regular.ttf',
    'NotoSansDevanagari-Regular.ttf',
    'NotoSansDevanagari-Bold.ttf',
  ];

  Future<String> extractTo(String targetDirPath) async {
    final dir = Directory(targetDirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    for (final fileName in bundledFonts) {
      final outFile = File(p.join(dir.path, fileName));
      if (await outFile.exists() && await outFile.length() > 1000) {
        continue;
      }
      final data = await rootBundle.load('assets/fonts/$fileName');
      await outFile.writeAsBytes(data.buffer.asUint8List(), flush: true);
    }
    return dir.path;
  }
}
