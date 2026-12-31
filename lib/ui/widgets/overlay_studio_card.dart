import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../core/media_engine/media_models.dart';
import '../../state/clip_controller.dart';
import '../../state/clip_state.dart';
import 'status_banner.dart';

/// Overlay Studio card for Hook Banner (ASS/PNG), RTL Auto-Captions, and Text/Image Watermarks.
class OverlayStudioCard extends StatelessWidget {
  const OverlayStudioCard({
    required this.state,
    required this.controller,
    required this.hookTextCtrl,
    required this.wmTextCtrl,
    super.key,
  });

  final ClipStudioState state;
  final ClipController controller;
  final TextEditingController hookTextCtrl;
  final TextEditingController wmTextCtrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Overlay Studio (RTL & Emoji Safe)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Top Hook Banner (ASS / PNG Overlay)'),
              value: state.enableHookBanner,
              onChanged: controller.setHookBannerEnabled,
            ),
            if (state.enableHookBanner) ...<Widget>[
              TextField(
                controller: hookTextCtrl,
                decoration: const InputDecoration(
                  labelText: 'Hook Banner Text (Urdu, Arabic, Hindi, English, Emoji)',
                  border: OutlineInputBorder(),
                ),
                onChanged: controller.setHookBannerText,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: HookBannerTheme.values
                    .map(
                      (t) => ChoiceChip(
                        label: Text(t.name),
                        selected: state.hookBannerTheme == t,
                        onSelected: (_) => controller.setHookBannerTheme(t),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              Text('Banner Duration: ${state.hookBannerDurationSec.toStringAsFixed(1)}s'),
              Slider(
                value: state.hookBannerDurationSec.clamp(1.5, 10.0),
                min: 1.5,
                max: 10.0,
                onChanged: controller.setHookBannerDuration,
              ),
            ],
            const Divider(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-Captions (Burned + .SRT Sidecar)'),
              value: state.enableCaptions,
              onChanged: controller.setCaptionsEnabled,
            ),
            if (state.captionNotice != null) ...<Widget>[
              StatusBanner(message: state.captionNotice!, isWarning: true),
              const SizedBox(height: 8),
            ],
            if (state.enableCaptions) ...<Widget>[
              DropdownButtonFormField<CaptionLanguage>(
                initialValue: state.captionLanguage,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Caption Language',
                  border: OutlineInputBorder(),
                ),
                items: CaptionLanguage.values
                    .map(
                      (l) => DropdownMenuItem<CaptionLanguage>(
                        value: l,
                        child: Text(l.label, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) controller.setCaptionLanguage(v);
                },
              ),
              if (state.captionLanguage.isRtl)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'RTL shaping enabled via libass + HarfBuzz (${state.captionLanguage.fontFamily})',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.secondary),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: CaptionStylePreset.values
                    .map(
                      (s) => ChoiceChip(
                        label: Text(s.name),
                        selected: state.captionStyle == s,
                        onSelected: (_) => controller.setCaptionStyle(s),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: CaptionPosition.values
                    .map(
                      (pos) => ChoiceChip(
                        label: Text(pos == CaptionPosition.bottomSafe ? 'Bottom Safe' : 'Center'),
                        selected: state.captionPosition == pos,
                        onSelected: (_) => controller.setCaptionPosition(pos),
                      ),
                    )
                    .toList(),
              ),
            ],
            const Divider(height: 24),
            Text('Watermark (Text or Image PNG)', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: wmTextCtrl,
              decoration: const InputDecoration(
                labelText: '@Brand Handle Watermark',
                border: OutlineInputBorder(),
              ),
              onChanged: controller.setWatermarkText,
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    state.watermarkImagePath == null
                        ? 'No image logo selected'
                        : p.basename(state.watermarkImagePath!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: controller.pickWatermarkImage,
                  icon: const Icon(Icons.image_outlined, size: 16),
                  label: const Text('Pick Logo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: WatermarkPosition.values
                  .map(
                    (wp) => ChoiceChip(
                      label: Text(wp.name),
                      selected: state.watermarkPosition == wp,
                      onSelected: (_) => controller.setWatermarkPosition(wp),
                    ),
                  )
                  .toList(),
            ),
            Text('Opacity: ${(state.watermarkOpacity * 100).round()}%'),
            Slider(
              value: state.watermarkOpacity,
              min: 0.1,
              max: 1.0,
              onChanged: controller.setWatermarkOpacity,
            ),
            Text('Scale: ${(state.watermarkScaleFraction * 100).round()}%'),
            Slider(
              value: state.watermarkScaleFraction,
              min: 0.05,
              max: 0.30,
              onChanged: controller.setWatermarkScale,
            ),
          ],
        ),
      ),
    );
  }
}
