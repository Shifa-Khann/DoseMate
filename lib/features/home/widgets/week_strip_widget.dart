import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

/// Interactive 7-day strip centered around today, letting the user tap any
/// day to jump to Calendar or highlight today.
class WeekStripWidget extends StatelessWidget {
  const WeekStripWidget({
    super.key,
    required this.today,
    required this.onTapCalendar,
  });

  final DateTime today;
  final VoidCallback onTapCalendar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = AppDateUtils.addDays(today, -3);
    final days = List.generate(7, (i) => AppDateUtils.addDays(start, i));

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final day in days)
              Expanded(
                child: _DayPill(
                  day: day,
                  isToday: AppDateUtils.daysBetween(today, day) == 0,
                  theme: theme,
                  onTap: onTapCalendar,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.day,
    required this.isToday,
    required this.theme,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dow = DateFormat('E').format(day);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
        decoration: BoxDecoration(
          color: isToday ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              dow,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isToday
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${day.day}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: isToday
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
