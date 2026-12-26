import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../models/dose_occurrence.dart';
import '../../providers/history_provider.dart';

/// Month and week calendar with day markers and per-day dose list on tap.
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
    // Include adjacent days visible in month grid.
    final start = AppDateUtils.addDays(firstOfMonth, -7);
    final end = AppDateUtils.addDays(lastOfMonth, 7);
    await context.read<HistoryProvider>().loadRange(
      startDate: start,
      endDate: end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = context.watch<HistoryProvider>();

    final firstOfMonth = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final lastOfMonth = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    final byDay = history.occurrencesByDay(
      startDate: AppDateUtils.addDays(firstOfMonth, -7),
      endDate: AppDateUtils.addDays(lastOfMonth, 7),
    );
    final selectedDoses =
        byDay[AppDateUtils.dateOnly(_selectedDay)] ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          TextButton(
            onPressed: () {
              final today = AppDateUtils.dateOnly(DateTime.now());
              setState(() {
                _focusedDay = today;
                _selectedDay = today;
              });
              _loadVisibleMonth();
            },
            child: const Text('Today'),
          ),
        ],
      ),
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
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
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
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    eventLoader: (day) =>
                        byDay[AppDateUtils.dateOnly(day)] ?? const [],
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = AppDateUtils.dateOnly(selectedDay);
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
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                      markerDecoration: BoxDecoration(
                        color: theme.colorScheme.tertiary,
                        shape: BoxShape.circle,
                      ),
                      markersMaxCount: 3,
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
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
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              occ.medicine.type.icon,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(occ.medicine.name),
                            subtitle: Text(
                              '${AppDateUtils.formatDisplayTime(occ.scheduledAt)} • ${occ.medicine.dosage}',
                            ),
                            trailing: StatusChip(
                              kind: switch (occ.status) {
                                DoseStatus.taken => StatusKind.taken,
                                DoseStatus.skipped => StatusKind.skipped,
                                DoseStatus.missed => StatusKind.missed,
                                DoseStatus.due => StatusKind.due,
                                DoseStatus.upcoming => StatusKind.upcoming,
                              },
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}
