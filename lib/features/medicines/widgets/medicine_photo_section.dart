import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/signed_image.dart';

/// Photo picker preview section for the Add/Edit Medicine form.
class MedicinePhotoSection extends StatelessWidget {
  const MedicinePhotoSection({
    super.key,
    required this.newImageBytes,
    required this.existingSignedUrl,
    required this.removedExisting,
    required this.isSaving,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? newImageBytes;
  final String? existingSignedUrl;
  final bool removedExisting;
  final bool isSaving;
  final ValueChanged<ImageSource> onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        newImageBytes != null ||
        (!removedExisting &&
            existingSignedUrl != null &&
            existingSignedUrl!.isNotEmpty);

    Widget preview;
    if (newImageBytes != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
        child: Image.memory(
          newImageBytes!,
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      );
    } else if (!removedExisting && existingSignedUrl != null) {
      preview = SignedImage(
        signedUrl: existingSignedUrl,
        height: 160,
        width: double.infinity,
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      );
    } else {
      preview = Container(
        height: 100,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
        ),
        alignment: Alignment.center,
        child: const Text('No photo attached (optional)'),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Medicine photo (optional)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            preview,
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: isSaving ? null : () => onPick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Camera'),
                ),
                OutlinedButton.icon(
                  onPressed: isSaving
                      ? null
                      : () => onPick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
                if (hasImage)
                  TextButton.icon(
                    onPressed: isSaving ? null : onRemove,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
