import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/interaction_result.dart';
import '../../models/medicine.dart';
import '../../providers/ai_provider.dart';
import '../../providers/medicine_provider.dart';
import 'ai_consent_screen.dart';

/// Checks openFDA drug labels (with RxNav ingredient normalization) for
/// mentions between two or more selected medicines.
class InteractionsScreen extends StatefulWidget {
  const InteractionsScreen({super.key});

  @override
  State<InteractionsScreen> createState() => _InteractionsScreenState();
}

class _InteractionsScreenState extends State<InteractionsScreen> {
  final Set<String> _selectedIds = {};

  Future<void> _runCheck(List<Medicine> activeMeds) async {
    final selected = activeMeds
        .where((m) => _selectedIds.contains(m.id))
        .toList();
    if (selected.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least 2 medicines to check.')),
      );
      return;
    }
    await context.read<AiProvider>().checkInteractions(selected);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();
    final activeMeds = context
        .watch<MedicineProvider>()
        .medicines
        .where((m) => !m.isArchived)
        .toList();

    if (!ai.hasConsented) {
      return Scaffold(
        appBar: AppBar(title: const Text('Interaction checker')),
        body: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    final result = ai.interactionResult;

    return Scaffold(
      appBar: AppBar(title: const Text('Interaction checker')),
      body: activeMeds.length < 2
          ? const EmptyView(
              icon: Icons.compare_arrows,
              title: 'Add at least 2 medicines',
              description: 'Add two or more active medicines to search their drug labels for interactions.',
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  'Select medicines to check',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Searches official openFDA drug labels. Adding generic names to your medicines improves matching.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Column(
                    children: [
                      for (final med in activeMeds)
                        CheckboxListTile(
                          value: _selectedIds.contains(med.id),
                          onChanged: ai.isBusy
                              ? null
                              : (checked) => setState(() {
                                  if (checked == true) {
                                    _selectedIds.add(med.id);
                                  } else {
                                    _selectedIds.remove(med.id);
                                  }
                                }),
                          title: Text(med.name),
                          subtitle: Text(
                            med.genericName?.isNotEmpty == true
                                ? '${med.dosage} • ${med.genericName}'
                                : med.dosage,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: ai.isBusy ? null : () => _runCheck(activeMeds),
                  icon: const Icon(Icons.search),
                  label: const Text('Check drug labels'),
                ),
                const SizedBox(height: AppSpacing.md),
                if (ai.isBusy)
                  const LoadingView(message: 'Searching drug labels...')
                else if (ai.error != null)
                  ErrorView(message: ai.error!.message)
                else if (result != null)
                  _InteractionResultCard(
                    result: result,
                    colors: colors,
                    onOpenSource: _openUrl,
                  ),
                const SizedBox(height: AppSpacing.md),
                const AiDisclaimer(),
              ],
            ),
    );
  }
}

class _InteractionResultCard extends StatelessWidget {
  const _InteractionResultCard({
    required this.result,
    required this.colors,
    required this.onOpenSource,
  });

  final InteractionResult result;
  final AppStatusColors colors;
  final ValueChanged<String> onOpenSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: result.found ? colors.warningContainer : colors.infoContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.message,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: result.found ? colors.warning : colors.info,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  result.databaseNote,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    color: result.found ? colors.warning : colors.info,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (result.explanation != null) ...[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Plain-language summary of label text',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(result.explanation!),
                ],
              ),
            ),
          ),
        ],
        for (final match in result.matches) ...[
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${match.sourceMedicine} label mentions ${match.targetMedicine}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(match.excerpt),
                  if (match.sourceUrl.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ActionChip(
                      avatar: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('View FDA / DailyMed label'),
                      onPressed: () => onOpenSource(match.sourceUrl),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
