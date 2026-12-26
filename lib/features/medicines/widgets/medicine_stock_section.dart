import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../models/medicine.dart';

/// Optional stock tracking card inside the Add/Edit Medicine form.
class MedicineStockSection extends StatelessWidget {
  const MedicineStockSection({
    super.key,
    required this.medicineType,
    required this.trackStock,
    required this.stockQtyController,
    required this.minStockController,
    required this.expiryDate,
    required this.onTrackChanged,
    required this.onPickExpiry,
    required this.onClearExpiry,
  });

  final MedicineType medicineType;
  final bool trackStock;
  final TextEditingController stockQtyController;
  final TextEditingController minStockController;
  final DateTime? expiryDate;
  final ValueChanged<bool> onTrackChanged;
  final VoidCallback onPickExpiry;
  final VoidCallback onClearExpiry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Track stock'),
              subtitle: Text(
                'Counts down in ${medicineType.stockUnit} when doses are taken',
              ),
              value: trackStock,
              onChanged: onTrackChanged,
            ),
            if (trackStock) ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: stockQtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Current stock (${medicineType.stockUnit})',
                ),
                validator: (v) => trackStock
                    ? Validators.nonNegativeNumber(
                        v,
                        fieldName: 'stock quantity',
                      )
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: minStockController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Low-stock warning (${medicineType.stockUnit})',
                ),
                validator: (v) => trackStock
                    ? Validators.nonNegativeNumber(
                        v,
                        fieldName: 'low-stock level',
                      )
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy_outlined),
                title: const Text('Expiry date (optional)'),
                subtitle: Text(
                  expiryDate == null
                      ? 'Not set'
                      : AppDateUtils.formatShortDate(expiryDate!),
                ),
                trailing: expiryDate == null
                    ? const Icon(Icons.calendar_today_outlined)
                    : IconButton(
                        tooltip: 'Clear expiry date',
                        icon: const Icon(Icons.clear),
                        onPressed: onClearExpiry,
                      ),
                onTap: onPickExpiry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
