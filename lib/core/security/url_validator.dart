/// Supported source platforms detected from validated URLs.
enum MediaPlatform {
  youtube,
  tiktok,
  instagram,
  facebook,
  x,
  pinterest,
  threads,
  generic,
}

/// Validation result for user-provided video links and API/update endpoints.
class UrlValidationResult {
  const UrlValidationResult.valid(this.uri, this.platform) : error = null;
  const UrlValidationResult.invalid(this.error)
      : uri = null,
        platform = null;

  final Uri? uri;
  final MediaPlatform? platform;
  final String? error;

  bool get isValid => uri != null && error == null;
}

/// Strict URL validator blocking non-HTTP schemes and embedded credentials.
class UrlValidator {
  const UrlValidator();

  UrlValidationResult validateMediaUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const UrlValidationResult.invalid('Please enter a video URL.');
    }
    if (trimmed.contains(RegExp(r'[\u0000-\u001F\u007F]'))) {
      return const UrlValidationResult.invalid('URL contains invalid characters.');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return const UrlValidationResult.invalid('Invalid URL format.');
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return const UrlValidationResult.invalid(
        'Only http:// and https:// video links are supported.',
      );
    }
    if (uri.userInfo.isNotEmpty) {
      return const UrlValidationResult.invalid(
        'URLs with embedded credentials are not allowed.',
      );
    }
    return UrlValidationResult.valid(uri, detectPlatform(uri.host));
  }

  /// Validates external AI or update manifest endpoints (HTTPS required).
  UrlValidationResult validateHttpsEndpoint(
    String raw, {
    bool allowLocalHttp = false,
  }) {
    final base = validateMediaUrl(raw);
    if (!base.isValid) return base;
    final uri = base.uri!;
    final host = uri.host.toLowerCase();
    final isLocal =
        host == 'localhost' || host == '127.0.0.1' || host == '[::1]';
    if (uri.scheme.toLowerCase() != 'https' && !(allowLocalHttp && isLocal)) {
      return const UrlValidationResult.invalid(
        'Endpoint must use https:// for security.',
      );
    }
    return base;
  }

  MediaPlatform detectPlatform(String host) {
    final h = host.toLowerCase();
    if (_matches(h, 'youtube.com') || _matches(h, 'youtu.be')) {
      return MediaPlatform.youtube;
    }
    if (_matches(h, 'tiktok.com')) return MediaPlatform.tiktok;
    if (_matches(h, 'instagram.com')) return MediaPlatform.instagram;
    if (_matches(h, 'facebook.com') || _matches(h, 'fb.watch')) {
      return MediaPlatform.facebook;
    }
    if (_matches(h, 'x.com') || _matches(h, 'twitter.com')) {
      return MediaPlatform.x;
    }
    if (_matches(h, 'pinterest.com') || _matches(h, 'pin.it')) {
      return MediaPlatform.pinterest;
    }
    if (_matches(h, 'threads.net')) return MediaPlatform.threads;
    return MediaPlatform.generic;
  }

  bool _matches(String host, String domain) =>
      host == domain || host.endsWith('.$domain');
}
