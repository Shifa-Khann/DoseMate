import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../models/medicine.dart';
import '../../models/medicine_stock.dart';
import '../../providers/medicine_provider.dart';
import 'stock_editor_sheet.dart';

/// Displays medicines with low/out-of-stock or expiring/expired inventory.
class StockAlertsScreen extends StatelessWidget {
  const StockAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<MedicineProvider>();

    final tracked = <(Medicine, MedicineStock)>[];
    for (final med in provider.medicines) {
      if (med.isArchived) continue;
      final stock = provider.stockFor(med.id);
      if (stock != null) tracked.add((med, stock));
    }

    final alerts = tracked.where((pair) {
      final s = pair.$2;
      return s.isOutOfStock ||
          s.isLowStock ||
          s.isExpired() ||
          s.isExpiringWithin(30);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Stock & expiry')),
      body: tracked.isEmpty
          ? const EmptyView(
              icon: Icons.inventory_2_outlined,
              title: 'No stock tracked yet',
              description:
                  'Turn on "Track stock" when adding or editing a medicine to '
                  'see low-stock and expiry alerts here.',
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (alerts.isNotEmpty) ...[
                  Text('Needs attention', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  for (final (med, stock) in alerts) ...[
                    _StockCard(medicine: med, stock: stock),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const SizedBox(height: AppSpacing.md),
                ],
                Text(
                  'All tracked medicines',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final (med, stock) in tracked) ...[
                  _StockCard(medicine: med, stock: stock),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.medicine, required this.stock});

  final Medicine medicine;
  final MedicineStock stock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showStockEditorSheet(
          context,
          medicine: medicine,
          existingStock: stock,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      medicine.name,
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
              Text(
                'Remaining: ${stock.quantity} ${medicine.type.stockUnit}'
                ' (min ${stock.minQuantity})',
              ),
              if (stock.expiryDate != null)
                Text(
                  'Expires: ${AppDateUtils.formatShortDate(stock.expiryDate!)}',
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
            ],
          ),
        ),
      ),
    );
  }
}
