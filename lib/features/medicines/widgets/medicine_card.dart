import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/signed_image.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/dose_occurrence.dart';
import '../../../models/medicine.dart';
import '../../../models/medicine_stock.dart';
import '../../../models/reminder.dart';

/// Medicine card with photo, dose, schedule, remaining-doses bar, and
/// edit/delete actions.
class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    required this.reminders,
    required this.stock,
    required this.signedImageUrl,
    this.todayStatus,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final Medicine medicine;
  final List<Reminder> reminders;
  final MedicineStock? stock;
  final String? signedImageUrl;
  final DoseStatus? todayStatus;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final timeSummary = reminders.isEmpty
        ? 'No active reminders'
        : reminders
              .map((r) => AppDateUtils.formatTimeString(r.reminderTime))
              .join(', ');

    StatusKind? badgeKind;
    if (todayStatus != null) {
      badgeKind = switch (todayStatus!) {
        DoseStatus.taken => StatusKind.taken,
        DoseStatus.skipped => StatusKind.skipped,
        DoseStatus.missed => StatusKind.missed,
        DoseStatus.due => StatusKind.due,
        DoseStatus.upcoming => StatusKind.upcoming,
      };
    } else if (stock != null) {
      if (stock!.isOutOfStock) {
        badgeKind = StatusKind.outOfStock;
      } else if (stock!.isLowStock) {
        badgeKind = StatusKind.lowStock;
      }
    }

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SignedImage(
                signedUrl: signedImageUrl,
                width: 60,
                height: 60,
                fallbackIcon: medicine.type.icon,
                borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            medicine.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (badgeKind != null) ...[
                          const SizedBox(width: AppSpacing.xs),
                          StatusChip(kind: badgeKind),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: 2,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              medicine.type.icon,
                              size: 15,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              medicine.dosage,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule,
                              size: 15,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                timeSummary,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 14,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (stock != null) ...[
            const SizedBox(height: AppSpacing.sm + 4),
            Builder(
              builder: (context) {
                final maxQty = stock!.minQuantity > 0
                    ? stock!.minQuantity * 4
                    : 20.0;
                final ratio = (stock!.quantity / maxQty).clamp(0.0, 1.0);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Remaining doses',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '${_fmtQty(stock!.quantity)} ${medicine.type.stockUnit} left',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          if (onEdit != null || onDelete != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Archive or delete medicine',
                    icon: Icon(Icons.delete_outline, color: scheme.error),
                    onPressed: onDelete,
                  ),
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Edit medicine',
                    icon: Icon(Icons.edit_outlined, color: scheme.primary),
                    onPressed: onEdit,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _fmtQty(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}
