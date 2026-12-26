import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/chat_message.dart';
import '../../models/medicine.dart';
import '../../providers/ai_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/medicine_provider.dart';
import 'ai_consent_screen.dart';
import 'voice_sheet.dart';
import 'weekly_summary_sheet.dart';

/// AI medicine assistant chat with openFDA sources, history, and links to
/// other AI tools.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _controller = TextEditingController();
  Medicine? _selectedMedicine;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChatProvider>().loadHistory();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    FocusScope.of(context).unfocus();

    await context.read<ChatProvider>().sendMessage(
      message: text,
      medicineName: _selectedMedicine?.name,
      genericName: _selectedMedicine?.genericName,
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final ai = context.watch<AiProvider>();
    final chat = context.watch<ChatProvider>();
    final meds = context
        .watch<MedicineProvider>()
        .medicines
        .where((m) => !m.isArchived)
        .toList();

    if (!ai.hasConsented) {
      return Scaffold(
        appBar: AppBar(title: const Text('AI Assistant')),
        body: AiConsentView(onAccept: ai.acceptConsent),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('AI Assistant')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: const Text('Scan prescription'),
                  onPressed: () => context.push(AppRoutes.scanPrescription),
                ),
                ActionChip(
                  avatar: const Icon(Icons.compare_arrows, size: 18),
                  label: const Text('Interactions'),
                  onPressed: () => context.push(AppRoutes.interactions),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.medication_liquid_outlined,
                    size: 18,
                  ),
                  label: const Text('Read package'),
                  onPressed: () => context.push(AppRoutes.packageScan),
                ),
                ActionChip(
                  avatar: const Icon(Icons.mic_outlined, size: 18),
                  label: const Text('Voice'),
                  onPressed: () => showVoiceCommandSheet(context),
                ),
                ActionChip(
                  avatar: const Icon(Icons.summarize_outlined, size: 18),
                  label: const Text('Weekly summary'),
                  onPressed: () => showWeeklySummarySheet(context),
                ),
              ],
            ),
          ),
          if (meds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: DropdownButtonFormField<Medicine?>(
                initialValue: meds.contains(_selectedMedicine)
                    ? _selectedMedicine
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Medicine context (optional)',
                ),
                items: [
                  const DropdownMenuItem<Medicine?>(
                    value: null,
                    child: Text('General question (no medicine selected)'),
                  ),
                  for (final med in meds)
                    DropdownMenuItem<Medicine?>(
                      value: med,
                      child: Text(med.name),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedMedicine = value),
              ),
            ),
          Expanded(
            child: chat.isLoading && chat.messages.isEmpty
                ? const LoadingView(message: 'Loading conversation...')
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      if (chat.messages.isEmpty) ...[
                        Card(
                          color: theme.colorScheme.primaryContainer.withValues(
                            alpha: 0.45,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hi, I\'m DoseMate AI',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Ask about general uses, side effects, or instructions. DoseMate checks official openFDA labels when available.',
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final prompt in const [
                          'What are common side effects?',
                          'Should I take this with food?',
                          'What should I do if I miss a dose?',
                        ]) ...[
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              leading: Icon(
                                Icons.chat_bubble_outline,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(prompt),
                              trailing: const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                              ),
                              onTap: chat.isSending
                                  ? null
                                  : () {
                                      _controller.text = prompt;
                                      _send();
                                    },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                      ],
                      for (final msg in chat.messages) ...[
                        _ChatBubble(
                          message: msg,
                          colors: colors,
                          onOpenSource: _openUrl,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (chat.isSending)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (chat.error != null) ...[
                        Card(
                          color: colors.dangerContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              chat.error!.message,
                              style: TextStyle(color: colors.danger),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      const AiDisclaimer(),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLength: 2000,
                      maxLines: 3,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Ask about a medicine...',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: chat.isSending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.colors,
    required this.onOpenSource,
  });

  final ChatMessage message;
  final AppStatusColors colors;
  final ValueChanged<String> onOpenSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            ),
            child: Text(
              message.message,
              style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          color: message.isEmergency ? colors.dangerContainer : null,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.isEmergency) ...[
                  Row(
                    children: [
                      Icon(Icons.emergency, color: colors.danger),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Emergency guidance',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Text(
                  message.response,
                  style: TextStyle(
                    color: message.isEmergency ? colors.danger : null,
                  ),
                ),
                if (message.sources.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final source in message.sources)
                        ActionChip(
                          avatar: const Icon(Icons.open_in_new, size: 16),
                          label: Text('Source: ${source.title}'),
                          onPressed: source.url.isEmpty
                              ? null
                              : () => onOpenSource(source.url),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
