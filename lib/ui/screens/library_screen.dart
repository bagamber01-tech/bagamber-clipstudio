import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/library_scanner.dart';
import '../../state/library_controller.dart';
import '../../state/router_controller.dart';
import '../widgets/status_banner.dart';
import '../widgets/video_preview_dialog.dart';

/// Local-first Library screen with filters, search, sort, multi-select share, preview & delete.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(libraryControllerProvider);
    final ctrl = ref.read(libraryControllerProvider.notifier);
    final items = s.visibleItems;
    final usedMb = (s.totalBytes / (1024 * 1024)).toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text('Library ($usedMb MB)', style: Theme.of(context).textTheme.titleMedium),
            OutlinedButton.icon(
              onPressed: ctrl.scanLibrary,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
            ),
            OutlinedButton.icon(
              onPressed: ctrl.openDownloadsFolder,
              icon: const Icon(Icons.folder_open, size: 16),
              label: const Text('Open Folder'),
            ),
            OutlinedButton.icon(
              onPressed: ctrl.toggleSelectMode,
              icon: const Icon(Icons.checklist, size: 16),
              label: Text(s.isSelectMode ? 'Done' : 'Select'),
            ),
            if (s.isSelectMode) ...<Widget>[
              FilledButton.tonalIcon(
                onPressed: ctrl.shareSelected,
                icon: const Icon(Icons.share, size: 16),
                label: Text('Share (${s.selectedIds.length})'),
              ),
              OutlinedButton.icon(
                onPressed: s.selectedIds.isEmpty
                    ? null
                    : () => _confirmDelete(context, () => ctrl.deleteItems(s.selectedIds)),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Delete'),
              ),
            ] else
              FilledButton.tonalIcon(
                onPressed: ctrl.shareAllClips,
                icon: const Icon(Icons.share, size: 16),
                label: const Text('Share Clips'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search saved videos or clips...',
                  border: OutlineInputBorder(),
                ),
                onChanged: ctrl.setSearchQuery,
              ),
            ),
            const SizedBox(width: 10),
            DropdownButton<LibrarySortMode>(
              value: s.sortMode,
              items: LibrarySortMode.values
                  .map((m) => DropdownMenuItem<LibrarySortMode>(value: m, child: Text(m.name)))
                  .toList(),
              onChanged: (v) {
                if (v != null) ctrl.setSortMode(v);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: LibraryCategory.values
              .map(
                (c) => FilterChip(
                  label: Text(c.name.toUpperCase()),
                  selected: s.category == c,
                  onSelected: (_) => ctrl.setCategory(c),
                ),
              )
              .toList(),
        ),
        if (s.statusMessage != null) ...<Widget>[
          const SizedBox(height: 10),
          StatusBanner(message: s.statusMessage!),
        ],
        const SizedBox(height: 12),
        if (s.isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: Text('No saved media yet. Download or export a clip!')),
            ),
          )
        else
          ...items.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: s.isSelectMode
                    ? Checkbox(
                        value: s.selectedIds.contains(item.id),
                        onChanged: (_) => ctrl.toggleItemSelected(item.id),
                      )
                    : Icon(item.isAudio ? Icons.audiotrack : (item.isClip ? Icons.auto_awesome : Icons.movie_outlined)),
                title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${item.sizeLabel} • ${item.isClip ? "Clip" : (item.isAudio ? "Audio" : "Download")}${item.srtPath != null ? " • .SRT" : ""}'),
                trailing: Wrap(
                  spacing: 4,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Preview',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => VideoPreviewDialog(
                          title: item.name,
                          filePath: item.path,
                          onOpenExternal: () => ctrl.openFile(item.path, isAudio: item.isAudio),
                        ),
                      ),
                      icon: const Icon(Icons.play_circle_outline),
                    ),
                    if (!item.isAudio)
                      IconButton(
                        tooltip: 'Send to AI Clip',
                        onPressed: () => ref.read(routerControllerProvider.notifier).openAiClipWithLocalFile(item.path),
                        icon: const Icon(Icons.auto_awesome_outlined),
                      ),
                    if (item.socialCaption != null || item.socialHashtags.isNotEmpty)
                      IconButton(
                        tooltip: 'Copy Caption & Tags',
                        onPressed: () => ctrl.copySidecarMeta(item),
                        icon: const Icon(Icons.copy_rounded),
                      ),
                    IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _confirmDelete(context, () => ctrl.deleteItems(<String>[item.id])),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, VoidCallback onConfirm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete selected media?'),
        content: const Text('This removes the media file and any linked .srt/.meta.json sidecar.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) onConfirm();
  }
}
