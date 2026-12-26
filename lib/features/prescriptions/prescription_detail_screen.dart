import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/signed_image.dart';
import '../../models/prescription.dart';
import '../../providers/prescription_provider.dart';

/// Zoomable prescription viewer with metadata, delete, and "Add medicine" flow.
class PrescriptionDetailScreen extends StatelessWidget {
  const PrescriptionDetailScreen({super.key, required this.prescriptionId});

  final String prescriptionId;

  Future<void> _confirmDelete(
    BuildContext context,
    Prescription prescription,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete prescription?',
      message:
          'This will permanently delete the prescription record and its photo.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final ok = await context.read<PrescriptionProvider>().deletePrescription(
      prescription,
    );
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Prescription deleted.')));
      context.pop();
    } else {
      final err = context.read<PrescriptionProvider>().error;
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PrescriptionProvider>();
    final prescription = provider.findById(prescriptionId);

    if (prescription == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Prescription')),
        body: ErrorView(
          title: 'Prescription not found',
          message: 'This prescription may have been deleted.',
          retryLabel: 'Back',
          onRetry: () => context.pop(),
        ),
      );
    }

    final signedUrl = provider.signedUrlFor(prescription.imagePath);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prescription'),
        actions: [
          IconButton(
            tooltip: 'Delete prescription',
            icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            onPressed: provider.isSaving
                ? null
                : () => _confirmDelete(context, prescription),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 320,
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: SignedImage(
                      signedUrl: signedUrl,
                      fit: BoxFit.contain,
                      fallbackIcon: Icons.description_outlined,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Text(
                    'Pinch or double-tap to zoom',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => context.push(
              AppRoutes.addMedicine,
              extra: {
                'prescriptionId': prescription.id,
                'prescriptionImageUrl': signedUrl,
              },
            ),
            icon: const Icon(Icons.add),
            label: const Text('Add medicine from this prescription'),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    label: 'Date',
                    value: prescription.prescriptionDate == null
                        ? 'Not set'
                        : AppDateUtils.formatShortDate(
                            prescription.prescriptionDate!,
                          ),
                  ),
                  if (prescription.doctorName != null &&
                      prescription.doctorName!.isNotEmpty)
                    _InfoRow(label: 'Doctor', value: prescription.doctorName!),
                  if (prescription.doctorDetails != null &&
                      prescription.doctorDetails!.isNotEmpty)
                    _InfoRow(
                      label: 'Clinic / details',
                      value: prescription.doctorDetails!,
                    ),
                  if (prescription.notes != null &&
                      prescription.notes!.isNotEmpty)
                    _InfoRow(label: 'Notes', value: prescription.notes!),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
