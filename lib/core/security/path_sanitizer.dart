import 'package:path/path.dart' as p;

/// Sanitizes filenames and enforces authorized output directory boundaries.
class PathSanitizer {
  const PathSanitizer();

  static const Set<String> _windowsReserved = <String>{
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };

  static final RegExp _bidiAndControl = RegExp(
    r'[\u0000-\u001F\u007F\u200E\u200F\u202A-\u202E\u2066-\u2069]',
  );
  static final RegExp _illegalChars = RegExp(r'[<>:"/\\|?*]');
  static final RegExp _nonAsciiOrEmoji = RegExp(r'[^\x20-\x7E]');
  static final RegExp _multiSpaces = RegExp(r'\s+');

  /// Produces a cross-platform safe basename (without extension).
  String sanitizeBaseName(
    String raw, {
    String fallback = 'clip',
    int maxLength = 80,
    bool asciiOnly = true,
  }) {
    var clean = raw.replaceAll(_bidiAndControl, '');
    clean = clean.replaceAll('..', '');
    clean = clean.replaceAll(_illegalChars, '_');
    if (asciiOnly) {
      clean = clean.replaceAll(_nonAsciiOrEmoji, '_');
    }
    clean = clean.replaceAll(_multiSpaces, '_');
    clean = clean.replaceAll(RegExp(r'_+'), '_');
    clean = clean.replaceAll(RegExp(r'^[.\s_]+|[.\s_]+$'), '');
    if (clean.isEmpty) {
      clean = fallback;
    }
    final upper = clean.toUpperCase();
    final stem = upper.split('.').first;
    if (_windowsReserved.contains(stem)) {
      clean = '${clean}_file';
    }
    if (clean.length > maxLength) {
      clean = clean.substring(0, maxLength).replaceAll(RegExp(r'[.\s_]+$'), '');
    }
    return clean.isEmpty ? fallback : clean;
  }

  /// Resolves a filename strictly inside [authorizedRoot] or throws [FormatException].
  String resolveWithin(String authorizedRoot, String candidateFileName) {
    if (candidateFileName.contains('\u0000') ||
        candidateFileName.contains('/') ||
        candidateFileName.contains(r'\') ||
        candidateFileName.contains('..')) {
      throw const FormatException('Path traversal attempt blocked.');
    }
    final rootCanon = p.normalize(p.absolute(authorizedRoot));
    final joined = p.normalize(p.join(rootCanon, candidateFileName));
    if (!p.isWithin(rootCanon, joined)) {
      throw const FormatException('Resolved path escapes authorized directory.');
    }
    return joined;
  }
}
