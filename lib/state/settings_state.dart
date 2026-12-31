import '../core/ai_studio/ai_models.dart';
import '../core/downloader/download_models.dart';
import '../core/security/engine_runtime.dart';
import '../core/updater/update_models.dart';
import '../ui/theme/app_themes.dart';

/// Immutable settings state with configurable GitHub Releases update endpoint.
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
    this.updateManifestUrl = defaultReleaseApiUrl,
    this.updateStatusMessage,
    this.availableUpdate,
    this.updateBannerDismissed = false,
    this.engineStatus,
    this.statusMessage,
    this.isBusy = false,
  });

  static const String defaultReleaseApiUrl =
      'https://api.github.com/repos/bagamber01-tech/bagamber-clipstudio/releases/latest';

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
  final ReleaseManifest? availableUpdate;
  final bool updateBannerDismissed;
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
    ReleaseManifest? availableUpdate,
    bool clearAvailableUpdate = false,
    bool? updateBannerDismissed,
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
        availableUpdate: clearAvailableUpdate ? null : (availableUpdate ?? this.availableUpdate),
        updateBannerDismissed: updateBannerDismissed ?? this.updateBannerDismissed,
        engineStatus: engineStatus ?? this.engineStatus,
        statusMessage: statusMessage ?? this.statusMessage,
        isBusy: isBusy ?? this.isBusy,
      );
}
