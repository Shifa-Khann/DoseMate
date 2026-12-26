import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/medicine.dart';
import '../../../models/reminder.dart';
import '../../ai/schedule_suggestion_sheet.dart';

/// Editable list of reminder times with frequency and dose quantity controls.
///
/// Prevents duplicate reminder times and enforces valid weekly/interval values.
class ScheduleEditorWidget extends StatelessWidget {
  const ScheduleEditorWidget({
    super.key,
    required this.drafts,
    required this.medicineType,
    required this.onChanged,
    this.instructions,
  });

  final List<ReminderDraft> drafts;
  final MedicineType medicineType;
  final ValueChanged<List<ReminderDraft>> onChanged;
  final String? instructions;

  static const _dayLabels = [
    (1, 'Mon'),
    (2, 'Tue'),
    (3, 'Wed'),
    (4, 'Thu'),
    (5, 'Fri'),
    (6, 'Sat'),
    (7, 'Sun'),
  ];

  Future<void> _addTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null || !context.mounted) return;

    final timeStr = _formatTime(picked);
    if (drafts.any((d) => d.reminderTime == timeStr)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'A reminder for ${AppDateUtils.formatTimeString(timeStr)} already exists.',
          ),
        ),
      );
      return;
    }

    final template = drafts.isNotEmpty ? drafts.last : null;
    final next = [
      ...drafts,
      ReminderDraft(
        reminderTime: timeStr,
        frequency: template?.frequency ?? ReminderFrequency.daily,
        daysOfWeek: template?.daysOfWeek ?? const [],
        intervalDays: template?.intervalDays,
        doseQuantity: template?.doseQuantity ?? 1,
      ),
    ]..sort((a, b) => a.reminderTime.compareTo(b.reminderTime));

    onChanged(next);
  }

  Future<void> _editTime(BuildContext context, int index) async {
    final current = drafts[index];
    final parts = current.reminderTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !context.mounted) return;

    final timeStr = _formatTime(picked);
    final duplicate = drafts.asMap().entries.any(
      (entry) => entry.key != index && entry.value.reminderTime == timeStr,
    );
    if (duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'A reminder for ${AppDateUtils.formatTimeString(timeStr)} already exists.',
          ),
        ),
      );
      return;
    }

    final next = [...drafts];
    next[index] = current.copyWith(reminderTime: timeStr);
    next.sort((a, b) => a.reminderTime.compareTo(b.reminderTime));
    onChanged(next);
  }

  void _updateItem(int index, ReminderDraft updated) {
    final next = [...drafts];
    next[index] = updated;
    onChanged(next);
  }

  void _removeItem(int index) {
    final next = [...drafts]..removeAt(index);
    onChanged(next);
  }

  Future<void> _suggestTimes(BuildContext context) async {
    if (drafts.isEmpty) return;
    final frequency = drafts.first.frequency.dbValue;
    final suggested = await showScheduleSuggestionSheet(
      context,
      frequency: frequency,
      doseCount: drafts.length,
      instructions: instructions,
    );
    if (suggested == null || suggested.length != drafts.length) return;
    final next = <ReminderDraft>[];
    for (var i = 0; i < drafts.length; i++) {
      next.add(drafts[i].copyWith(reminderTime: suggested[i]));
    }
    next.sort((a, b) => a.reminderTime.compareTo(b.reminderTime));
    onChanged(next);
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Reminder schedule',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (drafts.isNotEmpty)
              IconButton(
                tooltip: 'Suggest times with AI',
                icon: const Icon(Icons.auto_awesome_outlined),
                onPressed: () => _suggestTimes(context),
              ),
            OutlinedButton.icon(
              onPressed: () => _addTime(context),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Add time'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (drafts.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'No reminder times added yet. Tap "Add time" to schedule doses.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        for (var i = 0; i < drafts.length; i++) ...[
          _ScheduleItemCard(
            draft: drafts[i],
            stockUnit: medicineType.stockUnit,
            onPickTime: () => _editTime(context, i),
            onUpdate: (updated) => _updateItem(i, updated),
            onRemove: () => _removeItem(i),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _ScheduleItemCard extends StatelessWidget {
  const _ScheduleItemCard({
    required this.draft,
    required this.stockUnit,
    required this.onPickTime,
    required this.onUpdate,
    required this.onRemove,
  });

  final ReminderDraft draft;
  final String stockUnit;
  final VoidCallback onPickTime;
  final ValueChanged<ReminderDraft> onUpdate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                    onTap: onPickTime,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                        horizontal: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.alarm, color: theme.colorScheme.primary),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            AppDateUtils.formatTimeString(draft.reminderTime),
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove reminder time',
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<ReminderFrequency>(
              initialValue: draft.frequency,
              decoration: const InputDecoration(labelText: 'Frequency'),
              items: ReminderFrequency.values
                  .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                onUpdate(
                  draft.copyWith(
                    frequency: value,
                    daysOfWeek:
                        value == ReminderFrequency.weekly &&
                            draft.daysOfWeek.isEmpty
                        ? const [1, 2, 3, 4, 5]
                        : draft.daysOfWeek,
                    intervalDays: value == ReminderFrequency.interval
                        ? (draft.intervalDays ?? 2)
                        : null,
                    clearIntervalDays: value != ReminderFrequency.interval,
                  ),
                );
              },
            ),
            if (draft.frequency == ReminderFrequency.weekly) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final (day, label) in ScheduleEditorWidget._dayLabels)
                    FilterChip(
                      label: Text(label),
                      selected: draft.daysOfWeek.contains(day),
                      onSelected: (selected) {
                        final next = [...draft.daysOfWeek];
                        if (selected) {
                          if (!next.contains(day)) next.add(day);
                        } else if (next.length > 1) {
                          next.remove(day);
                        }
                        next.sort();
                        onUpdate(draft.copyWith(daysOfWeek: next));
                      },
                    ),
                ],
              ),
            ],
            if (draft.frequency == ReminderFrequency.interval) ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                initialValue: '${draft.intervalDays ?? 2}',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Repeat every (days)',
                  helperText: 'Enter a number from 2 to 365',
                ),
                onChanged: (value) {
                  final parsed = int.tryParse(value.trim());
                  if (parsed != null && parsed >= 2 && parsed <= 365) {
                    onUpdate(draft.copyWith(intervalDays: parsed));
                  }
                },
                validator: (value) {
                  if (draft.frequency != ReminderFrequency.interval) {
                    return null;
                  }
                  final parsed = int.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed < 2 || parsed > 365) {
                    return 'Enter a whole number between 2 and 365.';
                  }
                  return null;
                },
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              initialValue: _formatQuantity(draft.doseQuantity),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Quantity per dose ($stockUnit)',
                helperText: 'Deducted from stock when marked taken',
              ),
              onChanged: (value) {
                final parsed = double.tryParse(value.trim());
                if (parsed != null && parsed > 0) {
                  onUpdate(draft.copyWith(doseQuantity: parsed));
                }
              },
              validator: (value) {
                final parsed = double.tryParse(value?.trim() ?? '');
                if (parsed == null || !parsed.isFinite || parsed <= 0) {
                  return 'Enter a quantity greater than 0.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatQuantity(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }
}
