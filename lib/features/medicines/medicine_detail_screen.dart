import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/signed_image.dart';
import '../../core/widgets/status_chip.dart';
import '../../models/dose_occurrence.dart';
import '../../models/medicine.dart';
import '../../providers/medicine_provider.dart';
import '../../providers/today_provider.dart';
import '../stock/stock_editor_sheet.dart';

/// Displays complete details, active reminders, stock, and safe delete options.
class MedicineDetailScreen extends StatelessWidget {
  const MedicineDetailScreen({super.key, required this.medicineId});

  final String medicineId;

  Future<void> _archive(BuildContext context, Medicine medicine) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Archive medicine',
      message:
          'This hides ${medicine.name} from active medicines and stops its reminders, while keeping all past history.',
      confirmLabel: 'Archive',
    );
    if (!confirmed || !context.mounted) return;
    final ok = await context.read<MedicineProvider>().archiveMedicine(
      medicine.id,
    );
    if (!context.mounted) return;
    if (ok) await context.read<TodayProvider?>()?.refresh();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Medicine archived. History was preserved.'
              : context.read<MedicineProvider>().error?.message ??
                    'Could not archive medicine.',
        ),
      ),
    );
  }

  Future<void> _restore(BuildContext context, Medicine medicine) async {
    final ok = await context.read<MedicineProvider>().restoreMedicine(
      medicine.id,
    );
    if (!context.mounted) return;
    if (ok) await context.read<TodayProvider?>()?.refresh();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Medicine restored. Edit it to add reminder times.'
              : context.read<MedicineProvider>().error?.message ??
                    'Could not restore medicine.',
        ),
      ),
    );
  }

  Future<void> _deletePermanently(
    BuildContext context,
    Medicine medicine,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete permanently?',
      message:
          'Delete ${medicine.name} permanently, including history? All reminders, dose logs, and stock records for this medicine will be erased and cannot be undone.',
      confirmLabel: 'Delete permanently',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final ok = await context.read<MedicineProvider>().deleteMedicinePermanently(
      medicine,
    );
    if (!context.mounted) return;
    if (ok) {
      await context.read<TodayProvider?>()?.refresh();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Medicine deleted permanently.')),
      );
      context.go(AppRoutes.medicines);
    } else {
      final err = context.read<MedicineProvider>().error;
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<MedicineProvider>();
    final medicine = provider.findById(medicineId);

    if (medicine == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Medicine')),
        body: ErrorView(
          title: 'Medicine not found',
          message: 'This medicine may have been deleted.',
          retryLabel: 'Back to medicines',
          onRetry: () => context.go(AppRoutes.medicines),
        ),
      );
    }

    final reminders = provider.remindersFor(medicine.id);
    final stock = provider.stockFor(medicine.id);
    final status = medicine.statusOn(DateTime.now());
    final imageUrl = provider.signedImageUrlFor(medicine.imagePath);
    final history =
        context.watch<TodayProvider?>()?.recentHistoryForMedicine(
          medicine.id,
          days: 14,
        ) ??
        const <DoseOccurrence>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(medicine.name),
        actions: [
          IconButton(
            tooltip: 'Edit medicine',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(AppRoutes.editMedicine(medicine.id)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (medicine.imagePath != null && medicine.imagePath!.isNotEmpty) ...[
            SignedImage(
              signedUrl: imageUrl,
              height: 200,
              width: double.infinity,
              fallbackIcon: medicine.type.icon,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        medicine.type.icon,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          medicine.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${medicine.dosage} • ${medicine.type.label} • ${status.label}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (medicine.genericName != null &&
                      medicine.genericName!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _DetailRow(
                      label: 'Generic name',
                      value: medicine.genericName!,
                    ),
                  ],
                  _DetailRow(
                    label: 'Start date',
                    value: AppDateUtils.formatShortDate(medicine.startDate),
                  ),
                  _DetailRow(
                    label: 'End date',
                    value: medicine.endDate == null
                        ? 'Ongoing'
                        : AppDateUtils.formatShortDate(medicine.endDate!),
                  ),
                  if (medicine.doctorName != null &&
                      medicine.doctorName!.isNotEmpty)
                    _DetailRow(label: 'Doctor', value: medicine.doctorName!),
                  if (medicine.instructions != null &&
                      medicine.instructions!.isNotEmpty)
                    _DetailRow(
                      label: 'Instructions',
                      value: medicine.instructions!,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Active reminders', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  if (reminders.isEmpty)
                    const Text('No active reminders set.')
                  else
                    for (final reminder in reminders)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          children: [
                            const Icon(Icons.alarm, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                '${AppDateUtils.formatTimeString(reminder.reminderTime)}'
                                ' • ${reminder.frequencySummary}'
                                ' (${reminder.doseQuantity} ${medicine.type.stockUnit})',
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          if (stock != null) ...[
            const SizedBox(height: AppSpacing.md),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Stock',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () => showStockEditorSheet(
                            context,
                            medicine: medicine,
                            existingStock: stock,
                          ),
                          child: const Text('Refill / Edit'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        if (stock.isOutOfStock)
                          const StatusChip(kind: StatusKind.outOfStock)
                        else if (stock.isLowStock)
                          const StatusChip(kind: StatusKind.lowStock),
                        if (stock.isExpired())
                          const StatusChip(kind: StatusKind.expired)
                        else if (stock.isExpiringWithin(30))
                          const StatusChip(kind: StatusKind.expiring),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _DetailRow(
                      label: 'Remaining',
                      value: '${stock.quantity} ${medicine.type.stockUnit}',
                    ),
                    _DetailRow(
                      label: 'Low-stock alert at',
                      value: '${stock.minQuantity} ${medicine.type.stockUnit}',
                    ),
                    if (stock.expiryDate != null)
                      _DetailRow(
                        label: 'Expiry date',
                        value: AppDateUtils.formatShortDate(stock.expiryDate!),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent history (14 days)',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (history.isEmpty)
                    const Text('No recorded or scheduled doses yet.')
                  else
                    for (final occ in history.take(10))
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${AppDateUtils.formatShortDate(occ.scheduledDate)} • '
                                '${AppDateUtils.formatDisplayTime(occ.scheduledAt)}',
                              ),
                            ),
                            StatusChip(
                              kind: switch (occ.status) {
                                DoseStatus.taken => StatusKind.taken,
                                DoseStatus.skipped => StatusKind.skipped,
                                DoseStatus.missed => StatusKind.missed,
                                DoseStatus.due => StatusKind.due,
                                DoseStatus.upcoming => StatusKind.upcoming,
                              },
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (medicine.isArchived)
            FilledButton.icon(
              onPressed: provider.isSaving
                  ? null
                  : () => _restore(context, medicine),
              icon: const Icon(Icons.unarchive_outlined),
              label: const Text('Restore medicine'),
            )
          else
            OutlinedButton.icon(
              onPressed: provider.isSaving
                  ? null
                  : () => _archive(context, medicine),
              icon: const Icon(Icons.archive_outlined),
              label: const Text('Archive medicine (keep history)'),
            ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: provider.isSaving
                ? null
                : () => _deletePermanently(context, medicine),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete permanently, including history'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
