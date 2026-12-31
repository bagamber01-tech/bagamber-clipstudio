/// Structured in-memory log buffer scrubbing API keys, cookies, auth headers, and user paths.
class RedactedLogger {
  RedactedLogger({this._maxEntries = 200});

  final int _maxEntries;
  final List<String> _entries = <String>[];

  static final List<RegExp> _secretPatterns = <RegExp>[
    RegExp(r'\bAIza[0-9A-Za-z\-_]{20,}\b'),
    RegExp(r'\bsk-[0-9A-Za-z\-_]{16,}\b'),
    RegExp(r'\bgsk_[0-9A-Za-z\-_]{16,}\b'),
    RegExp(r'(Authorization:\s*(?:Bearer|Basic)\s+)[^\s,;"]+', caseSensitive: false),
    RegExp(r'(Cookie:\s*)[^\r\n]+', caseSensitive: false),
    RegExp(r'([?&](?:key|api_key|token|access_token)=)[^&\s]+', caseSensitive: false),
  ];

  static final RegExp _winUserPath = RegExp(r'[A-Za-z]:\\Users\\[^\\/\s]+', caseSensitive: false);
  static final RegExp _unixHomePath = RegExp(r'/(?:home|Users)/[^/\s]+');

  List<String> get entries => List<String>.unmodifiable(_entries);

  void info(String scope, String message) => _record('INFO', scope, message);
  void warn(String scope, String message) => _record('WARN', scope, message);
  void error(String scope, String message) => _record('ERROR', scope, message);

  String exportRedacted() => _entries.join('\n');

  void clear() => _entries.clear();

  /// Masks known secret tokens, headers, and local user directory prefixes.
  String redact(String raw) {
    var out = raw;
    for (final rx in _secretPatterns) {
      out = out.replaceAllMapped(rx, (m) {
        if (m.groupCount >= 1 && m.group(1) != null) {
          return '${m.group(1)}[REDACTED]';
        }
        return '[REDACTED]';
      });
    }
    out = out.replaceAll(_winUserPath, r'C:\Users\[USER]');
    out = out.replaceAll(_unixHomePath, '/home/[USER]');
    return out;
  }

  void _record(String level, String scope, String message) {
    final ts = DateTime.now().toUtc().toIso8601String();
    final safe = redact(message);
    _entries.add('[$ts] [$level] [$scope] $safe');
    if (_entries.length > _maxEntries) {
      _entries.removeAt(0);
    }
  }
}
