import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/signed_image.dart';
import '../../providers/prescription_provider.dart';

/// Displays uploaded prescriptions with thumbnails, dates, and doctor info.
class PrescriptionsListScreen extends StatelessWidget {
  const PrescriptionsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PrescriptionProvider>();
    final items = provider.prescriptions;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prescriptions'),
        actions: [
          IconButton(
            tooltip: 'Scan prescription with AI',
            icon: const Icon(Icons.document_scanner_outlined),
            onPressed: () => context.push(AppRoutes.scanPrescription),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.uploadPrescription),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Add prescription'),
      ),
      body: Builder(
        builder: (context) {
          if (provider.isLoading && items.isEmpty) {
            return const LoadingView(message: 'Loading prescriptions...');
          }
          if (provider.error != null && items.isEmpty) {
            return ErrorView(
              message: provider.error!.message,
              onRetry: provider.loadAll,
            );
          }
          if (items.isEmpty) {
            return EmptyView(
              icon: Icons.description_outlined,
              title: 'No prescriptions yet',
              description:
                  'Save photos of your prescriptions so you can view them '
                  'anytime and add medicines from them.',
              actionLabel: 'Add prescription',
              onAction: () => context.push(AppRoutes.uploadPrescription),
            );
          }

          return RefreshIndicator(
            onRefresh: provider.loadAll,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                96,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = items[index];
                final title = (item.doctorName?.trim().isNotEmpty ?? false)
                    ? item.doctorName!
                    : 'Prescription';
                final dateText = item.prescriptionDate == null
                    ? 'Date not set'
                    : AppDateUtils.formatShortDate(item.prescriptionDate!);

                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () =>
                        context.push(AppRoutes.prescriptionDetail(item.id)),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          SignedImage(
                            signedUrl: provider.signedUrlFor(item.imagePath),
                            width: 64,
                            height: 64,
                            fallbackIcon: Icons.description_outlined,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.controlRadius,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: theme.textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                  dateText,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (item.notes != null &&
                                    item.notes!.trim().isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    item.notes!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
