import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../models/adherence_summary.dart';
import '../../models/dose_occurrence.dart';
import '../../providers/history_provider.dart';
import '../ai/weekly_summary_sheet.dart';
import 'widgets/adherence_charts.dart';

enum _ReportPeriod { week, month }

/// Weekly and monthly adherence reports with charts, breakdown, and missed
/// or skipped dose lists.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  _ReportPeriod _period = _ReportPeriod.week;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  ({DateTime start, DateTime end}) _range() {
    final today = AppDateUtils.dateOnly(DateTime.now());
    final days = _period == _ReportPeriod.week ? 6 : 29;
    return (start: AppDateUtils.addDays(today, -days), end: today);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final r = _range();
    await context.read<HistoryProvider>().loadRange(
      startDate: r.start,
      endDate: r.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = context.watch<HistoryProvider>();
    final r = _range();
    final occurrences = history.occurrencesInRange(
      startDate: r.start,
      endDate: r.end,
    );
    final summary = AdherenceSummary.fromOccurrences(occurrences);
    final series = history.dailySeries(startDate: r.start, endDate: r.end);
    final breakdown = history.medicineBreakdown(occurrences);
    final missedOrSkipped = occurrences
        .where(
          (o) =>
              o.status == DoseStatus.missed || o.status == DoseStatus.skipped,
        )
        .toList()
        .reversed
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          TextButton.icon(
            onPressed: () => showWeeklySummarySheet(context),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('AI Summary'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (history.isLoading && occurrences.isEmpty) {
            return const LoadingView(message: 'Loading adherence report...');
          }
          if (history.error != null && occurrences.isEmpty) {
            return ErrorView(message: history.error!.message, onRetry: _load);
          }

          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                SegmentedButton<_ReportPeriod>(
                  segments: const [
                    ButtonSegment(
                      value: _ReportPeriod.week,
                      label: Text('Last 7 days'),
                    ),
                    ButtonSegment(
                      value: _ReportPeriod.month,
                      label: Text('Last 30 days'),
                    ),
                  ],
                  selected: {_period},
                  onSelectionChanged: (selection) {
                    setState(() => _period = selection.first);
                    _load();
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          height: 72,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 72,
                                height: 72,
                                child: CircularProgressIndicator(
                                  value: summary.adherenceRatio ?? 0,
                                  strokeWidth: 7,
                                  strokeCap: StrokeCap.round,
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                              Text(
                                summary.adherenceLabel,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Overall adherence',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${summary.taken} taken • ${summary.missed} missed • ${summary.skipped} skipped',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (occurrences.isEmpty)
                  const EmptyView(
                    icon: Icons.bar_chart_outlined,
                    title: 'No dose data in this period',
                    description:
                        'Once your scheduled doses begin, adherence charts and '
                        'per-medicine breakdowns will appear here.',
                  )
                else ...[
                  AdherenceCharts(series: series),
                  const SizedBox(height: AppSpacing.lg),
                  Text('By medicine', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  for (final item in breakdown) ...[
                    Card(
                      child: ListTile(
                        title: Text(item.medicine.name),
                        subtitle: Text(
                          '${item.summary.taken} taken, '
                          '${item.summary.missed} missed, '
                          '${item.summary.skipped} skipped',
                        ),
                        trailing: Text(
                          item.summary.adherenceLabel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text('Missed & skipped', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  if (missedOrSkipped.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          'No missed or skipped doses in this period.',
                        ),
                      ),
                    )
                  else
                    for (final occ in missedOrSkipped.take(25)) ...[
                      Card(
                        child: ListTile(
                          title: Text(occ.medicine.name),
                          subtitle: Text(
                            '${AppDateUtils.formatShortDate(occ.scheduledDate)} • '
                            '${AppDateUtils.formatDisplayTime(occ.scheduledAt)}',
                          ),
                          trailing: StatusChip(
                            kind: occ.status == DoseStatus.missed
                                ? StatusKind.missed
                                : StatusKind.skipped,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
