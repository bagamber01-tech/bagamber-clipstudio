import 'dart:convert';

import 'package:http/http.dart' as http;

import '../security/url_validator.dart';
import 'update_models.dart';

/// Configurable HTTPS-only update checker supporting JSON manifests and GitHub Releases API.
class UpdateChecker {
  UpdateChecker({
    http.Client? client,
    UrlValidator? validator,
  })  : _client = client ?? http.Client(),
        _validator = validator ?? const UrlValidator();

  final http.Client _client;
  final UrlValidator _validator;

  Future<UpdateCheckResult> check({
    required String currentVersion,
    required String configuredManifestUrl,
    String? preferredAssetHint,
  }) async {
    final trimmed = configuredManifestUrl.trim();
    if (trimmed.isEmpty) {
      return const UpdateCheckResult(
        status: UpdateStatus.disabled,
        message: 'Auto-update endpoint not configured.',
      );
    }
    final check = _validator.validateHttpsEndpoint(trimmed);
    if (!check.isValid) {
      return UpdateCheckResult(
        status: UpdateStatus.invalidEndpoint,
        message: check.error ?? 'Invalid HTTPS manifest URL.',
      );
    }
    try {
      final resp = await _client
          .get(
            check.uri!,
            headers: const <String, String>{
              'Accept': 'application/vnd.github+json, application/json',
              'User-Agent': 'BagamberClipStudio',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) {
        return UpdateCheckResult(
          status: UpdateStatus.error,
          message: 'Update server returned HTTP ${resp.statusCode}.',
        );
      }
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, Object?>) {
        return const UpdateCheckResult(
          status: UpdateStatus.error,
          message: 'Invalid update manifest format (expected JSON).',
        );
      }
      final manifest = ReleaseManifest.tryParse(
        decoded,
        preferredAssetHint: preferredAssetHint,
      );
      if (manifest == null) {
        return const UpdateCheckResult(
          status: UpdateStatus.error,
          message: 'Update response missing version or download URL.',
        );
      }
      final dlCheck = _validator.validateHttpsEndpoint(manifest.downloadUrl);
      if (!dlCheck.isValid) {
        return const UpdateCheckResult(
          status: UpdateStatus.error,
          message: 'Release download URL must use https://.',
        );
      }
      if (compareSemver(manifest.version, currentVersion) > 0) {
        return UpdateCheckResult(
          status: UpdateStatus.updateAvailable,
          message: 'Update v${manifest.version} is available.',
          manifest: manifest,
        );
      }
      return UpdateCheckResult(
        status: UpdateStatus.upToDate,
        message: 'You are on the latest version (v$currentVersion).',
      );
    } catch (_) {
      return const UpdateCheckResult(
        status: UpdateStatus.error,
        message: 'Unable to reach update endpoint.',
      );
    }
  }
}
