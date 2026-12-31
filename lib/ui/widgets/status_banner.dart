import 'package:flutter/material.dart';

/// Compact dismissible banner for info, warning, or success feedback.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    required this.message,
    this.isWarning = false,
    this.icon,
    super.key,
  });

  final String message;
  final bool isWarning;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isWarning
        ? scheme.errorContainer.withValues(alpha: 0.45)
        : scheme.primaryContainer.withValues(alpha: 0.45);
    final fg = isWarning ? scheme.onErrorContainer : scheme.onSurface;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isWarning ? scheme.error : scheme.primary).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            icon ?? (isWarning ? Icons.warning_amber_rounded : Icons.info_outline_rounded),
            size: 18,
            color: isWarning ? scheme.error : scheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
