import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/dose_log.dart';
import '../../providers/profile_provider.dart';
import '../../providers/today_provider.dart';
import '../ai/voice_sheet.dart';
import 'widgets/dose_tile.dart';
import 'widgets/progress_card.dart';
import 'widgets/week_strip_widget.dart';

/// Main Home dashboard with greeting, progress, alerts, and today's doses.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _requestNotificationsWithExplanation(
    BuildContext context,
  ) async {
    final accepted = await showConfirmDialog(
      context,
      title: 'Enable medicine reminders?',
      message:
          'DoseMate sends notifications at each scheduled time and a follow-up '
          '30 minutes later if a dose is not confirmed. You can change this '
          'anytime in system settings.',
      confirmLabel: 'Allow notifications',
      cancelLabel: 'Not now',
    );
    if (!accepted || !context.mounted) return;
    await context.read<TodayProvider>().requestNotificationsPermission();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final today = context.watch<TodayProvider>();
    final profileName = context.watch<ProfileProvider>().profile?.name.trim();
    final now = DateTime.now();
    final greetingName = (profileName != null && profileName.isNotEmpty)
        ? ', $profileName'
        : '';
    final doses = today.todayOccurrences;
    final summary = today.todaySummary;
    final lowStock = today.lowOrOutOfStockMedicines;
    final expiring = today.expiringOrExpiredMedicines;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DoseMate'),
        actions: [
          IconButton(
            tooltip: 'Voice command',
            icon: const Icon(Icons.mic_outlined),
            onPressed: () => showVoiceCommandSheet(context),
          ),
          IconButton(
            tooltip: 'AI Assistant',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => context.push(AppRoutes.aiAssistant),
          ),
          IconButton(
            tooltip: 'Notification help',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push(AppRoutes.notificationHelp),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (today.isLoading && doses.isEmpty) {
            return const LoadingView(message: 'Loading today\'s schedule...');
          }
          if (today.error != null && doses.isEmpty) {
            return ErrorView(
              message: today.error!.message,
              onRetry: today.refresh,
            );
          }

          return RefreshIndicator(
            onRefresh: today.refresh,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  '${_greeting(now)}$greetingName',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppDateUtils.formatDisplayDate(now),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                WeekStripWidget(
                  today: AppDateUtils.dateOnly(now),
                  onTapCalendar: () => context.go(AppRoutes.calendar),
                ),
                const SizedBox(height: AppSpacing.md),
                if (today.isOffline || today.pendingSyncCount > 0) ...[
                  _BannerCard(
                    icon: Icons.cloud_off_outlined,
                    foreground: colors.info,
                    background: colors.infoContainer,
                    message: today.pendingSyncCount > 0
                        ? '${today.pendingSyncCount} dose update(s) saved offline and waiting to sync.'
                        : 'You are offline. Showing saved schedule; dose confirmations will sync later.',
                    actionLabel: today.pendingSyncCount > 0 ? 'Sync now' : null,
                    onAction: today.pendingSyncCount > 0
                        ? today.syncPendingAndRefresh
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (today.isNotificationSupported &&
                    !today.notificationsEnabled) ...[
                  _BannerCard(
                    icon: Icons.notifications_off_outlined,
                    foreground: colors.danger,
                    background: colors.dangerContainer,
                    message: 'Notifications are turned off. Enable them so you do not miss doses.',
                    actionLabel: 'Enable',
                    onAction: () =>
                        _requestNotificationsWithExplanation(context),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ] else if (today.isNotificationSupported &&
                    !today.exactAlarmsAllowed) ...[
                  _BannerCard(
                    icon: Icons.alarm_off_outlined,
                    foreground: colors.warning,
                    background: colors.warningContainer,
                    message: 'Exact alarms are off. Reminders may arrive a few minutes late.',
                    actionLabel: 'Help',
                    onAction: () => context.push(AppRoutes.notificationHelp),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (lowStock.isNotEmpty) ...[
                  _BannerCard(
                    icon: Icons.inventory_2_outlined,
                    foreground: colors.warning,
                    background: colors.warningContainer,
                    message:
                        '${lowStock.length} medicine(s) are low or out of stock.',
                    actionLabel: 'View',
                    onAction: () => context.push(AppRoutes.stockAlerts),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (expiring.isNotEmpty) ...[
                  _BannerCard(
                    icon: Icons.event_busy_outlined,
                    foreground: colors.warning,
                    background: colors.warningContainer,
                    message:
                        '${expiring.length} medicine(s) are expired or expiring within 30 days.',
                    actionLabel: 'View',
                    onAction: () => context.push(AppRoutes.stockAlerts),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                ProgressCard(summary: summary),
                const SizedBox(height: AppSpacing.lg),
                Text('Today\'s doses', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                if (doses.isEmpty)
                  EmptyView(
                    icon: Icons.event_available_outlined,
                    title: 'No doses today',
                    description: 'Add a medicine with reminder times to see your daily schedule here.',
                    actionLabel: 'Add medicine',
                    onAction: () => context.push(AppRoutes.addMedicine),
                  )
                else
                  for (final occ in doses) ...[
                    DoseTile(
                      occurrence: occ,
                      highlighted: today.highlightedOccurrenceKey == occ.key,
                      onTaken: () =>
                          today.confirmDose(occ, DoseLogStatus.taken),
                      onSkip: () =>
                          today.confirmDose(occ, DoseLogStatus.skipped),
                      onUndo: () => today.undoDose(occ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.icon,
    required this.foreground,
    required this.background,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color foreground;
  final Color background;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Row(
          children: [
            Icon(icon, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: foreground),
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: foreground),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
          ],
        ),
      ),
    );
  }
}
