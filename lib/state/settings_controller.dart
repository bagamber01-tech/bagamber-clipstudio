import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../core/ai_studio/ai_models.dart';
import '../core/ai_studio/provider_llm.dart';
import '../core/ai_studio/stt_provider.dart';
import '../core/ai_studio/stt_providers_impl.dart';
import '../core/downloader/download_models.dart';
import '../core/security/secret_store.dart';
import '../core/updater/update_models.dart';
import '../ui/theme/app_themes.dart';
import 'app_providers.dart';
import 'settings_state.dart';

export 'settings_state.dart';

class SettingsController extends Notifier<SettingsState> {
  static const String appVersion = '1.0.3';

  @override
  SettingsState build() => const SettingsState();

  void setTheme(AppThemeId next) => state = state.copyWith(themeId: next);
  void setMaxConcurrency(int n) => state = state.copyWith(maxConcurrency: n.clamp(1, 4));
  void setDefaultFormat(DownloadFormatPreset fmt) => state = state.copyWith(defaultFormat: fmt);
  void setAllowLocalAiHttp(bool val) => state = state.copyWith(allowLocalAiHttp: val);
  void dismissUpdateBanner() => state = state.copyWith(updateBannerDismissed: true);

  Future<void> setAiProvider(AiProviderId id) async {
    final key = await ref.read(secretStoreProvider).read('${SecretKeys.aiApiKeyPrefix}${id.id}');
    state = state.copyWith(aiProvider: id, hasApiKey: key != null && key.trim().isNotEmpty);
  }

  Future<void> saveApiKey(String rawKey) async {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(statusMessage: 'Please enter a valid API key.');
      return;
    }
    await ref
        .read(secretStoreProvider)
        .write('${SecretKeys.aiApiKeyPrefix}${state.aiProvider.id}', trimmed);
    ref.read(loggerProvider).info('settings', 'Saved key for ${state.aiProvider.id}');
    state = state.copyWith(hasApiKey: true, statusMessage: 'API key stored securely on device.');
  }

  Future<void> clearApiKey() async {
    await ref.read(secretStoreProvider).delete('${SecretKeys.aiApiKeyPrefix}${state.aiProvider.id}');
    state = state.copyWith(hasApiKey: false, statusMessage: 'API key removed.');
  }

  void setCustomAiBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(customAiBaseUrl: '');
      return;
    }
    final check = ref
        .read(urlValidatorProvider)
        .validateHttpsEndpoint(trimmed, allowLocalHttp: state.allowLocalAiHttp);
    if (!check.isValid) {
      state = state.copyWith(statusMessage: check.error);
      return;
    }
    state = state.copyWith(customAiBaseUrl: trimmed, statusMessage: 'Custom endpoint saved.');
  }

  Future<LlmClient> buildLlmClient() async {
    final key = await ref
            .read(secretStoreProvider)
            .read('${SecretKeys.aiApiKeyPrefix}${state.aiProvider.id}') ??
        '';
    return LlmClient(
      providerId: state.aiProvider,
      apiKey: key,
      customBaseUrl: state.customAiBaseUrl,
      allowLocalHttp: state.allowLocalAiHttp,
    );
  }

  Future<SttProvider> buildSttProvider() async {
    final key = await ref
            .read(secretStoreProvider)
            .read('${SecretKeys.aiApiKeyPrefix}${state.aiProvider.id}') ??
        '';
    if (key.trim().isEmpty) return const UnconfiguredSttProvider();
    return switch (state.aiProvider) {
      AiProviderId.groq => WhisperSttProvider(
          providerId: AiProviderId.groq,
          apiKey: key,
          endpointUrl: 'https://api.groq.com/openai/v1/audio/transcriptions',
          model: 'whisper-large-v3-turbo',
        ),
      AiProviderId.openai => WhisperSttProvider(
          providerId: AiProviderId.openai,
          apiKey: key,
          endpointUrl: 'https://api.openai.com/v1/audio/transcriptions',
          model: 'whisper-1',
        ),
      AiProviderId.gemini => GeminiAudioSttProvider(apiKey: key),
      AiProviderId.customHttps => WhisperSttProvider(
          providerId: AiProviderId.customHttps,
          apiKey: key,
          endpointUrl: state.customAiBaseUrl,
          model: 'whisper-1',
          allowLocalHttp: state.allowLocalAiHttp,
        ),
      AiProviderId.offlineHeuristic => const UnconfiguredSttProvider(),
    };
  }

  Future<void> importCookiesFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['txt'],
    );
    final path = picked.isNotEmpty ? picked.first.path : null;
    if (path == null) return;
    final content = await File(path).readAsString();
    if (content.length > 512 * 1024 || !content.contains('# Netscape HTTP Cookie File')) {
      state = state.copyWith(statusMessage: 'Invalid Netscape cookies.txt file.');
      return;
    }
    await ref.read(secretStoreProvider).write(SecretKeys.youtubeCookies, content);
    final tempDir = await ref.read(storagePathsProvider).tempRoot();
    final safeCookiePath = p.join(tempDir.path, 'cookies_session.txt');
    await File(safeCookiePath).writeAsString(content);
    state = state.copyWith(
      hasCookies: true,
      cookiesFilePath: safeCookiePath,
      statusMessage: 'Cookies imported securely.',
    );
  }

  Future<void> clearCookies() async {
    await ref.read(secretStoreProvider).delete(SecretKeys.youtubeCookies);
    if (state.cookiesFilePath != null) {
      final f = File(state.cookiesFilePath!);
      if (await f.exists()) await f.delete();
    }
    state = state.copyWith(hasCookies: false, clearCookies: true, statusMessage: 'Cookies cleared.');
  }

  Future<void> checkEngineHealth() async {
    state = state.copyWith(isBusy: true, statusMessage: 'Checking native engines...');
    final status = await ref.read(engineRuntimeProvider).initialize();
    state = state.copyWith(
      isBusy: false,
      engineStatus: status,
      statusMessage: status.ready ? 'Engines ready.' : (status.error ?? 'Engine init failed.'),
    );
  }

  Future<void> updateYtDlp() async {
    state = state.copyWith(isBusy: true, statusMessage: 'Updating yt-dlp...');
    final res = await ref.read(engineRuntimeProvider).updateYtDlp();
    final ok = res['ok'] == true;
    state = state.copyWith(
      isBusy: false,
      statusMessage: ok ? 'yt-dlp update: ${res['status']}' : 'Update failed: ${res['error']}',
    );
  }

  Future<void> purgeTempCache() async {
    final bytes = await ref.read(storagePathsProvider).purgeTempRoot();
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    state = state.copyWith(statusMessage: 'Cleared $mb MB of temporary workspace files.');
  }

  String exportRedactedLog() => ref.read(loggerProvider).exportRedacted();

  void saveUpdateManifestUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        updateManifestUrl: '',
        clearAvailableUpdate: true,
        updateStatusMessage: 'Auto-update disabled.',
      );
      return;
    }
    final check = ref.read(urlValidatorProvider).validateHttpsEndpoint(trimmed);
    if (!check.isValid) {
      state = state.copyWith(updateStatusMessage: check.error);
      return;
    }
    state = state.copyWith(
      updateManifestUrl: trimmed,
      updateStatusMessage: 'Update endpoint saved.',
    );
  }

  Future<void> checkForUpdates({bool silent = false}) async {
    if (!silent) state = state.copyWith(isBusy: true);
    final hint = Platform.isWindows ? 'Windows-x64-Portable.zip' : 'arm64-v8a.apk';
    final res = await ref.read(updateCheckerProvider).check(
          currentVersion: appVersion,
          configuredManifestUrl: state.updateManifestUrl,
          preferredAssetHint: hint,
        );
    final hasUpdate = res.status == UpdateStatus.updateAvailable && res.manifest != null;
    if (silent && !hasUpdate) return;
    state = state.copyWith(
      isBusy: false,
      updateStatusMessage: res.message,
      availableUpdate: hasUpdate ? res.manifest : null,
      clearAvailableUpdate: !hasUpdate,
      updateBannerDismissed: hasUpdate ? false : state.updateBannerDismissed,
    );
  }

  Future<void> openAvailableUpdate() async {
    final manifest = state.availableUpdate;
    if (manifest == null) return;
    final check = ref.read(urlValidatorProvider).validateHttpsEndpoint(manifest.downloadUrl);
    if (!check.isValid) return;
    await launchUrl(check.uri!, mode: LaunchMode.externalApplication);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
