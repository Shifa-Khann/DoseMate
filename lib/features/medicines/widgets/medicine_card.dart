import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/signed_image.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/medicine.dart';
import '../../../models/medicine_stock.dart';
import '../../../models/reminder.dart';

/// Accessible list card summarizing a medicine course.
class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    required this.reminders,
    required this.stock,
    required this.signedImageUrl,
    required this.onTap,
  });

  final Medicine medicine;
  final List<Reminder> reminders;
  final MedicineStock? stock;
  final String? signedImageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeSummary = reminders.isEmpty
        ? 'No active reminders'
        : reminders
              .map((r) => AppDateUtils.formatTimeString(r.reminderTime))
              .join(', ');

    StatusKind? stockChip;
    if (stock != null) {
      if (stock!.isOutOfStock) {
        stockChip = StatusKind.outOfStock;
      } else if (stock!.isLowStock) {
        stockChip = StatusKind.lowStock;
      }
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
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
                    Text(medicine.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${medicine.dosage} • ${medicine.type.label}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            timeSummary,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    if (stock != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Builder(
                        builder: (context) {
                          final maxQty = stock!.minQuantity > 0
                              ? stock!.minQuantity * 4
                              : 20.0;
                          final ratio = (stock!.quantity / maxQty).clamp(
                            0.0,
                            1.0,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Remaining',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    '${stock!.quantity} ${medicine.type.stockUnit}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 6,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (stockChip != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      StatusChip(kind: stockChip),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
