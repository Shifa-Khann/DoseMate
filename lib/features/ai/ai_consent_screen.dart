import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Explicit consent gate shown before the user's first AI request.
class AiConsentView extends StatelessWidget {
  const AiConsentView({super.key, required this.onAccept});

  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.auto_awesome_outlined,
                    size: 52,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Before using AI features',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    '• Your question, medicine name, or scanned photo is sent to Google Gemini to generate helpful information.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    '• DoseMate never sends your name, email address, or date of birth to Gemini.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    '• AI never replaces a doctor or pharmacist and never saves medicines or doses without your review and confirmation.',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: onAccept,
                    child: const Text('I understand and agree'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
