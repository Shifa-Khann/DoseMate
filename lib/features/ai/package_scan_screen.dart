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
import '../../models/scan_result.dart';
import '../../providers/ai_provider.dart';
import '../../services/storage_service.dart';
import 'ai_consent_screen.dart';

/// Reads printed text from a medicine box or blister strip.
///
/// Refuses loose pills or unreadable images and asks the user to verify
/// printed text against the physical package before adding a medicine.
class PackageScanScreen extends StatefulWidget {
  const PackageScanScreen({super.key});

  @override
  State<PackageScanScreen> createState() => _PackageScanScreenState();
}

class _PackageScanScreenState extends State<PackageScanScreen> {
  Uint8List? _imageBytes;

  Future<void> _pickAndRecognize(ImageSource source) async {
    final storage = context.read<StorageService>();
    final bytes = await storage.pickAndCompressImage(
      source: source,
      bucket: StorageBucket.medicineImages,
    );
    if (!mounted || bytes == null) return;
    setState(() => _imageBytes = bytes);
    await context.read<AiProvider>().recognizePackage(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();

    if (!ai.hasConsented) {
      return Scaffold(
        appBar: AppBar(title: const Text('Read medicine package')),
        body: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    final result = ai.packageResult;

    return Scaffold(
      appBar: AppBar(title: const Text('Read medicine package')),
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
                    'Take a clear photo of the printed label on a medicine box or strip. Loose pills cannot be identified.',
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
                            : () => _pickAndRecognize(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed: ai.isBusy
                            ? null
                            : () => _pickAndRecognize(ImageSource.gallery),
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
                height: 180,
                child: Image.memory(_imageBytes!, fit: BoxFit.contain),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (ai.isBusy)
            const LoadingView(message: 'Reading package label...')
          else if (ai.error != null)
            ErrorView(message: ai.error!.message)
          else if (result != null)
            if (!result.readable || result.isLoosePills)
              Card(
                color: colors.warningContainer,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: colors.warning),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          result.refusalReason ?? 'Could not read printed text. Please ask a pharmacist.',
                          style: TextStyle(color: colors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Compare this carefully with the physical package:',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (result.name != null) Text('Name: ${result.name}'),
                      if (result.brand != null) Text('Brand: ${result.brand}'),
                      if (result.strength != null)
                        Text('Strength: ${result.strength}'),
                      if (result.form != null)
                        Text('Form: ${result.form!.label}'),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () {
                          final prefill = ScannedMedicineItem(
                            name: result.name ?? result.brand,
                            dosage: result.strength,
                            type: result.form,
                          );
                          context.push(
                            AppRoutes.addMedicine,
                            extra: {'prefill': prefill},
                          );
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Review & add medicine'),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: AppSpacing.md),
          const AiDisclaimer(),
        ],
      ),
    );
  }
}
