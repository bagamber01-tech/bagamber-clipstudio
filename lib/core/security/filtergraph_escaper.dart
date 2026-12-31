/// Escapes filtergraph option paths and ASS subtitle payloads cleanly.
/// Hook banners and text watermarks use ASS or pre-rendered PNGs, never drawtext.
class FiltergraphEscaper {
  const FiltergraphEscaper();

  /// Escapes a filesystem path used inside FFmpeg filter options (e.g. subtitles=...).
  String escapeFilterPath(String rawPath) {
    var out = rawPath.replaceAll(r'\', '/');
    out = out.replaceAll(':', r'\:');
    out = out.replaceAll("'", r"\'");
    out = out.replaceAll('[', r'\[');
    out = out.replaceAll(']', r'\]');
    out = out.replaceAll(',', r'\,');
    out = out.replaceAll(';', r'\;');
    out = out.replaceAll('%', r'\%');
    return out;
  }

  /// Escapes text inserted into an ASS v4+ Dialogue event so override tags cannot inject.
  String escapeAssText(String rawText) {
    var out = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    out = out.replaceAll(r'\', r'\\');
    out = out.replaceAll('{', r'\{');
    out = out.replaceAll('}', r'\}');
    out = out.replaceAll('\n', r'\N');
    return out;
  }

  /// Wraps mixed RTL/LTR strings with Unicode isolate marks for proper bidi display.
  String wrapRtlIfNeeded(String text, {required bool isRtl}) {
    if (!isRtl || text.trim().isEmpty) return text;
    const rli = '\u2067';
    const pdi = '\u2069';
    return '$rli$text$pdi';
  }
}
