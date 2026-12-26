import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/dose_occurrence.dart';

/// Timeline-style dose card on Home with Taken, Skip, and Undo actions.
class DoseTile extends StatelessWidget {
  const DoseTile({
    super.key,
    required this.occurrence,
    required this.highlighted,
    required this.onTaken,
    required this.onSkip,
    required this.onUndo,
  });

  final DoseOccurrence occurrence;
  final bool highlighted;
  final VoidCallback onTaken;
  final VoidCallback onSkip;
  final VoidCallback onUndo;

  StatusKind get _statusKind => switch (occurrence.status) {
    DoseStatus.taken => StatusKind.taken,
    DoseStatus.skipped => StatusKind.skipped,
    DoseStatus.missed => StatusKind.missed,
    DoseStatus.due => StatusKind.due,
    DoseStatus.upcoming => StatusKind.upcoming,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final med = occurrence.medicine;
    final timeStr = AppDateUtils.formatDisplayTime(occurrence.scheduledAt);
    final timeParts = timeStr.split(' ');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(
          color: highlighted
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: highlighted ? 2.5 : 1,
        ),
        color: occurrence.isConfirmed
            ? theme.colorScheme.surfaceContainerLowest
            : theme.colorScheme.surfaceContainerLow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 64,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        timeParts.first,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (timeParts.length > 1)
                        Text(
                          timeParts.last,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(
                      alpha: 0.65,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    med.type.icon,
                    color: theme.colorScheme.onPrimaryContainer,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(med.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${med.dosage} • ${med.type.label}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(kind: _statusKind),
              ],
            ),
            if (occurrence.isPendingSync) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Saved offline — will sync when connected',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: occurrence.isConfirmed
                  ? Align(
                      key: ValueKey('confirmed-${occurrence.key}'),
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: onUndo,
                        icon: const Icon(Icons.undo),
                        label: const Text('Undo'),
                      ),
                    )
                  : Row(
                      key: ValueKey('pending-${occurrence.key}'),
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onTaken,
                            icon: const Icon(Icons.check),
                            label: const Text('Taken'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onSkip,
                            icon: const Icon(Icons.close),
                            label: const Text('Skip'),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
