import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../models/ai_extras.dart';
import '../../models/dose_log.dart';
import '../../models/dose_occurrence.dart';
import '../../providers/ai_provider.dart';
import '../../providers/today_provider.dart';
import 'ai_consent_screen.dart';

/// Opens the voice command bottom sheet using on-device speech recognition.
///
/// `mark_taken` always requires an explicit confirmation tap before logging.
Future<void> showVoiceCommandSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const _VoiceCommandSheet(),
  );
}

class _VoiceCommandSheet extends StatefulWidget {
  const _VoiceCommandSheet();

  @override
  State<_VoiceCommandSheet> createState() => _VoiceCommandSheetState();
}

class _VoiceCommandSheetState extends State<_VoiceCommandSheet> {
  final SpeechToText _speech = SpeechToText();
  bool _speechAvailable = false;
  bool _isListening = false;
  String _transcript = '';
  String? _responseText;
  DoseOccurrence? _pendingMarkTaken;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => _isListening = false);
        },
      );
      if (mounted) setState(() => _speechAvailable = ok);
    } catch (_) {
      if (mounted) setState(() => _speechAvailable = false);
    }
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  Future<void> _toggleListen() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_transcript.trim().isNotEmpty) {
        await _processTranscript(_transcript);
      }
      return;
    }

    setState(() {
      _transcript = '';
      _responseText = null;
      _pendingMarkTaken = null;
      _isListening = true;
    });

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        setState(() => _transcript = result.recognizedWords);
        if (result.finalResult && _transcript.trim().isNotEmpty) {
          _processTranscript(_transcript);
        }
      },
    );
  }

  Future<void> _processTranscript(String text) async {
    final ai = context.read<AiProvider>();
    final today = context.read<TodayProvider>();
    final cmd = await ai.parseVoiceCommand(text);
    if (!mounted || cmd == null) return;

    final doses = today.todayOccurrences;
    final query = cmd.medicineQuery?.toLowerCase();

    switch (cmd.intent) {
      case VoiceIntent.listToday:
        if (doses.isEmpty) {
          setState(() => _responseText = 'You have no doses scheduled today.');
        } else {
          final lines = doses
              .map(
                (d) =>
                    '• ${d.medicine.name} at ${AppDateUtils.formatDisplayTime(d.scheduledAt)} (${d.status.name})',
              )
              .join('\n');
          setState(() => _responseText = 'Today\'s doses:\n$lines');
        }
      case VoiceIntent.doseStatus:
        final summary = today.todaySummary;
        setState(
          () => _responseText =
              'Today: ${summary.taken} taken, ${summary.remaining} remaining, ${summary.missed} missed.',
        );
      case VoiceIntent.listUpcoming:
        final upcoming = doses
            .where((d) => !d.isConfirmed)
            .toList(growable: false);
        if (upcoming.isEmpty) {
          setState(
            () => _responseText = 'All today\'s doses are already handled.',
          );
        } else {
          final lines = upcoming
              .map(
                (d) =>
                    '• ${d.medicine.name} at ${AppDateUtils.formatDisplayTime(d.scheduledAt)}',
              )
              .join('\n');
          setState(() => _responseText = 'Upcoming doses:\n$lines');
        }
      case VoiceIntent.markTaken:
        final unconfirmed = doses.where((d) => !d.isConfirmed).toList();
        DoseOccurrence? match;
        if (query != null && query.isNotEmpty) {
          for (final d in unconfirmed) {
            if (d.medicine.name.toLowerCase().contains(query)) {
              match = d;
              break;
            }
          }
        } else if (unconfirmed.length == 1) {
          match = unconfirmed.first;
        }
        if (match == null) {
          setState(
            () => _responseText =
                'Could not find a matching unconfirmed dose for today.',
          );
        } else {
          setState(() {
            _pendingMarkTaken = match;
            _responseText =
                'Confirm marking ${match!.medicine.name} (${AppDateUtils.formatDisplayTime(match.scheduledAt)}) as taken?';
          });
        }
      case VoiceIntent.openPrescriptionUpload:
        Navigator.of(context).pop();
        context.push(AppRoutes.uploadPrescription);
      case VoiceIntent.unknown:
        setState(
          () => _responseText = 'Sorry, I didn\'t recognize that command. Try "What are my doses today?" or "I took my morning pill".',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ai = context.watch<AiProvider>();

    if (!ai.hasConsented) {
      return SizedBox(
        height: 460,
        child: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Voice command', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Try: "What are my doses today?", "What is upcoming?", or "Open prescription upload".',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: FilledButton.icon(
                onPressed: _speechAvailable ? _toggleListen : null,
                icon: Icon(_isListening ? Icons.stop : Icons.mic),
                label: Text(
                  !_speechAvailable
                      ? 'Microphone unavailable'
                      : (_isListening ? 'Stop listening' : 'Tap to speak'),
                ),
              ),
            ),
            if (_transcript.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text('Heard: "$_transcript"'),
                ),
              ),
            ],
            if (ai.isBusy) ...[
              const SizedBox(height: AppSpacing.md),
              const Center(child: CircularProgressIndicator()),
            ] else if (ai.error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                ai.error!.message,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ] else if (_responseText != null) ...[
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(_responseText!),
                ),
              ),
              if (_pendingMarkTaken != null) ...[
                const SizedBox(height: AppSpacing.sm),
                FilledButton.icon(
                  onPressed: () async {
                    final occ = _pendingMarkTaken!;
                    await context.read<TodayProvider>().confirmDose(
                      occ,
                      DoseLogStatus.taken,
                    );
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${occ.medicine.name} marked as taken.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Confirm taken'),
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
