import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media_engine/media_models.dart';
import '../../state/clip_controller.dart';
import '../../state/clip_state.dart';
import '../../state/library_controller.dart';
import '../../state/router_controller.dart';
import '../../state/settings_controller.dart';
import '../widgets/clip_source_card.dart';
import '../widgets/clip_trim_social_card.dart';
import '../widgets/hook_card.dart';
import '../widgets/overlay_studio_card.dart';
import '../widgets/safe_zone_preview.dart';
import '../widgets/split_screen_panel.dart';
import '../widgets/status_banner.dart';

/// Direct Link / Local Video -> 9:16 Auto-Reframe, Viral Hook Finder & Overlay Studio.
class AiClipScreen extends ConsumerStatefulWidget {
  const AiClipScreen({super.key});

  @override
  ConsumerState<AiClipScreen> createState() => _AiClipScreenState();
}

class _AiClipScreenState extends ConsumerState<AiClipScreen> {
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController(text: 'Bagamber_Viral_Clip');
  final TextEditingController _hookCtrl = TextEditingController();
  final TextEditingController _wmCtrl = TextEditingController();
  final TextEditingController _startCtrl = TextEditingController(text: '0');
  final TextEditingController _endCtrl = TextEditingController(text: '60');
  final TextEditingController _captionCtrl = TextEditingController();
  final TextEditingController _tagsCtrl = TextEditingController(text: '#shorts #reels #viral');
  int _lastNonce = -1;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _titleCtrl.dispose();
    _hookCtrl.dispose();
    _wmCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _captionCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _syncFieldsFromState(ClipStudioState s) {
    if (_titleCtrl.text != s.clipTitle) _titleCtrl.text = s.clipTitle;
    if (_hookCtrl.text != s.hookBannerText) _hookCtrl.text = s.hookBannerText;
    if (_startCtrl.text != s.startSec.round().toString()) _startCtrl.text = s.startSec.round().toString();
    if (_endCtrl.text != s.endSec.round().toString()) _endCtrl.text = s.endSec.round().toString();
    if (_captionCtrl.text != s.socialCaption) _captionCtrl.text = s.socialCaption;
    if (_tagsCtrl.text != s.socialHashtags) _tagsCtrl.text = s.socialHashtags;
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerControllerProvider);
    final s = ref.watch(clipControllerProvider);
    final ctrl = ref.read(clipControllerProvider.notifier);
    final aiLabel = ref.watch(settingsControllerProvider).aiProvider.label;

    if (router.handoffNonce != _lastNonce) {
      _lastNonce = router.handoffNonce;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (router.pendingClipUrl != null) {
          _urlCtrl.text = router.pendingClipUrl!;
          ctrl.loadHandoffUrl(router.pendingClipUrl!);
          ref.read(routerControllerProvider.notifier).consumeHandoff();
        } else if (router.pendingClipLocalPath != null) {
          ctrl.loadHandoffFile(router.pendingClipLocalPath!);
          ref.read(routerControllerProvider.notifier).consumeHandoff();
        }
      });
    }

    final isWide = MediaQuery.sizeOf(context).width >= 980;
    final controls = _buildControlsColumn(s, ctrl, aiLabel);
    final previewCol = _buildPreviewAndHooksColumn(s, ctrl);

    return DropTarget(
      onDragDone: (details) {
        if (details.files.isNotEmpty) ctrl.loadHandoffFile(details.files.first.path);
      },
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 6, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: controls)),
                const VerticalDivider(width: 1),
                Expanded(flex: 5, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: previewCol)),
              ],
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: <Widget>[controls, const SizedBox(height: 16), previewCol]),
            ),
    );
  }

  Widget _buildControlsColumn(ClipStudioState s, ClipController ctrl, String aiLabel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipSourceCard(state: s, controller: ctrl, aiLabel: aiLabel, urlCtrl: _urlCtrl),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('1-Click Platform Presets & Reframe', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    ChoiceChip(
                      label: const Text('TikTok'),
                      selected: s.platformPreset == PlatformPresetId.tiktok,
                      onSelected: (_) => ctrl.applyPlatformPreset(PlatformPresetId.tiktok),
                    ),
                    ChoiceChip(
                      label: const Text('Instagram Reels'),
                      selected: s.platformPreset == PlatformPresetId.instagramReels,
                      onSelected: (_) => ctrl.applyPlatformPreset(PlatformPresetId.instagramReels),
                    ),
                    ChoiceChip(
                      label: const Text('YouTube Shorts'),
                      selected: s.platformPreset == PlatformPresetId.youtubeShorts,
                      onSelected: (_) => ctrl.applyPlatformPreset(PlatformPresetId.youtubeShorts),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: AspectRatioPreset.values
                      .map((a) => ChoiceChip(label: Text(a.label), selected: s.aspect == a, onSelected: (_) => ctrl.setAspect(a)))
                      .toList(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: CropFocusMode.values
                      .map((m) => ChoiceChip(label: Text(m.name), selected: s.cropFocus == m, onSelected: (_) => ctrl.setCropFocus(m)))
                      .toList(),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Safe-Zone Guide (Preview Only)'),
                  value: s.showSafeZoneGuide,
                  onChanged: ctrl.toggleSafeZoneGuide,
                ),
                if (s.cropFocus == CropFocusMode.splitScreen) SplitScreenPanel(state: s, controller: ctrl),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OverlayStudioCard(state: s, controller: ctrl, hookTextCtrl: _hookCtrl, wmTextCtrl: _wmCtrl),
        const SizedBox(height: 12),
        ClipTrimSocialCard(
          state: s,
          controller: ctrl,
          titleCtrl: _titleCtrl,
          startCtrl: _startCtrl,
          endCtrl: _endCtrl,
          captionCtrl: _captionCtrl,
          tagsCtrl: _tagsCtrl,
        ),
      ],
    );
  }

  Widget _buildPreviewAndHooksColumn(ClipStudioState s, ClipController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SafeZonePreview(clipState: s),
        const SizedBox(height: 12),
        if (s.statusMessage != null) StatusBanner(message: s.statusMessage!),
        if (s.isBusy) ...<Widget>[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: s.progress > 0 ? s.progress.clamp(0.0, 1.0) : null),
          const SizedBox(height: 4),
          Text(s.progressLabel, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: <Widget>[
            FilledButton.icon(
              onPressed: s.isBusy ? null : ctrl.renderCurrentClip,
              icon: const Icon(Icons.movie_creation_outlined),
              label: Text(s.fromLink ? 'Cut from Link' : 'Cut Local Video'),
            ),
            if (s.isBusy)
              OutlinedButton.icon(
                onPressed: ctrl.cancelActiveRender,
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Cancel'),
              ),
            if (s.lastOutputPath != null && !s.isBusy)
              FilledButton.tonalIcon(
                onPressed: () => ref.read(libraryControllerProvider.notifier).openFile(s.lastOutputPath!, isAudio: false),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Open Output'),
              ),
          ],
        ),
        if (s.hooks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text('Suggested Hooks (${s.hooks.length})', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              TextButton(onPressed: () => ctrl.toggleAllHooks(true), child: const Text('All')),
              TextButton(onPressed: () => ctrl.toggleAllHooks(false), child: const Text('None')),
            ],
          ),
          FilledButton.tonalIcon(
            onPressed: s.isBusy ? null : ctrl.renderSelectedBatch,
            icon: const Icon(Icons.layers_outlined, size: 18),
            label: Text('Export Selected (${s.selectedHookIds.length})'),
          ),
          const SizedBox(height: 8),
          ...s.hooks.map(
            (hook) => HookCard(
              hook: hook,
              selected: s.selectedHookIds.contains(hook.id),
              onToggleSelected: (_) => ctrl.toggleHookSelection(hook.id),
              onLoadIntoEditor: () {
                ctrl.applyHookToEditor(hook.id);
                _syncFieldsFromState(ref.read(clipControllerProvider));
              },
              onCopySocial: () => ctrl.copyText(
                '${hook.title}\n\n${hook.captionText}\n\n${hook.hashtags.join(' ')}',
                'Copied caption & hashtags!',
              ),
              onRenderNow: () async {
                ctrl.applyHookToEditor(hook.id);
                _syncFieldsFromState(ref.read(clipControllerProvider));
                await ctrl.renderCurrentClip();
              },
            ),
          ),
        ],
      ],
    );
  }
}
