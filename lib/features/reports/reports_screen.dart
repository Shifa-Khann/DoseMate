import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/app_components.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../models/adherence_summary.dart';
import '../../models/dose_occurrence.dart';
import '../../providers/history_provider.dart';
import '../ai/weekly_summary_sheet.dart';
import 'widgets/adherence_charts.dart';

enum _ReportPeriod { week, month, day }

/// Reports screen with Week/Month/Day toggle, Taken/Skipped/Missed bars,
/// stacked per-medicine bar chart, and upcoming doses with countdown.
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
    final days = switch (_period) {
      _ReportPeriod.week => 6,
      _ReportPeriod.month => 29,
      _ReportPeriod.day => 0,
    };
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

  String _countdownLabel(DateTime scheduledAt, DateTime now) {
    final diff = scheduledAt.difference(now);
    if (diff.isNegative) return 'Due';
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final history = context.watch<HistoryProvider>();
    final now = DateTime.now();
    final r = _range();
    final occurrences = history.occurrencesInRange(
      startDate: r.start,
      endDate: r.end,
      now: now,
    );
    final summary = AdherenceSummary.fromOccurrences(occurrences);
    final series = history.dailySeries(
      startDate: r.start,
      endDate: r.end,
      now: now,
    );
    final breakdown = history.medicineBreakdown(occurrences);
    final missedOrSkipped = occurrences
        .where(
          (o) =>
              o.status == DoseStatus.missed || o.status == DoseStatus.skipped,
        )
        .toList()
        .reversed
        .toList();
    final upcomingToday = occurrences
        .where(
          (o) => o.status == DoseStatus.upcoming || o.status == DoseStatus.due,
        )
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
                      label: Text('Week'),
                    ),
                    ButtonSegment(
                      value: _ReportPeriod.month,
                      label: Text('Month'),
                    ),
                    ButtonSegment(value: _ReportPeriod.day, label: Text('Day')),
                  ],
                  selected: {_period},
                  onSelectionChanged: (selection) {
                    setState(() => _period = selection.first);
                    _load();
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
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
                                        scheme.surfaceContainerHighest,
                                  ),
                                ),
                                Text(
                                  summary.adherenceLabel,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: scheme.primary,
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
                                  '${summary.countable} countable dose(s)',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _ComplianceBar(
                        label: '${summary.taken} Taken',
                        color: colors.success,
                        fraction: summary.countable == 0
                            ? 0
                            : summary.taken / summary.countable,
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      _ComplianceBar(
                        label: '${summary.skipped} Skipped',
                        color: colors.warning,
                        fraction: summary.countable == 0
                            ? 0
                            : summary.skipped / summary.countable,
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      _ComplianceBar(
                        label: '${summary.missed} Missed',
                        color: colors.danger,
                        fraction: summary.countable == 0
                            ? 0
                            : summary.missed / summary.countable,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (upcomingToday.isNotEmpty) ...[
                  Text('Upcoming doses', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  for (final occ in upcomingToday.take(5)) ...[
                    AppCard(
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.primary,
                                width: 3,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _countdownLabel(occ.scheduledAt, now),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppDateUtils.formatDisplayTime(
                                    occ.scheduledAt,
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  occ.medicine.name,
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(occ.medicine.dosage),
                              ],
                            ),
                          ),
                          StatusChip(
                            kind: occ.status == DoseStatus.due
                                ? StatusKind.due
                                : StatusKind.upcoming,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const SizedBox(height: AppSpacing.md),
                ],
                if (occurrences.isEmpty)
                  const EmptyView(
                    icon: Icons.bar_chart_outlined,
                    title: 'No dose data in this period',
                    description:
                        'Once your scheduled doses begin, adherence charts and '
                        'per-medicine breakdowns will appear here.',
                  )
                else ...[
                  AdherenceCharts(series: series, breakdown: breakdown),
                  const SizedBox(height: AppSpacing.lg),
                  Text('By medicine', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  for (final item in breakdown) ...[
                    AppCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.medicine.name),
                        subtitle: Text(
                          '${item.summary.taken} taken, '
                          '${item.summary.missed} missed, '
                          '${item.summary.skipped} skipped',
                        ),
                        trailing: Text(
                          item.summary.adherenceLabel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.primary,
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
                    const AppCard(
                      child: Text('No missed or skipped doses in this period.'),
                    )
                  else
                    for (final occ in missedOrSkipped.take(25)) ...[
                      AppCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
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

class _ComplianceBar extends StatelessWidget {
  const _ComplianceBar({
    required this.label,
    required this.color,
    required this.fraction,
  });

  final String label;
  final Color color;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              Container(height: 28, color: color.withValues(alpha: 0.16)),
              FractionallySizedBox(
                widthFactor: fraction.clamp(0.0, 1.0),
                child: Container(height: 28, color: color),
              ),
              Container(
                height: 28,
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fraction > 0.45 ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
