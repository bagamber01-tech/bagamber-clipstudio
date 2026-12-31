/// Parsed release manifest served from a user-configured HTTPS endpoint.
class ReleaseManifest {
  const ReleaseManifest({
    required this.version,
    required this.downloadUrl,
    this.notes = '',
    this.sha256,
  });

  final String version;
  final String downloadUrl;
  final String notes;
  final String? sha256;

  static ReleaseManifest? tryParse(Map<String, Object?> json) {
    final version = json['version'];
    final url = json['downloadUrl'];
    if (version is! String || url is! String) return null;
    if (version.trim().isEmpty || url.trim().isEmpty) return null;
    return ReleaseManifest(
      version: version.trim(),
      downloadUrl: url.trim(),
      notes: (json['notes'] as String?)?.trim() ?? '',
      sha256: (json['sha256'] as String?)?.trim(),
    );
  }
}

/// Strictly compares semantic versions (returns >0 if [a] is newer than [b]).
int compareSemver(String a, String b) {
  List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('-').first;
    final parts = cleaned.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }

  final pa = parse(a);
  final pb = parse(b);
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
  }
  return 0;
}

/// Status returned by UpdateChecker.
enum UpdateStatus { disabled, upToDate, updateAvailable, invalidEndpoint, error }

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.message,
    this.manifest,
  });

  final UpdateStatus status;
  final String message;
  final ReleaseManifest? manifest;
}
