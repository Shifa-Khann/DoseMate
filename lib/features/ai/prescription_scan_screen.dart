import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/medicine.dart';
import '../../models/scan_result.dart';
import '../../providers/ai_provider.dart';
import '../../services/storage_service.dart';
import 'ai_consent_screen.dart';

/// Editable review item for one scanned medicine.
class _ReviewEntry {
  _ReviewEntry(ScannedMedicineItem item)
    : selected = false,
      nameController = TextEditingController(text: item.name ?? ''),
      dosageController = TextEditingController(text: item.dosage ?? ''),
      instructionsController = TextEditingController(
        text: item.instructions ?? '',
      ),
      type = item.type ?? MedicineType.tablet,
      frequencyText = item.frequencyText,
      timesPerDay = item.timesPerDay,
      durationDays = item.durationDays,
      unclearFields = item.unclearFields;

  bool selected;
  final TextEditingController nameController;
  final TextEditingController dosageController;
  final TextEditingController instructionsController;
  MedicineType type;
  final String? frequencyText;
  final int? timesPerDay;
  final int? durationDays;
  final List<String> unclearFields;

  void dispose() {
    nameController.dispose();
    dosageController.dispose();
    instructionsController.dispose();
  }
}

/// Scans a prescription image and requires user review + confirmation before
/// opening the Add Medicine form.
class PrescriptionScanScreen extends StatefulWidget {
  const PrescriptionScanScreen({super.key});

  @override
  State<PrescriptionScanScreen> createState() => _PrescriptionScanScreenState();
}

class _PrescriptionScanScreenState extends State<PrescriptionScanScreen> {
  Uint8List? _imageBytes;
  final List<_ReviewEntry> _entries = [];

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAndScan(ImageSource source) async {
    final storage = context.read<StorageService>();
    final bytes = await storage.pickAndCompressImage(
      source: source,
      bucket: StorageBucket.prescriptions,
    );
    if (!mounted || bytes == null) return;

    setState(() {
      _imageBytes = bytes;
      for (final e in _entries) {
        e.dispose();
      }
      _entries.clear();
    });

    final result = await context.read<AiProvider>().scanPrescription(bytes);
    if (!mounted || result == null) return;

    setState(() {
      for (final item in result.items) {
        _entries.add(_ReviewEntry(item));
      }
    });
  }

  Future<void> _confirmAndAdd() async {
    final confirmed = _entries.where((e) => e.selected).toList();
    if (confirmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tick at least one medicine to review and add.'),
        ),
      );
      return;
    }

    for (final entry in confirmed) {
      if (entry.nameController.text.trim().isEmpty ||
          entry.dosageController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please fill in the name and dosage for every ticked medicine.',
            ),
          ),
        );
        return;
      }
    }

    for (final entry in confirmed) {
      if (!mounted) return;
      final item = ScannedMedicineItem(
        name: entry.nameController.text.trim(),
        dosage: entry.dosageController.text.trim(),
        type: entry.type,
        frequencyText: entry.frequencyText,
        timesPerDay: entry.timesPerDay,
        durationDays: entry.durationDays,
        instructions: entry.instructionsController.text.trim().isEmpty
            ? null
            : entry.instructionsController.text.trim(),
        unclearFields: entry.unclearFields,
      );
      await context.push(AppRoutes.addMedicine, extra: {'prefill': item});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();

    if (!ai.hasConsented) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan prescription')),
        body: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Scan prescription')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Take a clear photo of a prescription to read medicines for your review.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      FilledButton.icon(
                        onPressed: ai.isBusy
                            ? null
                            : () => _pickAndScan(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed: ai.isBusy
                            ? null
                            : () => _pickAndScan(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_imageBytes != null) ...[
            const SizedBox(height: AppSpacing.md),
            Card(
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 200,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (ai.isBusy)
            const LoadingView(message: 'Reading prescription...')
          else if (ai.error != null)
            ErrorView(message: ai.error!.message)
          else if (_entries.isNotEmpty) ...[
            Text(
              'Review extracted medicines',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Check each field against the photo, tick the medicines you want to add, and press Confirm.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < _entries.length; i++) ...[
              _ScannedItemCard(
                entry: _entries[i],
                colors: colors,
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            FilledButton.icon(
              onPressed: _confirmAndAdd,
              icon: const Icon(Icons.check),
              label: const Text('Confirm selected'),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const AiDisclaimer(),
        ],
      ),
    );
  }
}

class _ScannedItemCard extends StatelessWidget {
  const _ScannedItemCard({
    required this.entry,
    required this.colors,
    required this.onChanged,
  });

  final _ReviewEntry entry;
  final AppStatusColors colors;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final hasUnclear = entry.unclearFields.isNotEmpty;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(
          color: hasUnclear
              ? colors.warning
              : Theme.of(context).colorScheme.outlineVariant,
          width: hasUnclear ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: entry.selected,
              onChanged: (v) {
                entry.selected = v ?? false;
                onChanged();
              },
              title: const Text('Include this medicine'),
            ),
            if (hasUnclear) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.warningContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: colors.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Unclear fields: ${entry.unclearFields.join(', ')}. Please verify against the photo.',
                        style: TextStyle(color: colors.warning),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            TextField(
              controller: entry.nameController,
              decoration: InputDecoration(
                labelText: 'Medicine name *',
                suffixIcon: entry.unclearFields.contains('name')
                    ? Icon(Icons.warning_amber_rounded, color: colors.warning)
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: entry.dosageController,
              decoration: InputDecoration(
                labelText: 'Dosage *',
                suffixIcon: entry.unclearFields.contains('dosage')
                    ? Icon(Icons.warning_amber_rounded, color: colors.warning)
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<MedicineType>(
              initialValue: entry.type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: MedicineType.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                entry.type = v;
                onChanged();
              },
            ),
            if (entry.frequencyText != null || entry.timesPerDay != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Schedule note: ${entry.frequencyText ?? '${entry.timesPerDay}x/day'}'
                '${entry.durationDays != null ? ' • ${entry.durationDays} days' : ''}',
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: entry.instructionsController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Instructions (optional)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
