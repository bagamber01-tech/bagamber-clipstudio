import 'package:flutter/material.dart';

import '../../core/downloader/download_models.dart';

/// Per-item bulk download queue card with progress, status badge, and live actions.
class DownloadJobCard extends StatelessWidget {
  const DownloadJobCard({
    required this.job,
    required this.onPause,
    required this.onResume,
    required this.onRetry,
    required this.onCancel,
    required this.onRemove,
    required this.onOpen,
    required this.onSendToClip,
    super.key,
  });

  final DownloadJob job;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  final VoidCallback onRemove;
  final VoidCallback onOpen;
  final VoidCallback onSendToClip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = (job.progress * 100).clamp(0, 100).round();
    final isVideo = !job.format.isAudioOnly;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    job.platform.name.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(job.format.label, style: theme.textTheme.labelSmall),
                const Spacer(),
                Text(
                  job.status.name.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: _statusColor(theme.colorScheme, job.status),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              job.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              job.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (job.status == DownloadStatus.downloading || job.progress > 0) ...<Widget>[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: (job.status == DownloadStatus.downloading && job.progress <= 0)
                      ? null
                      : job.progress.clamp(0.0, 1.0),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Text(
                    (job.status == DownloadStatus.downloading && job.progress <= 0)
                        ? 'Starting...'
                        : '$pct%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  if (job.speedLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 10),
                    Text(job.speedLabel, style: theme.textTheme.labelSmall),
                  ],
                  if (job.etaLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 10),
                    Text('ETA ${job.etaLabel}', style: theme.textTheme.labelSmall),
                  ],
                ],
              ),
            ],
            if (job.errorMessage != null && job.errorMessage!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                job.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (job.status == DownloadStatus.downloading || job.status == DownloadStatus.queued)
                  OutlinedButton.icon(
                    onPressed: onPause,
                    icon: const Icon(Icons.pause, size: 16),
                    label: const Text('Pause'),
                  ),
                if (job.status == DownloadStatus.paused)
                  FilledButton.tonalIcon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow, size: 16),
                    label: const Text('Resume'),
                  ),
                if (job.status == DownloadStatus.failed || job.status == DownloadStatus.cancelled)
                  FilledButton.tonalIcon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                if (job.status == DownloadStatus.downloading ||
                    job.status == DownloadStatus.queued ||
                    job.status == DownloadStatus.paused)
                  TextButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Cancel'),
                  ),
                if (job.status == DownloadStatus.completed) ...<Widget>[
                  FilledButton.tonalIcon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.play_circle_outline, size: 16),
                    label: const Text('Open'),
                  ),
                  if (isVideo)
                    OutlinedButton.icon(
                      onPressed: onSendToClip,
                      icon: const Icon(Icons.auto_awesome, size: 16),
                      label: const Text('Clip'),
                    ),
                ],
                IconButton(
                  tooltip: 'Remove from queue',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(ColorScheme scheme, DownloadStatus status) => switch (status) {
        DownloadStatus.completed => Colors.greenAccent.shade400,
        DownloadStatus.downloading => scheme.primary,
        DownloadStatus.failed => scheme.error,
        DownloadStatus.paused => Colors.amber,
        DownloadStatus.cancelled => scheme.outline,
        DownloadStatus.queued => scheme.secondary,
      };
}
