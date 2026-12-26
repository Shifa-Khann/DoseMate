import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../providers/today_provider.dart';

/// Shows notification permission state, test reminder button, and OEM battery
/// optimization tips so scheduled reminders arrive reliably.
class NotificationHelpScreen extends StatefulWidget {
  const NotificationHelpScreen({super.key});

  @override
  State<NotificationHelpScreen> createState() => _NotificationHelpScreenState();
}

class _NotificationHelpScreenState extends State<NotificationHelpScreen> {
  bool _testScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TodayProvider>().refreshPermissionStatus();
    });
  }

  Future<void> _requestNotifications() async {
    final accepted = await showConfirmDialog(
      context,
      title: 'Allow medicine reminders?',
      message:
          'DoseMate needs notification permission to alert you when each dose '
          'is due and send a follow-up 30 minutes later if unconfirmed.',
      confirmLabel: 'Allow',
    );
    if (!accepted || !mounted) return;
    await context.read<TodayProvider>().requestNotificationsPermission();
  }

  Future<void> _sendTest() async {
    final today = context.read<TodayProvider>();
    if (!today.notificationsEnabled) {
      await _requestNotifications();
      if (!mounted) return;
    }
    await today.sendTestReminder();
    if (!mounted) return;
    setState(() => _testScheduled = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Test reminder scheduled for 1 minute from now.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppStatusColors>() ?? AppStatusColors.light;
    final today = context.watch<TodayProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Notification help')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Permission status', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  _StatusLine(
                    label: 'Notifications',
                    enabled: today.notificationsEnabled,
                    colors: colors,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _StatusLine(
                    label: 'Exact alarms',
                    enabled: today.exactAlarmsAllowed,
                    colors: colors,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (!today.notificationsEnabled)
                    FilledButton.icon(
                      onPressed: _requestNotifications,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Enable notifications'),
                    ),
                  if (today.notificationsEnabled &&
                      !today.exactAlarmsAllowed) ...[
                    FilledButton.icon(
                      onPressed: today.requestExactAlarmsPermission,
                      icon: const Icon(Icons.alarm_on_outlined),
                      label: const Text('Allow exact alarms'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  OutlinedButton.icon(
                    onPressed: today.openNotificationSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Open system notification settings'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Test reminders', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Schedules a test alert in 1 minute. Close the app after '
                    'tapping the button to check delivery.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: today.isNotificationSupported ? _sendTest : null,
                    icon: const Icon(Icons.send_outlined),
                    label: const Text('Send test reminder in 1 minute'),
                  ),
                  if (_testScheduled) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Test scheduled — lock your phone or close the app and wait 1 minute.',
                      style: TextStyle(color: colors.success),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'If reminders are delayed or missed',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const _TipRow(
                    brand: 'Samsung',
                    tip:
                        'Settings → Apps → DoseMate → Battery → Unrestricted. '
                        'Remove DoseMate from Sleeping apps.',
                  ),
                  const _TipRow(
                    brand: 'Xiaomi / Redmi / Poco',
                    tip:
                        'Enable Autostart for DoseMate and set Battery saver '
                        'to No restrictions.',
                  ),
                  const _TipRow(
                    brand: 'Oppo / Realme / OnePlus',
                    tip:
                        'Allow Background activity and Auto-launch in App '
                        'Management → DoseMate.',
                  ),
                  const _TipRow(
                    brand: 'Vivo / iQOO',
                    tip:
                        'Settings → Battery → Background power consumption → '
                        'Allow high background power usage for DoseMate.',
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

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.label,
    required this.enabled,
    required this.colors,
  });

  final String label;
  final bool enabled;
  final AppStatusColors colors;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? colors.success : colors.danger;
    return Row(
      children: [
        Icon(
          enabled ? Icons.check_circle : Icons.error_outline,
          color: color,
          size: 20,
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          '$label: ${enabled ? 'Allowed' : 'Off'}',
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.brand, required this.tip});

  final String brand;
  final String tip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(brand, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(tip),
        ],
      ),
    );
  }
}
