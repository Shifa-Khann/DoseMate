import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/app_components.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/signed_image.dart';
import '../../models/dose_log.dart';
import '../../models/dose_occurrence.dart';
import '../../providers/profile_provider.dart';
import '../../providers/today_provider.dart';
import '../ai/voice_sheet.dart';
import 'widgets/dose_tile.dart';
import 'widgets/progress_card.dart';
import 'widgets/week_strip_widget.dart';

enum _TodayFilter {
  all('All'),
  remaining('Remaining'),
  taken('Taken');

  const _TodayFilter(this.label);
  final String label;
}

/// Today dashboard with week strip, progress ring, and grouped timeline.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _TodayFilter _filter = _TodayFilter.all;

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
    final scheme = theme.colorScheme;
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final today = context.watch<TodayProvider>();
    final profileProvider = context.watch<ProfileProvider>();
    final profileName = profileProvider.profile?.name.trim();
    final now = DateTime.now();
    final greetingName = (profileName != null && profileName.isNotEmpty)
        ? ', $profileName'
        : '';
    final doses = today.todayOccurrences;
    final summary = today.todaySummary;
    final lowStock = today.lowOrOutOfStockMedicines;
    final expiring = today.expiringOrExpiredMedicines;

    final filteredDoses = switch (_filter) {
      _TodayFilter.all => doses,
      _TodayFilter.remaining => doses.where((d) => !d.isConfirmed).toList(),
      _TodayFilter.taken =>
        doses.where((d) => d.status == DoseStatus.taken).toList(),
    };

    final groupedByTime = <String, List<DoseOccurrence>>{};
    for (final occ in filteredDoses) {
      final timeKey = AppDateUtils.formatDisplayTime(occ.scheduledAt);
      groupedByTime.putIfAbsent(timeKey, () => []).add(occ);
    }

    return Scaffold(
      body: SafeArea(
        child: Builder(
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm + 4,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                children: [
                  Row(
                    children: [
                      Material(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => context.push(AppRoutes.addMedicine),
                          borderRadius: BorderRadius.circular(12),
                          child: const SizedBox(
                            width: AppSpacing.minTouchTarget,
                            height: AppSpacing.minTouchTarget,
                            child: Icon(Icons.add, color: Colors.white),
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Reports',
                        icon: const Icon(Icons.bar_chart_outlined),
                        onPressed: () => context.push(AppRoutes.reports),
                      ),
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
                        onPressed: () =>
                            context.push(AppRoutes.notificationHelp),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GestureDetector(
                        onTap: () => context.go(AppRoutes.profile),
                        child: ClipOval(
                          child: SignedImage(
                            signedUrl: profileProvider.signedAvatarUrl,
                            width: 40,
                            height: 40,
                            fallbackIcon: Icons.person_outline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${_greeting(now)}$greetingName • ${AppDateUtils.formatDisplayDate(now)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  RichText(
                    text: TextSpan(
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 26,
                      ),
                      children: [
                        TextSpan(
                          text: 'Today ',
                          style: TextStyle(color: scheme.primary),
                        ),
                        const TextSpan(text: 'reminders'),
                      ],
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
                      actionLabel: today.pendingSyncCount > 0
                          ? 'Sync now'
                          : null,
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
                  Row(
                    children: [
                      SizedBox(
                        width: 68,
                        child: Text(
                          'Time',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Medication',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      PopupMenuButton<_TodayFilter>(
                        initialValue: _filter,
                        onSelected: (value) => setState(() => _filter = value),
                        itemBuilder: (context) => [
                          for (final f in _TodayFilter.values)
                            PopupMenuItem(value: f, child: Text(f.label)),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm + 4,
                            vertical: AppSpacing.xs + 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _filter.label,
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down,
                                size: 18,
                                color: scheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (filteredDoses.isEmpty)
                    EmptyView(
                      icon: Icons.event_available_outlined,
                      title: doses.isEmpty
                          ? 'No doses today'
                          : 'No ${_filter.label.toLowerCase()} doses',
                      description: doses.isEmpty
                          ? 'Add a medicine with reminder times to see your daily schedule here.'
                          : 'Switch the filter above to see all doses for today.',
                      actionLabel: doses.isEmpty ? 'Add medicine' : null,
                      onAction: doses.isEmpty
                          ? () => context.push(AppRoutes.addMedicine)
                          : null,
                    )
                  else
                    for (final entry in groupedByTime.entries) ...[
                      _TimelineSlotRow(
                        timeLabel: entry.key,
                        occurrences: entry.value,
                        highlightedKey: today.highlightedOccurrenceKey,
                        onTaken: (occ) =>
                            today.confirmDose(occ, DoseLogStatus.taken),
                        onSkip: (occ) =>
                            today.confirmDose(occ, DoseLogStatus.skipped),
                        onUndo: (occ) => today.undoDose(occ),
                      ),
                      const SizedBox(height: AppSpacing.sm + 4),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimelineSlotRow extends StatelessWidget {
  const _TimelineSlotRow({
    required this.timeLabel,
    required this.occurrences,
    required this.highlightedKey,
    required this.onTaken,
    required this.onSkip,
    required this.onUndo,
  });

  final String timeLabel;
  final List<DoseOccurrence> occurrences;
  final String? highlightedKey;
  final ValueChanged<DoseOccurrence> onTaken;
  final ValueChanged<DoseOccurrence> onSkip;
  final ValueChanged<DoseOccurrence> onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final parts = timeLabel.split(' ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    parts.first,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (parts.length > 1)
                    Text(
                      parts.last,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Container(
            width: 2,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < occurrences.length; i++) ...[
                  DoseTile(
                    occurrence: occurrences[i],
                    highlighted: highlightedKey == occurrences[i].key,
                    onTaken: () => onTaken(occurrences[i]),
                    onSkip: () => onSkip(occurrences[i]),
                    onUndo: () => onUndo(occurrences[i]),
                  ),
                  if (i < occurrences.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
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
    return AppCard(
      color: background,
      borderColor: Colors.transparent,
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
    );
  }
}
