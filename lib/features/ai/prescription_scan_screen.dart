import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/app_components.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/medicine.dart';
import '../../models/scan_result.dart';
import '../../providers/ai_provider.dart';
import '../../providers/prescription_provider.dart';
import '../../services/storage_service.dart';
import 'ai_consent_screen.dart';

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

/// Prescription scanner with Gallery / Camera / Past RX tiles, clarity tip,
/// expandable guide, Continue button, and editable medicine review.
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

  Future<void> _pickImage(ImageSource source) async {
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
  }

  Future<void> _scanCurrentImage() async {
    final bytes = _imageBytes;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose a prescription photo first.'),
        ),
      );
      return;
    }

    final result = await context.read<AiProvider>().scanPrescription(bytes);
    if (!mounted || result == null) return;

    setState(() {
      for (final e in _entries) {
        e.dispose();
      }
      _entries.clear();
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
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();
    final pastCount = context
        .watch<PrescriptionProvider>()
        .prescriptions
        .length;

    if (!ai.hasConsented) {
      return Scaffold(
        appBar: AppBar(title: const Text('Upload Prescription')),
        body: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Upload Prescription')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(
              'Please upload image of valid prescription from your doctor.',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _SourceTile(
                    icon: Icons.photo_library_outlined,
                    label: 'Gallery',
                    color: scheme.primary,
                    onTap: ai.isBusy
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SourceTile(
                    icon: Icons.camera_alt_outlined,
                    label: 'Camera',
                    color: colors.warning,
                    onTap: ai.isBusy
                        ? null
                        : () => _pickImage(ImageSource.camera),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SourceTile(
                    icon: Icons.description_outlined,
                    label: 'Past RX ($pastCount)',
                    color: colors.info,
                    onTap: () => context.push(AppRoutes.prescriptions),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Note: Always upload a clear photo of your prescription for better results.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: const ExpansionTile(
                leading: Icon(Icons.info_outline),
                title: Text('Prescription Guide'),
                childrenPadding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                children: [
                  Text(
                    '• Place the paper flat in bright, even light.\n'
                    '• Include the medicine names, strengths, and doctor\'s signature.\n'
                    '• Unreadable fields will remain empty for you to verify.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: const ExpansionTile(
                leading: Icon(Icons.help_outline),
                title: Text('Why upload a prescription'),
                childrenPadding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                children: [
                  Text(
                    'DoseMate pre-fills medicine names, dosages, and instructions for your review so you spend less time typing.',
                  ),
                ],
              ),
            ),
            if (_imageBytes != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xs),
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
            AppPrimaryButton(
              label: 'Continue',
              isBusy: ai.isBusy,
              onPressed: _imageBytes == null ? null : _scanCurrentImage,
            ),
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
                  color: scheme.onSurfaceVariant,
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
              AppPrimaryButton(
                label: 'Confirm selected',
                icon: Icons.check,
                onPressed: _confirmAndAdd,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            const AiDisclaimer(),
          ],
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
            textAlign: TextAlign.center,
          ),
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

    return AppCard(
      borderColor: hasUnclear ? colors.warning : null,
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
    );
  }
}
