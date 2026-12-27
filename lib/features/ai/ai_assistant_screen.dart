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

/// Dark-teal AI medicine assistant chat screen with greeting, starter
/// questions, openFDA sources, and medical disclaimer.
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
    final colors =
        Theme.of(context).extension<AppStatusColors>() ?? AppStatusColors.dark;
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

    const darkBg = Color(0xFF0A1614);
    const darkCard = Color(0xFF122320);
    const darkBorder = Color(0xFF213C37);

    return Scaffold(
      backgroundColor: darkBg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryDark, darkBg],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.1),
                        ),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => context.pop(),
                      ),
                      const Spacer(),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_horiz, color: Colors.white),
                        onSelected: (value) {
                          switch (value) {
                            case 'scan':
                              context.push(AppRoutes.scanPrescription);
                            case 'interactions':
                              context.push(AppRoutes.interactions);
                            case 'package':
                              context.push(AppRoutes.packageScan);
                            case 'voice':
                              showVoiceCommandSheet(context);
                            case 'summary':
                              showWeeklySummarySheet(context);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'scan',
                            child: Text('Scan prescription'),
                          ),
                          PopupMenuItem(
                            value: 'interactions',
                            child: Text('Check interactions'),
                          ),
                          PopupMenuItem(
                            value: 'package',
                            child: Text('Read package'),
                          ),
                          PopupMenuItem(
                            value: 'voice',
                            child: Text('Voice command'),
                          ),
                          PopupMenuItem(
                            value: 'summary',
                            child: Text('Weekly AI summary'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 4,
                    ),
                    decoration: BoxDecoration(
                      color: darkCard,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.cardRadius,
                      ),
                      border: Border.all(color: darkBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm + 4),
                        const Expanded(
                          child: Text(
                            'DoseMate AI',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Text(
                          'openFDA + Gemini',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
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
                  dropdownColor: darkCard,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: InputDecoration(
                    labelText: 'Medicine context (optional)',
                    labelStyle: const TextStyle(color: Colors.white70),
                    filled: true,
                    fillColor: darkCard,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                      borderSide: const BorderSide(color: darkBorder),
                    ),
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
                  onChanged: (value) =>
                      setState(() => _selectedMedicine = value),
                ),
              ),
            Expanded(
              child: chat.isLoading && chat.messages.isEmpty
                  ? const LoadingView(message: 'Loading conversation...')
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        if (chat.messages.isEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.cardRadius,
                              ),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.5),
                              ),
                            ),
                            child: const Text(
                              'Hi! I\'m your DoseMate AI assistant for medicine '
                              'information. I do not replace a doctor or pharmacist.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                height: 1.45,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          const Text(
                            'How can I help you today?',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          for (final prompt in const [
                            (
                              icon: Icons.medical_information_outlined,
                              text: 'What are common side effects of this medicine?',
                            ),
                            (
                              icon: Icons.restaurant_outlined,
                              text: 'Should I take this medicine with food?',
                            ),
                            (
                              icon: Icons.schedule_outlined,
                              text: 'What does the drug label say if I miss a dose?',
                            ),
                          ]) ...[
                            Container(
                              margin: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              decoration: BoxDecoration(
                                color: darkCard,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.cardRadius,
                                ),
                                border: Border.all(color: darkBorder),
                              ),
                              child: ListTile(
                                leading: Icon(
                                  prompt.icon,
                                  color: const Color(0xFF5EEAD4),
                                ),
                                title: Text(
                                  prompt.text,
                                  style: const TextStyle(color: Colors.white),
                                ),
                                onTap: chat.isSending
                                    ? null
                                    : () {
                                        _controller.text = prompt.text;
                                        _send();
                                      },
                              ),
                            ),
                          ],
                        ],
                        for (final msg in chat.messages) ...[
                          _DarkChatBubble(
                            message: msg,
                            colors: colors,
                            darkCard: darkCard,
                            darkBorder: darkBorder,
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
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: colors.dangerContainer,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.cardRadius,
                              ),
                            ),
                            child: Text(
                              chat.error!.message,
                              style: TextStyle(color: colors.danger),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        const AiDisclaimer(),
                      ],
                    ),
            ),
            Padding(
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
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Ask about a medicine...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        counterText: '',
                        filled: true,
                        fillColor: darkCard,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: darkBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.8,
                          ),
                        ),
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
          ],
        ),
      ),
    );
  }
}

class _DarkChatBubble extends StatelessWidget {
  const _DarkChatBubble({
    required this.message,
    required this.colors,
    required this.darkCard,
    required this.darkBorder,
    required this.onOpenSource,
  });

  final ChatMessage message;
  final AppStatusColors colors;
  final Color darkCard;
  final Color darkBorder;
  final ValueChanged<String> onOpenSource;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            ),
            child: Text(
              message.message,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: message.isEmergency ? colors.dangerContainer : darkCard,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(
              color: message.isEmergency ? colors.danger : darkBorder,
            ),
          ),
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
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: colors.danger),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                message.response,
                style: TextStyle(
                  color: message.isEmergency ? colors.danger : Colors.white,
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
      ],
    );
  }
}
