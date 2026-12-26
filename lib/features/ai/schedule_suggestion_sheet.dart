import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/ai_extras.dart';
import '../../providers/ai_provider.dart';
import 'ai_consent_screen.dart';

/// Opens a bottom sheet where the user describes their day and gets
/// time-of-day suggestions matching the exact existing dose count.
Future<List<String>?> showScheduleSuggestionSheet(
  BuildContext context, {
  required String frequency,
  required int doseCount,
  String? instructions,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ScheduleSuggestionSheet(
      frequency: frequency,
      doseCount: doseCount,
      instructions: instructions,
    ),
  );
}

class _ScheduleSuggestionSheet extends StatefulWidget {
  const _ScheduleSuggestionSheet({
    required this.frequency,
    required this.doseCount,
    this.instructions,
  });

  final String frequency;
  final int doseCount;
  final String? instructions;

  @override
  State<_ScheduleSuggestionSheet> createState() =>
      _ScheduleSuggestionSheetState();
}

class _ScheduleSuggestionSheetState extends State<_ScheduleSuggestionSheet> {
  final _routineController = TextEditingController();
  ScheduleSuggestionResult? _result;

  @override
  void dispose() {
    _routineController.dispose();
    super.dispose();
  }

  Future<void> _suggest() async {
    final text = _routineController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your daily routine.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();

    final res = await context.read<AiProvider>().suggestSchedule(
      dailyRoutine: text,
      frequency: widget.frequency,
      doseCount: widget.doseCount,
      instructions: widget.instructions,
    );
    if (!mounted) return;
    setState(() => _result = res);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();

    if (!ai.hasConsented) {
      return SizedBox(
        height: 460,
        child: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Suggest reminder times', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Keeps your ${widget.doseCount} dose(s) (${widget.frequency}) and '
              'suggests times that fit your day.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _routineController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Describe your day',
                hintText: 'e.g. Wake up at 7 AM, lunch around 1 PM, dinner at 7 PM, sleep at 10:30 PM',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: ai.isBusy ? null : _suggest,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Suggest times'),
            ),
            const SizedBox(height: AppSpacing.md),
            if (ai.isBusy)
              const LoadingView(message: 'Finding suitable times...')
            else if (ai.error != null)
              ErrorView(message: ai.error!.message)
            else if (_result != null) ...[
              if (_result!.needsMedicalJudgement)
                Card(
                  color: colors.warningContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      _result!.message,
                      style: TextStyle(color: colors.warning),
                    ),
                  ),
                )
              else ...[
                for (final item in _result!.suggestions)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.alarm),
                      title: Text(AppDateUtils.formatTimeString(item.time)),
                      subtitle: Text(item.reason),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () {
                    final times = _result!.suggestions
                        .map((s) => s.time)
                        .toList();
                    Navigator.of(context).pop(times);
                  },
                  child: const Text('Apply suggested times'),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            const AiDisclaimer(),
          ],
        ),
      ),
    );
  }
}
