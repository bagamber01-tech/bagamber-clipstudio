import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/ai_studio/ai_models.dart';
import '../core/ai_studio/provider_llm.dart';
import '../core/ai_studio/stt_provider.dart';
import '../core/ai_studio/stt_providers_impl.dart';
import '../core/downloader/download_models.dart';
import '../core/security/engine_runtime.dart';
import '../core/security/secret_store.dart';
import '../core/updater/update_models.dart';
import '../ui/theme/app_themes.dart';
import 'app_providers.dart';

class SettingsState {
  const SettingsState({
    this.themeId = AppThemeId.midnight,
    this.maxConcurrency = 4,
    this.defaultFormat = DownloadFormatPreset.mp41080,
    this.aiProvider = AiProviderId.offlineHeuristic,
    this.customAiBaseUrl = '',
    this.allowLocalAiHttp = false,
    this.hasApiKey = false,
    this.hasCookies = false,
    this.cookiesFilePath,
    this.updateManifestUrl = '',
    this.updateStatusMessage,
    this.engineStatus,
    this.statusMessage,
    this.isBusy = false,
  });

  final AppThemeId themeId;
  final int maxConcurrency;
  final DownloadFormatPreset defaultFormat;
  final AiProviderId aiProvider;
  final String customAiBaseUrl;
  final bool allowLocalAiHttp;
  final bool hasApiKey;
  final bool hasCookies;
  final String? cookiesFilePath;
  final String updateManifestUrl;
  final String? updateStatusMessage;
  final EngineStatus? engineStatus;
  final String? statusMessage;
  final bool isBusy;

  SettingsState copyWith({
    AppThemeId? themeId,
    int? maxConcurrency,
    DownloadFormatPreset? defaultFormat,
    AiProviderId? aiProvider,
    String? customAiBaseUrl,
    bool? allowLocalAiHttp,
    bool? hasApiKey,
    bool? hasCookies,
    String? cookiesFilePath,
    bool clearCookies = false,
    String? updateManifestUrl,
    String? updateStatusMessage,
    EngineStatus? engineStatus,
    String? statusMessage,
    bool? isBusy,
  }) =>
      SettingsState(
        themeId: themeId ?? this.themeId,
        maxConcurrency: maxConcurrency ?? this.maxConcurrency,
        defaultFormat: defaultFormat ?? this.defaultFormat,
        aiProvider: aiProvider ?? this.aiProvider,
        customAiBaseUrl: customAiBaseUrl ?? this.customAiBaseUrl,
        allowLocalAiHttp: allowLocalAiHttp ?? this.allowLocalAiHttp,
        hasApiKey: hasApiKey ?? this.hasApiKey,
        hasCookies: hasCookies ?? this.hasCookies,
        cookiesFilePath: clearCookies ? null : (cookiesFilePath ?? this.cookiesFilePath),
        updateManifestUrl: updateManifestUrl ?? this.updateManifestUrl,
        updateStatusMessage: updateStatusMessage ?? this.updateStatusMessage,
        engineStatus: engineStatus ?? this.engineStatus,
        statusMessage: statusMessage ?? this.statusMessage,
        isBusy: isBusy ?? this.isBusy,
      );
}

class SettingsController extends Notifier<SettingsState> {
  static const String appVersion = '1.0.0';

  @override
  SettingsState build() => const SettingsState();

  void setTheme(AppThemeId next) => state = state.copyWith(themeId: next);
  void setMaxConcurrency(int n) => state = state.copyWith(maxConcurrency: n.clamp(1, 4));
  void setDefaultFormat(DownloadFormatPreset fmt) => state = state.copyWith(defaultFormat: fmt);
  void setAllowLocalAiHttp(bool val) => state = state.copyWith(allowLocalAiHttp: val);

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
    final file = File(path);
    final content = await file.readAsString();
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

  Future<void> checkForUpdates() async {
    state = state.copyWith(isBusy: true);
    final res = await ref.read(updateCheckerProvider).check(
          currentVersion: appVersion,
          configuredManifestUrl: state.updateManifestUrl,
        );
    final label = res.status == UpdateStatus.updateAvailable && res.manifest != null
        ? '${res.message} (${res.manifest!.version})'
        : res.message;
    state = state.copyWith(isBusy: false, updateStatusMessage: label);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
