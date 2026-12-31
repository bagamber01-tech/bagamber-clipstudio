import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../state/clip_controller.dart';
import '../../state/clip_state.dart';

/// Split-Screen gaming / background loop configuration panel.
class SplitScreenPanel extends StatelessWidget {
  const SplitScreenPanel({
    required this.state,
    required this.controller,
    super.key,
  });

  final ClipStudioState state;
  final ClipController controller;

  @override
  Widget build(BuildContext context) {
    final bgName = state.splitBgVideoPath == null
        ? 'No background loop selected'
        : p.basename(state.splitBgVideoPath!);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Split-Screen Background Loop', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(child: Text(bgName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: controller.pickSplitBackgroundVideo,
                  icon: const Icon(Icons.video_file_outlined, size: 16),
                  label: const Text('Pick BG'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Main Clip on Top (BG on Bottom)'),
              value: state.splitMainOnTop,
              onChanged: controller.setSplitMainOnTop,
            ),
            Text('Main Split Ratio: ${(state.splitMainFraction * 100).round()}%'),
            Slider(
              value: state.splitMainFraction,
              min: 0.35,
              max: 0.70,
              divisions: 7,
              onChanged: controller.setSplitFraction,
            ),
            Text('Main Audio: ${(state.splitMainAudioGain * 100).round()}%'),
            Slider(
              value: state.splitMainAudioGain,
              min: 0,
              max: 1.5,
              onChanged: (v) => controller.setSplitAudioGains(v, state.splitBgAudioGain),
            ),
            Text('BG Loop Audio: ${(state.splitBgAudioGain * 100).round()}%'),
            Slider(
              value: state.splitBgAudioGain,
              min: 0,
              max: 1.0,
              onChanged: (v) => controller.setSplitAudioGains(state.splitMainAudioGain, v),
            ),
          ],
        ),
      ),
    );
  }
}
