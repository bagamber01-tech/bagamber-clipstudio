import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/downloader/download_models.dart';
import '../../state/downloader_controller.dart';
import '../../state/library_controller.dart';
import '../../state/router_controller.dart';
import '../widgets/job_card.dart';
import '../widgets/status_banner.dart';

/// Multi-platform bulk downloader screen (1..4 parallel queue + batch import + drag/drop).
class DownloadScreen extends ConsumerStatefulWidget {
  const DownloadScreen({super.key});

  @override
  ConsumerState<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends ConsumerState<DownloadScreen> {
  final TextEditingController _urlCtrl = TextEditingController();
  bool _isDragging = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(downloaderControllerProvider);
    final ctrl = ref.read(downloaderControllerProvider.notifier);
    final jobs = state.filteredJobs;

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: (details) async {
        setState(() => _isDragging = false);
        final dropped = details.files.map((f) => f.path).join('\n');
        if (dropped.isNotEmpty) {
          await ctrl.enqueueRawText(dropped);
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            shape: _isDragging
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                  )
                : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.cloud_download_rounded, size: 20, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Multi-Platform Bulk Downloader',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'YouTube, Shorts, TikTok, Reels, Facebook, X, Pinterest & Threads — saved locally.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Paste 1 or more video URLs (one per line)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: DownloadFormatPreset.values
                        .map(
                          (f) => ChoiceChip(
                            label: Text(f.label),
                            selected: state.selectedFormat == f,
                            onSelected: (_) => ctrl.setFormat(f),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: state.isBusy
                          ? null
                          : () async {
                              await ctrl.enqueueRawText(_urlCtrl.text, startImmediately: true);
                              _urlCtrl.clear();
                            },
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Download Now'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: state.isBusy
                            ? null
                            : () async {
                                await ctrl.enqueueRawText(_urlCtrl.text, startImmediately: false);
                                _urlCtrl.clear();
                              },
                        icon: const Icon(Icons.queue_outlined, size: 18),
                        label: const Text('Add Paused'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final txt = await ctrl.readClipboardUrl();
                          if (txt != null && mounted) {
                            _urlCtrl.text = _urlCtrl.text.trim().isEmpty
                                ? txt
                                : '${_urlCtrl.text.trim()}\n$txt';
                          }
                        },
                        icon: const Icon(Icons.paste_rounded, size: 18),
                        label: const Text('Paste'),
                      ),
                      OutlinedButton.icon(
                        onPressed: state.isBusy ? null : () => ctrl.inspectUrl(_urlCtrl.text.split('\n').first),
                        icon: const Icon(Icons.search_rounded, size: 18),
                        label: const Text('Inspect'),
                      ),
                      OutlinedButton.icon(
                        onPressed: ctrl.importUrlListFile,
                        icon: const Icon(Icons.upload_file_outlined, size: 18),
                        label: const Text('Import .txt'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final first = _urlCtrl.text.trim().split('\n').first.trim();
                          if (first.isNotEmpty) {
                            ref.read(routerControllerProvider.notifier).openAiClipWithUrl(first);
                          }
                        },
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: const Text('Send to AI Clip'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (state.statusMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            StatusBanner(message: state.statusMessage!),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text(
                'Queue (${state.jobs.length})',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              const Text('Parallel: '),
              DropdownButton<int>(
                value: state.maxConcurrency,
                items: const <int>[1, 2, 3, 4]
                    .map((n) => DropdownMenuItem<int>(value: n, child: Text('$n')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) ctrl.setMaxConcurrency(v);
                },
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton(onPressed: ctrl.pauseAll, child: const Text('Pause All')),
              OutlinedButton(onPressed: ctrl.resumeAll, child: const Text('Resume All')),
              OutlinedButton(onPressed: ctrl.retryAllFailed, child: const Text('Retry Failed')),
              OutlinedButton(onPressed: ctrl.cancelAll, child: const Text('Cancel All')),
              TextButton(onPressed: ctrl.clearCompleted, child: const Text('Clear Done')),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: QueueFilter.values
                  .map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(f.name),
                        selected: state.filter == f,
                        onSelected: (_) => ctrl.setFilter(f),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (jobs.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Queue is empty. Paste links above to start.')),
              ),
            )
          else
            ...jobs.map(
              (job) => DownloadJobCard(
                job: job,
                onPause: () => ctrl.pauseItem(job.id),
                onResume: () => ctrl.resumeItem(job.id),
                onRetry: () => ctrl.retryItem(job.id),
                onCancel: () => ctrl.cancelItem(job.id),
                onRemove: () => ctrl.removeItem(job.id),
                onOpen: () {
                  if (job.outputPath != null) {
                    ref.read(libraryControllerProvider.notifier).openFile(
                          job.outputPath!,
                          isAudio: job.format.isAudioOnly,
                        );
                  }
                },
                onSendToClip: () {
                  if (job.outputPath != null) {
                    ref.read(routerControllerProvider.notifier).openAiClipWithLocalFile(job.outputPath!);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
