import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../state/clip_controller.dart';
import '../../state/clip_state.dart';

/// Source link / local video picker & AI Viral Hook Finder configuration card.
class ClipSourceCard extends StatelessWidget {
  const ClipSourceCard({
    required this.state,
    required this.controller,
    required this.aiLabel,
    required this.urlCtrl,
    super.key,
  });

  final ClipStudioState state;
  final ClipController controller;
  final String aiLabel;
  final TextEditingController urlCtrl;

  @override
  Widget build(BuildContext context) {
    final lenDropdown = DropdownButtonFormField<ClipLengthOption>(
      initialValue: state.clipLength,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Clip Length',
        border: OutlineInputBorder(),
      ),
      items: ClipLengthOption.values
          .map(
            (o) => DropdownMenuItem<ClipLengthOption>(
              value: o,
              child: Text(o.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) controller.setClipLength(v);
      },
    );
    final cntDropdown = DropdownButtonFormField<int>(
      initialValue: state.hookCount,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Hooks Count',
        border: OutlineInputBorder(),
      ),
      items: const <int>[3, 5, 7, 10, 12]
          .map(
            (n) => DropdownMenuItem<int>(
              value: n,
              child: Text('Top $n Hooks', overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) controller.setHookCount(v);
      },
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text('AI Viral Hook Finder', style: Theme.of(context).textTheme.titleMedium),
                Chip(label: Text(aiLabel, overflow: TextOverflow.ellipsis)),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const <ButtonSegment<bool>>[
                ButtonSegment<bool>(value: true, label: Text('From Link'), icon: Icon(Icons.link)),
                ButtonSegment<bool>(value: false, label: Text('Local Video'), icon: Icon(Icons.folder_open)),
              ],
              selected: <bool>{state.fromLink},
              onSelectionChanged: (sel) => controller.setSourceMode(fromLink: sel.first),
            ),
            const SizedBox(height: 12),
            if (state.fromLink)
              TextField(
                controller: urlCtrl,
                decoration: InputDecoration(
                  labelText: 'YouTube / Video URL',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Paste URL',
                    onPressed: () async {
                      await controller.pasteSourceUrl();
                      urlCtrl.text = state.sourceUrl;
                    },
                    icon: const Icon(Icons.paste_rounded),
                  ),
                ),
                onChanged: controller.setSourceUrl,
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      state.localVideoPath == null
                          ? 'No local video selected'
                          : p.basename(state.localVideoPath!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: controller.pickLocalVideo,
                    icon: const Icon(Icons.video_library_outlined, size: 18),
                    label: const Text('Browse Video'),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (_, box) {
                if (box.maxWidth < 460) {
                  return Column(
                    children: <Widget>[lenDropdown, const SizedBox(height: 10), cntDropdown],
                  );
                }
                return Row(
                  children: <Widget>[
                    Expanded(child: lenDropdown),
                    const SizedBox(width: 10),
                    Expanded(child: cntDropdown),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: state.isBusy ? null : controller.findViralHooks,
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Find Viral Hooks'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
