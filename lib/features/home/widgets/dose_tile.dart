import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/dose_occurrence.dart';

/// Displays one scheduled dose on Home with Taken, Skip, and Undo actions.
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

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(
          color: highlighted
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: highlighted ? 2.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(med.type.icon, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(med.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${AppDateUtils.formatDisplayTime(occurrence.scheduledAt)}'
                        ' • ${med.dosage}',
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
            if (occurrence.isConfirmed)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo),
                  label: const Text('Undo'),
                ),
              )
            else
              Row(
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
          ],
        ),
      ),
    );
  }
}
