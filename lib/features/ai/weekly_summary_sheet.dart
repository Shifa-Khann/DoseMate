import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/adherence_summary.dart';
import '../../providers/ai_provider.dart';
import '../../providers/history_provider.dart';
import 'ai_consent_screen.dart';

/// Opens the Weekly AI Summary sheet using DoseCalculator stats (Gemini never
/// calculates numbers).
Future<void> showWeeklySummarySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const _WeeklySummarySheet(),
  );
}

class _WeeklySummarySheet extends StatefulWidget {
  const _WeeklySummarySheet();

  @override
  State<_WeeklySummarySheet> createState() => _WeeklySummarySheetState();
}

class _WeeklySummarySheetState extends State<_WeeklySummarySheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
  }

  Future<void> _generate() async {
    if (!mounted) return;
    final ai = context.read<AiProvider>();
    if (!ai.hasConsented) return;

    final history = context.read<HistoryProvider>();
    final today = AppDateUtils.dateOnly(DateTime.now());
    final thisWeekStart = AppDateUtils.addDays(today, -6);
    final prevWeekStart = AppDateUtils.addDays(today, -13);
    final prevWeekEnd = AppDateUtils.addDays(today, -7);

    await history.loadRange(startDate: prevWeekStart, endDate: today);
    if (!mounted) return;

    final thisWeek = history.occurrencesInRange(
      startDate: thisWeekStart,
      endDate: today,
    );
    final prevWeek = history.occurrencesInRange(
      startDate: prevWeekStart,
      endDate: prevWeekEnd,
    );

    final summary = AdherenceSummary.fromOccurrences(thisWeek);
    final prevSummary = AdherenceSummary.fromOccurrences(prevWeek);
    final medNames = thisWeek.map((o) => o.medicine.name).toSet().toList();

    await ai.generateWeeklySummary(
      taken: summary.taken,
      skipped: summary.skipped,
      missed: summary.missed,
      adherencePercent: summary.adherencePercent,
      previousAdherencePercent: prevSummary.adherencePercent,
      medicines: medNames,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ai = context.watch<AiProvider>();

    if (!ai.hasConsented) {
      return SizedBox(
        height: 460,
        child: AiConsentView(
          onAccept: () async {
            await ai.acceptConsent();
            if (mounted) await _generate();
          },
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Weekly AI Summary', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            if (ai.isBusy)
              const LoadingView(message: 'Writing weekly summary...')
            else if (ai.error != null)
              ErrorView(message: ai.error!.message, onRetry: _generate)
            else if (ai.weeklySummary != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    ai.weeklySummary!,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: ai.weeklySummary!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Summary copied.')),
                  );
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy'),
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
