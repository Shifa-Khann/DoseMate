import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Semantic statuses supported by [StatusChip].
enum StatusKind {
  taken,
  skipped,
  missed,
  due,
  upcoming,
  lowStock,
  outOfStock,
  expiring,
  expired,
}

/// Accessible status pill that always displays color, an icon, and a text word.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.kind, this.labelOverride});

  final StatusKind kind;
  final String? labelOverride;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final spec = _specFor(kind, colors, theme.colorScheme);
    final label = labelOverride ?? spec.label;

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 4,
          vertical: AppSpacing.xs + 2,
        ),
        decoration: BoxDecoration(
          color: spec.background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: spec.foreground.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(spec.icon, size: 18, color: spec.foreground),
            const SizedBox(width: AppSpacing.xs + 2),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: 14,
                color: spec.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  _ChipSpec _specFor(
    StatusKind kind,
    AppStatusColors status,
    ColorScheme scheme,
  ) {
    return switch (kind) {
      StatusKind.taken => _ChipSpec(
        icon: Icons.check_circle,
        label: 'Taken',
        background: status.successContainer,
        foreground: status.success,
      ),
      StatusKind.skipped => _ChipSpec(
        icon: Icons.remove_circle_outline,
        label: 'Skipped',
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurface,
      ),
      StatusKind.missed => _ChipSpec(
        icon: Icons.cancel,
        label: 'Missed',
        background: status.dangerContainer,
        foreground: status.danger,
      ),
      StatusKind.due => _ChipSpec(
        icon: Icons.notifications_active,
        label: 'Due now',
        background: status.warningContainer,
        foreground: status.warning,
      ),
      StatusKind.upcoming => _ChipSpec(
        icon: Icons.schedule,
        label: 'Upcoming',
        background: status.infoContainer,
        foreground: status.info,
      ),
      StatusKind.lowStock => _ChipSpec(
        icon: Icons.inventory_2_outlined,
        label: 'Low stock',
        background: status.warningContainer,
        foreground: status.warning,
      ),
      StatusKind.outOfStock => _ChipSpec(
        icon: Icons.production_quantity_limits,
        label: 'Out of stock',
        background: status.dangerContainer,
        foreground: status.danger,
      ),
      StatusKind.expiring => _ChipSpec(
        icon: Icons.event_busy,
        label: 'Expiring soon',
        background: status.warningContainer,
        foreground: status.warning,
      ),
      StatusKind.expired => _ChipSpec(
        icon: Icons.warning_amber_rounded,
        label: 'Expired',
        background: status.dangerContainer,
        foreground: status.danger,
      ),
    };
  }
}

class _ChipSpec {
  const _ChipSpec({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
}
