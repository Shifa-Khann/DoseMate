import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/validators.dart';
import '../../models/medicine.dart';
import '../../models/medicine_stock.dart';
import '../../providers/medicine_provider.dart';
import '../../providers/stock_provider.dart';
import '../../providers/today_provider.dart';

/// Opens a modal bottom sheet to edit stock, refill, or mark out of stock.
Future<void> showStockEditorSheet(
  BuildContext context, {
  required Medicine medicine,
  MedicineStock? existingStock,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) =>
        _StockEditorSheet(medicine: medicine, existingStock: existingStock),
  );
}

class _StockEditorSheet extends StatefulWidget {
  const _StockEditorSheet({required this.medicine, this.existingStock});

  final Medicine medicine;
  final MedicineStock? existingStock;

  @override
  State<_StockEditorSheet> createState() => _StockEditorSheetState();
}

class _StockEditorSheetState extends State<_StockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyController;
  late final TextEditingController _minController;
  final _refillController = TextEditingController();
  DateTime? _expiryDate;

  @override
  void initState() {
    super.initState();
    final stock = widget.existingStock;
    _qtyController = TextEditingController(
      text: stock == null ? '0' : _fmt(stock.quantity),
    );
    _minController = TextEditingController(
      text: stock == null ? '5' : _fmt(stock.minQuantity),
    );
    _expiryDate = stock?.expiryDate;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _minController.dispose();
    _refillController.dispose();
    super.dispose();
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _pickExpiry() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _expiryDate = AppDateUtils.dateOnly(picked));
  }

  void _applyRefill() {
    final add = double.tryParse(_refillController.text.trim());
    if (add == null || add <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a refill amount greater than 0.')),
      );
      return;
    }
    final current = double.tryParse(_qtyController.text.trim()) ?? 0;
    _qtyController.text = _fmt(current + add);
    _refillController.clear();
    setState(() {});
  }

  Future<void> _save({bool markOutOfStock = false}) async {
    FocusScope.of(context).unfocus();
    if (!markOutOfStock && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final qty = markOutOfStock ? 0.0 : double.parse(_qtyController.text.trim());
    final minQty = double.tryParse(_minController.text.trim()) ?? 5;

    final stockProvider = context.read<StockProvider>();
    final saved = await stockProvider.saveStock(
      medicineId: widget.medicine.id,
      quantity: qty,
      minQuantity: minQty,
      expiryDate: _expiryDate,
    );
    if (!mounted) return;
    if (saved != null) {
      await Future.wait([
        context.read<MedicineProvider>().loadAll(),
        context.read<TodayProvider>().refresh(rebuild: false),
      ]);
      if (!mounted) return;
      Navigator.of(context).pop();
    } else if (stockProvider.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(stockProvider.error!.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stockProvider = context.watch<StockProvider>();
    final unit = widget.medicine.type.stockUnit;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Stock: ${widget.medicine.name}',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _refillController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Refill amount ($unit)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: OutlinedButton(
                      onPressed: stockProvider.isSaving ? null : _applyRefill,
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _qtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Current quantity ($unit)',
                ),
                validator: (v) => Validators.nonNegativeNumber(
                  v,
                  fieldName: 'stock quantity',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _minController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Low-stock alert level ($unit)',
                ),
                validator: (v) => Validators.nonNegativeNumber(
                  v,
                  fieldName: 'low-stock level',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy_outlined),
                title: const Text('Expiry date (optional)'),
                subtitle: Text(
                  _expiryDate == null
                      ? 'Not set'
                      : AppDateUtils.formatShortDate(_expiryDate!),
                ),
                trailing: _expiryDate == null
                    ? const Icon(Icons.calendar_today_outlined)
                    : IconButton(
                        tooltip: 'Clear expiry date',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _expiryDate = null),
                      ),
                onTap: _pickExpiry,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: stockProvider.isSaving ? null : () => _save(),
                child: stockProvider.isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save stock'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: stockProvider.isSaving
                    ? null
                    : () => _save(markOutOfStock: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.production_quantity_limits),
                label: const Text('Mark out of stock'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
