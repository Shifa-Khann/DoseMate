import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/router/app_router.dart';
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

/// Medicine Calendar with curved teal adherence ring, colored status dots,
/// and selected day's doses below.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _format = CalendarFormat.month;
  DateTime _focusedDay = AppDateUtils.dateOnly(DateTime.now());
  DateTime _selectedDay = AppDateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadVisibleMonth());
  }

  Future<void> _loadVisibleMonth() async {
    if (!mounted) return;
    final firstOfMonth = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final lastOfMonth = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    final start = AppDateUtils.addDays(firstOfMonth, -7);
    final end = AppDateUtils.addDays(lastOfMonth, 7);
    await context.read<HistoryProvider>().loadRange(
      startDate: start,
      endDate: end,
    );
  }

  Color _dotColor(
    DoseStatus status,
    AppStatusColors colors,
    ColorScheme scheme,
  ) {
    return switch (status) {
      DoseStatus.taken => colors.success,
      DoseStatus.skipped => colors.warning,
      DoseStatus.missed => colors.danger,
      DoseStatus.due => scheme.primary,
      DoseStatus.upcoming => scheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final history = context.watch<HistoryProvider>();

    final firstOfMonth = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final lastOfMonth = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    final byDay = history.occurrencesByDay(
      startDate: AppDateUtils.addDays(firstOfMonth, -7),
      endDate: AppDateUtils.addDays(lastOfMonth, 7),
    );
    final monthOccurrences = history.occurrencesInRange(
      startDate: firstOfMonth,
      endDate: lastOfMonth,
    );
    final monthSummary = AdherenceSummary.fromOccurrences(monthOccurrences);
    final selectedDoses =
        byDay[AppDateUtils.dateOnly(_selectedDay)] ?? const [];

    return Scaffold(
      body: history.isLoading && byDay.isEmpty
          ? const LoadingView(message: 'Loading calendar...')
          : history.error != null && byDay.isEmpty
          ? ErrorView(
              message: history.error!.message,
              onRetry: _loadVisibleMonth,
            )
          : RefreshIndicator(
              onRefresh: _loadVisibleMonth,
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: [
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      MediaQuery.of(context).padding.top + AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.lg,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Medicine Calendar',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                final today = AppDateUtils.dateOnly(
                                  DateTime.now(),
                                );
                                setState(() {
                                  _focusedDay = today;
                                  _selectedDay = today;
                                });
                                _loadVisibleMonth();
                              },
                              child: const Text('Today'),
                            ),
                            IconButton(
                              tooltip: 'Reports',
                              icon: const Icon(
                                Icons.bar_chart_outlined,
                                color: Colors.white,
                              ),
                              onPressed: () => context.push(AppRoutes.reports),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          width: 112,
                          height: 112,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.card(context),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 92,
                                height: 92,
                                child: CircularProgressIndicator(
                                  value: monthSummary.adherenceRatio ?? 0,
                                  strokeWidth: 9,
                                  strokeCap: StrokeCap.round,
                                  color: AppColors.primary,
                                  backgroundColor: AppColors.primaryTint,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    monthSummary.adherenceLabel,
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Text(
                                    'Adherence',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        children: [
                          TableCalendar<DoseOccurrence>(
                            firstDay: DateTime(2020, 1, 1),
                            lastDay: DateTime(2100, 12, 31),
                            focusedDay: _focusedDay,
                            calendarFormat: _format,
                            availableCalendarFormats: const {
                              CalendarFormat.month: 'Month',
                              CalendarFormat.week: 'Week',
                            },
                            selectedDayPredicate: (day) =>
                                isSameDay(_selectedDay, day),
                            eventLoader: (day) =>
                                byDay[AppDateUtils.dateOnly(day)] ?? const [],
                            onDaySelected: (selectedDay, focusedDay) {
                              setState(() {
                                _selectedDay = AppDateUtils.dateOnly(
                                  selectedDay,
                                );
                                _focusedDay = focusedDay;
                              });
                            },
                            onFormatChanged: (format) {
                              setState(() => _format = format);
                            },
                            onPageChanged: (focusedDay) {
                              _focusedDay = focusedDay;
                              _loadVisibleMonth();
                            },
                            calendarBuilders: CalendarBuilders<DoseOccurrence>(
                              markerBuilder: (context, day, events) {
                                if (events.isEmpty) return null;
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (final occ in events.take(4))
                                      Container(
                                        width: 6,
                                        height: 6,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _dotColor(
                                            occ.status,
                                            colors,
                                            scheme,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            calendarStyle: CalendarStyle(
                              todayDecoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              todayTextStyle: TextStyle(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                              selectedDecoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const Divider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            child: Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: AppSpacing.xs,
                              alignment: WrapAlignment.center,
                              children: [
                                _LegendDot(
                                  color: colors.success,
                                  label: 'Taken',
                                ),
                                _LegendDot(
                                  color: colors.warning,
                                  label: 'Skipped',
                                ),
                                _LegendDot(
                                  color: colors.danger,
                                  label: 'Missed',
                                ),
                                _LegendDot(
                                  color: scheme.primary,
                                  label: 'Upcoming',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Text(
                      AppDateUtils.formatDisplayDate(_selectedDay),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  if (selectedDoses.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: EmptyView(
                        icon: Icons.event_available_outlined,
                        title: 'No doses on this day',
                      ),
                    )
                  else
                    for (final occ in selectedDoses)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.sm,
                        ),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  occ.medicine.type.icon,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm + 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      occ.medicine.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    Text(
                                      '${AppDateUtils.formatDisplayTime(occ.scheduledAt)} • ${occ.medicine.dosage}',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontSize: 14,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusChip(
                                kind: switch (occ.status) {
                                  DoseStatus.taken => StatusKind.taken,
                                  DoseStatus.skipped => StatusKind.skipped,
                                  DoseStatus.missed => StatusKind.missed,
                                  DoseStatus.due => StatusKind.due,
                                  DoseStatus.upcoming => StatusKind.upcoming,
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
