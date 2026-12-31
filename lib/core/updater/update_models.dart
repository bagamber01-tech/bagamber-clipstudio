/// Parsed release manifest served from a custom JSON manifest or GitHub Releases API.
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

  /// Parses either `{version, downloadUrl, ...}` OR GitHub Releases `/releases/latest` JSON.
  static ReleaseManifest? tryParse(
    Map<String, Object?> json, {
    String? preferredAssetHint,
  }) {
    final version = json['version'];
    final url = json['downloadUrl'];
    if (version is String && url is String && version.trim().isNotEmpty && url.trim().isNotEmpty) {
      return ReleaseManifest(
        version: version.trim(),
        downloadUrl: url.trim(),
        notes: (json['notes'] as String?)?.trim() ?? '',
        sha256: (json['sha256'] as String?)?.trim(),
      );
    }

    final tagName = json['tag_name'];
    final htmlUrl = json['html_url'];
    if (tagName is String && tagName.trim().isNotEmpty && htmlUrl is String && htmlUrl.trim().isNotEmpty) {
      final assetUrl = _pickGithubAssetUrl(json['assets'], preferredAssetHint);
      return ReleaseManifest(
        version: tagName.trim().replaceFirst(RegExp(r'^[vV]'), ''),
        downloadUrl: assetUrl ?? htmlUrl.trim(),
        notes: (json['body'] as String?)?.trim() ?? '',
      );
    }
    return null;
  }

  static String? _pickGithubAssetUrl(Object? rawAssets, String? hint) {
    if (rawAssets is! List || hint == null || hint.trim().isEmpty) return null;
    final lowerHint = hint.toLowerCase();
    for (final item in rawAssets) {
      if (item is! Map<String, Object?>) continue;
      final name = (item['name'] as String?)?.toLowerCase() ?? '';
      final url = item['browser_download_url'] as String?;
      if (name.contains(lowerHint) && url != null && url.startsWith('https://')) {
        return url;
      }
    }
    return null;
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
