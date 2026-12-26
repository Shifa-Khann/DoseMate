import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/adherence_summary.dart';

/// Displays today's animated adherence ring, progress, and status counts.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, required this.summary});

  final AdherenceSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final progress = summary.progressRatio ?? 0;
    final percentText = summary.progressPercent == null
        ? 'No data'
        : '${summary.progressPercent}%';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: 0,
                    end: summary.total == 0 ? 0 : progress,
                  ),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return SizedBox(
                      width: 78,
                      height: 78,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 78,
                            height: 78,
                            child: CircularProgressIndicator(
                              value: value,
                              strokeWidth: 8,
                              strokeCap: StrokeCap.round,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                          Text(
                            percentText,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.total == 0
                            ? 'No doses scheduled today'
                            : '${summary.taken} of ${summary.total} completed',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        summary.total == 0
                            ? 'Add a medicine to start tracking.'
                            : summary.remaining == 0
                            ? 'All doses for today are handled!'
                            : '${summary.remaining} dose(s) remaining today',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _CountChip(
                  icon: Icons.check_circle,
                  label: 'Taken',
                  count: summary.taken,
                  foreground: colors.success,
                  background: colors.successContainer,
                ),
                _CountChip(
                  icon: Icons.schedule,
                  label: 'Remaining',
                  count: summary.remaining,
                  foreground: colors.info,
                  background: colors.infoContainer,
                ),
                _CountChip(
                  icon: Icons.cancel,
                  label: 'Missed',
                  count: summary.missed,
                  foreground: colors.danger,
                  background: colors.dangerContainer,
                ),
                _CountChip(
                  icon: Icons.remove_circle_outline,
                  label: 'Skipped',
                  count: summary.skipped,
                  foreground: theme.colorScheme.onSurface,
                  background: theme.colorScheme.surfaceContainerHighest,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.foreground,
    required this.background,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 4,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '$label: $count',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}
