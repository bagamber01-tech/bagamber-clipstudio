import 'package:flutter/material.dart';

import '../../state/clip_controller.dart';
import '../../state/clip_state.dart';

/// Trim bounds, clip title, and 1-tap copy viral caption/hashtags card.
class ClipTrimSocialCard extends StatelessWidget {
  const ClipTrimSocialCard({
    required this.state,
    required this.controller,
    required this.titleCtrl,
    required this.startCtrl,
    required this.endCtrl,
    required this.captionCtrl,
    required this.tagsCtrl,
    super.key,
  });

  final ClipStudioState state;
  final ClipController controller;
  final TextEditingController titleCtrl;
  final TextEditingController startCtrl;
  final TextEditingController endCtrl;
  final TextEditingController captionCtrl;
  final TextEditingController tagsCtrl;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Trim & Social Caption', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Clip Title', border: OutlineInputBorder()),
              onChanged: controller.setClipTitle,
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: startCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Start (sec)', border: OutlineInputBorder()),
                    onChanged: (v) => controller.setTrimBounds(double.tryParse(v) ?? 0, state.endSec),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: endCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'End (sec)', border: OutlineInputBorder()),
                    onChanged: (v) => controller.setTrimBounds(state.startSec, double.tryParse(v) ?? 60),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: captionCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Viral Caption', border: OutlineInputBorder()),
              onChanged: (v) => controller.setSocialFields(v, tagsCtrl.text),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: tagsCtrl,
              decoration: const InputDecoration(labelText: 'Hashtags', border: OutlineInputBorder()),
              onChanged: (v) => controller.setSocialFields(captionCtrl.text, v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: state.isBusy ? null : controller.generateSocialMeta,
                  icon: const Icon(Icons.auto_fix_high, size: 16),
                  label: const Text('Generate Caption'),
                ),
                OutlinedButton.icon(
                  onPressed: () => controller.copyText(
                    '${titleCtrl.text}\n\n${captionCtrl.text}\n\n${tagsCtrl.text}'.trim(),
                    'Copied viral caption & hashtags!',
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy All'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
