import 'package:flutter/material.dart';

import '../../core/ai_studio/ai_models.dart';

/// Displays an AI-suggested viral hook with score badge, timestamps, and 1-tap copy/load actions.
class HookCard extends StatelessWidget {
  const HookCard({
    required this.hook,
    required this.selected,
    required this.onToggleSelected,
    required this.onLoadIntoEditor,
    required this.onCopySocial,
    required this.onRenderNow,
    super.key,
  });

  final ViralHookSuggestion hook;
  final bool selected;
  final ValueChanged<bool> onToggleSelected;
  final VoidCallback onLoadIntoEditor;
  final VoidCallback onCopySocial;
  final VoidCallback onRenderNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Checkbox(
                  value: selected,
                  onChanged: (v) => onToggleSelected(v ?? false),
                ),
                Expanded(
                  child: Text(
                    hook.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${hook.score}/100',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${_fmt(hook.startSec)} – ${_fmt(hook.endSec)} (${hook.durationSec.round()}s)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hook.reasoning,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hook.hashtags.join(' '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: onLoadIntoEditor,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Load'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onCopySocial,
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy Caption & Tags'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: onRenderNow,
                        icon: const Icon(Icons.movie_creation_outlined, size: 16),
                        label: const Text('Render'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(double sec) {
    final total = sec.round().clamp(0, 36000);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
