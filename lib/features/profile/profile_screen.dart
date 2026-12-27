import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/signed_image.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stock_provider.dart';
import '../../providers/today_provider.dart';

/// Shows the user's account details, theme setting, and sign-out action.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context) async {
    final today = context.read<TodayProvider?>();
    final stock = context.read<StockProvider?>();
    final auth = context.read<AuthProvider>();
    var warning = 'Are you sure you want to sign out of DoseMate?';
    if (today != null && today.pendingSyncCount > 0) {
      final remaining = await today.tryFlushBeforeLogout();
      if (!context.mounted) return;
      if (remaining > 0) {
        warning =
            '$remaining dose update(s) have not synced yet because you may be '
            'offline. If you sign out now, those unsynced updates will be '
            'cleared. Sign out anyway?';
      }
    }

    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign out',
      message: warning,
      confirmLabel: 'Sign out',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await today?.clearOnLogout();
    await stock?.clearAlertsOnLogout();
    if (!context.mounted) return;
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final profileProvider = context.watch<ProfileProvider>();
    final settings = context.watch<SettingsProvider>();
    final profile = profileProvider.profile;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Builder(
        builder: (context) {
          if (profileProvider.isLoading && profile == null) {
            return const LoadingView(message: 'Loading profile...');
          }
          if (profileProvider.error != null && profile == null) {
            return ErrorView(
              message: profileProvider.error!.message,
              onRetry: profileProvider.loadProfile,
            );
          }

          final displayName = (profile?.name.trim().isNotEmpty ?? false)
              ? profile!.name
              : 'DoseMate User';
          final age = profile?.age();

          return RefreshIndicator(
            onRefresh: profileProvider.loadProfile,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        ClipOval(
                          child: SignedImage(
                            signedUrl: profileProvider.signedAvatarUrl,
                            width: 88,
                            height: 88,
                            fallbackIcon: Icons.person_outline,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          displayName,
                          style: theme.textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        if (auth.email != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            auth.email!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        if (profile?.dateOfBirth != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Born ${AppDateUtils.formatShortDate(profile!.dateOfBirth!)}'
                            '${age == null ? '' : ' • Age $age'}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        OutlinedButton.icon(
                          onPressed: () => context.push(AppRoutes.editProfile),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit profile'),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Appearance', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.sm),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_outlined),
                              label: Text('Auto'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined),
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (selection) {
                            settings.setThemeMode(selection.first);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.bar_chart_outlined),
                        title: const Text('Adherence reports'),
                        subtitle: const Text(
                          'Weekly & monthly charts and missed doses',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.reports),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.auto_awesome_outlined),
                        title: const Text('AI Assistant'),
                        subtitle: const Text(
                          'Medicine questions, interactions & scanner',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.aiAssistant),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Prescriptions'),
                        subtitle: const Text(
                          'View uploaded prescriptions and add medicines',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.prescriptions),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.inventory_2_outlined),
                        title: const Text('Stock & expiry'),
                        subtitle: const Text(
                          'Refill quantities and check expiring medicines',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.stockAlerts),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.notifications_outlined),
                        title: const Text('Notification help'),
                        subtitle: const Text(
                          'Permissions, test reminder, and battery tips',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(AppRoutes.notificationHelp),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                  onPressed: auth.isBusy
                      ? null
                      : () => _confirmSignOut(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
