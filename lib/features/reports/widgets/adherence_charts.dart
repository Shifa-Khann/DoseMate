import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../providers/history_provider.dart';

/// Stacked bar chart per medicine and adherence trend line built with `fl_chart`.
class AdherenceCharts extends StatelessWidget {
  const AdherenceCharts({
    super.key,
    required this.series,
    required this.breakdown,
  });

  final List<DailyAdherencePoint> series;
  final List<MedicineAdherenceBreakdown> breakdown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;

    final trendSpots = <FlSpot>[];
    for (var i = 0; i < series.length; i++) {
      final percent = series[i].summary.adherencePercent;
      if (percent != null) {
        trendSpots.add(FlSpot(i.toDouble(), percent.toDouble()));
      }
    }

    final maxMedTotal = breakdown.fold<int>(
      1,
      (prev, item) => item.summary.total > prev ? item.summary.total : prev,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (breakdown.isNotEmpty) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'By medicine (Taken / Skipped / Missed)',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 210,
                  child: BarChart(
                    BarChartData(
                      maxY: (maxMedTotal + 1).toDouble(),
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            interval: 1,
                            getTitlesWidget: (value, meta) => Text(
                              value.toInt().toString(),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= breakdown.length) {
                                return const SizedBox.shrink();
                              }
                              final name = breakdown[idx].medicine.name;
                              final label = name.length > 9
                                  ? '${name.substring(0, 8)}…'
                                  : name;
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  label,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < breakdown.length; i++)
                          _stackedGroup(i, breakdown[i], colors),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Adherence trend (%)', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              if (trendSpots.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(child: Text('No data yet for trend line.')),
                )
              else
                SizedBox(
                  height: 185,
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 100,
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 36,
                            interval: 25,
                            getTitlesWidget: (value, meta) => Text(
                              '${value.toInt()}%',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= series.length) {
                                return const SizedBox.shrink();
                              }
                              final step = series.length > 10 ? 5 : 1;
                              if (idx % step != 0 && idx != series.length - 1) {
                                return const SizedBox.shrink();
                              }
                              final d = series[idx].date;
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${d.day}/${d.month}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: trendSpots,
                          isCurved: true,
                          preventCurveOverShooting: true,
                          color: theme.colorScheme.primary,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  BarChartGroupData _stackedGroup(
    int x,
    MedicineAdherenceBreakdown item,
    AppStatusColors colors,
  ) {
    final taken = item.summary.taken.toDouble();
    final skipped = item.summary.skipped.toDouble();
    final missed = item.summary.missed.toDouble();
    final total = taken + skipped + missed;

    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: total,
          width: 22,
          borderRadius: BorderRadius.circular(4),
          rodStackItems: [
            BarChartRodStackItem(0, taken, colors.success),
            BarChartRodStackItem(taken, taken + skipped, colors.warning),
            BarChartRodStackItem(taken + skipped, total, colors.danger),
          ],
        ),
      ],
    );
  }
}
