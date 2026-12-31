import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai_studio/ai_models.dart';
import '../../state/settings_controller.dart';
import '../theme/app_themes.dart';
import '../widgets/status_banner.dart';

/// Settings screen: themes, BYOK AI/STT keys, cookies, engine probe, diagnostics, configurable updater.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _apiKeyCtrl = TextEditingController();
  final TextEditingController _customUrlCtrl = TextEditingController();
  final TextEditingController _updateUrlCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _updateUrlCtrl.text = ref.read(settingsControllerProvider).updateManifestUrl;
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _customUrlCtrl.dispose();
    _updateUrlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsControllerProvider);
    final ctrl = ref.read(settingsControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (s.statusMessage != null) ...<Widget>[
          StatusBanner(message: s.statusMessage!),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: AppThemeId.values
                      .map(
                        (t) => ChoiceChip(
                          label: Text(t.label),
                          selected: s.themeId == t,
                          onSelected: (_) => ctrl.setTheme(t),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('AI & Audio-to-Text (STT) Provider', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'API keys are stored only in OS Keystore / Windows Credential Manager.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<AiProviderId>(
                  initialValue: s.aiProvider,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Provider', border: OutlineInputBorder()),
                  items: AiProviderId.values
                      .map(
                        (p) => DropdownMenuItem<AiProviderId>(
                          value: p,
                          child: Text(p.label, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) ctrl.setAiProvider(v);
                  },
                ),
                if (s.aiProvider == AiProviderId.customHttps) ...<Widget>[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Custom HTTPS Endpoint URL',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Allow http://localhost for local self-hosted AI'),
                    value: s.allowLocalAiHttp,
                    onChanged: ctrl.setAllowLocalAiHttp,
                  ),
                  OutlinedButton(
                    onPressed: () => ctrl.setCustomAiBaseUrl(_customUrlCtrl.text),
                    child: const Text('Save Custom Endpoint'),
                  ),
                ],
                if (s.aiProvider != AiProviderId.offlineHeuristic) ...<Widget>[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _apiKeyCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: s.hasApiKey ? 'API Key (saved securely — enter to replace)' : 'API Key',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await ctrl.saveApiKey(_apiKeyCtrl.text);
                          _apiKeyCtrl.clear();
                        },
                        icon: const Icon(Icons.save_outlined, size: 16),
                        label: const Text('Save Key'),
                      ),
                      OutlinedButton.icon(
                        onPressed: ctrl.clearApiKey,
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Clear Key'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Optional Session Cookies (cookies.txt)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(s.hasCookies ? 'Cookies loaded securely.' : 'No cookies imported (public videos only).'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: ctrl.importCookiesFile,
                      icon: const Icon(Icons.upload_file, size: 16),
                      label: const Text('Import cookies.txt'),
                    ),
                    OutlinedButton(onPressed: ctrl.clearCookies, child: const Text('Clear Cookies')),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Engine & Diagnostics', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (s.engineStatus != null) ...<Widget>[
                  Text('Ready: ${s.engineStatus!.ready}  •  yt-dlp: ${s.engineStatus!.ytDlpVersion ?? "bundled/PATH"}'),
                  if (s.engineStatus!.capabilities.isNotEmpty)
                    Text(
                      s.engineStatus!.capabilities.entries.map((e) => '${e.key}:${e.value ? "ok" : "no"}').join('  '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      onPressed: s.isBusy ? null : ctrl.checkEngineHealth,
                      icon: const Icon(Icons.health_and_safety_outlined, size: 16),
                      label: const Text('Check Engines'),
                    ),
                    OutlinedButton.icon(
                      onPressed: s.isBusy ? null : ctrl.updateYtDlp,
                      icon: const Icon(Icons.system_update_alt, size: 16),
                      label: const Text('Update yt-dlp'),
                    ),
                    OutlinedButton.icon(
                      onPressed: ctrl.purgeTempCache,
                      icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                      label: const Text('Clear Temp Cache'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: ctrl.exportRedactedLog()));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied redacted debug log.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.bug_report_outlined, size: 16),
                      label: const Text('Copy Redacted Log'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Auto-Update (Configurable)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  controller: _updateUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Release Manifest HTTPS URL (blank = disabled)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: () => ctrl.saveUpdateManifestUrl(_updateUrlCtrl.text),
                      child: const Text('Save Endpoint'),
                    ),
                    FilledButton.tonal(
                      onPressed: s.isBusy ? null : ctrl.checkForUpdates,
                      child: const Text('Check Updates'),
                    ),
                    if (s.availableUpdate != null)
                      FilledButton.icon(
                        onPressed: ctrl.openAvailableUpdate,
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: Text('Download v${s.availableUpdate!.version}'),
                      ),
                  ],
                ),
                if (s.updateStatusMessage != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(s.updateStatusMessage!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Bagamber ClipStudio v${SettingsController.appVersion}'),
            subtitle: Text('Local-first media suite • Powered by yt-dlp, FFmpeg (libass/HarfBuzz/FriBidi), QuickJS, Noto Fonts & Flutter.'),
          ),
        ),
      ],
    );
  }
}
