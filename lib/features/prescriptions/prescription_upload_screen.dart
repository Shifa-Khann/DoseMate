import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../providers/prescription_provider.dart';

/// Upload a prescription photo from camera or gallery with doctor/notes.
class PrescriptionUploadScreen extends StatefulWidget {
  const PrescriptionUploadScreen({super.key});

  @override
  State<PrescriptionUploadScreen> createState() =>
      _PrescriptionUploadScreenState();
}

class _PrescriptionUploadScreenState extends State<PrescriptionUploadScreen> {
  final _doctorNameController = TextEditingController();
  final _doctorDetailsController = TextEditingController();
  final _notesController = TextEditingController();
  DateTime? _prescriptionDate = AppDateUtils.dateOnly(DateTime.now());
  Uint8List? _imageBytes;

  @override
  void dispose() {
    _doctorNameController.dispose();
    _doctorDetailsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final bytes = await context.read<PrescriptionProvider>().pickImage(source);
    if (!mounted || bytes == null) return;
    setState(() => _imageBytes = bytes);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _prescriptionDate ?? DateTime.now(),
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _prescriptionDate = AppDateUtils.dateOnly(picked));
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please attach a prescription photo.')),
      );
      return;
    }

    final provider = context.read<PrescriptionProvider>();
    final created = await provider.createPrescription(
      imageBytes: _imageBytes!,
      prescriptionDate: _prescriptionDate,
      doctorName: _doctorNameController.text,
      doctorDetails: _doctorDetailsController.text,
      notes: _notesController.text,
    );
    if (!mounted) return;
    if (created != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Prescription saved.')));
      context.pop();
    } else if (provider.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(provider.error!.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PrescriptionProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Add prescription')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_imageBytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.controlRadius,
                        ),
                        child: Image.memory(
                          _imageBytes!,
                          height: 220,
                          fit: BoxFit.contain,
                        ),
                      )
                    else
                      Container(
                        height: 150,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.controlRadius,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Take a photo or choose from gallery',
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        OutlinedButton.icon(
                          onPressed: provider.isSaving
                              ? null
                              : () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Camera'),
                        ),
                        OutlinedButton.icon(
                          onPressed: provider.isSaving
                              ? null
                              : () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Gallery'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_outlined),
                title: const Text('Prescription date'),
                subtitle: Text(
                  _prescriptionDate == null
                      ? 'Not set'
                      : AppDateUtils.formatShortDate(_prescriptionDate!),
                ),
                trailing: _prescriptionDate == null
                    ? const Icon(Icons.calendar_today_outlined)
                    : IconButton(
                        tooltip: 'Clear date',
                        icon: const Icon(Icons.clear),
                        onPressed: () =>
                            setState(() => _prescriptionDate = null),
                      ),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _doctorNameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Doctor name (optional)',
                prefixIcon: Icon(Icons.medical_information_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _doctorDetailsController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Clinic or doctor details (optional)',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: provider.isSaving ? null : _save,
              child: provider.isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save prescription'),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
