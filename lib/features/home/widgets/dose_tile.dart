import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/dose_occurrence.dart';

/// Medicine card rendered inside a grouped time slot on the Today timeline.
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
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final med = occurrence.medicine;
    final isTaken = occurrence.status == DoseStatus.taken;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: isTaken ? 0.68 : 1.0,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        borderColor: highlighted ? scheme.primary : null,
        color: occurrence.isConfirmed
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(med.type.icon, color: scheme.primary, size: 22),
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
                          fontSize: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isTaken)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: Icon(
                      Icons.check_circle,
                      color: colors.success,
                      size: 22,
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
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm + 4),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: occurrence.isConfirmed
                  ? Align(
                      key: ValueKey('confirmed-${occurrence.key}'),
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: onUndo,
                        icon: const Icon(Icons.undo, size: 18),
                        label: const Text('Undo'),
                      ),
                    )
                  : Row(
                      key: ValueKey('pending-${occurrence.key}'),
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onTaken,
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Taken'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onSkip,
                            icon: const Icon(Icons.close, size: 18),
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
