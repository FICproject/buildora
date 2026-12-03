import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../providers/notifications_providers.dart';

/// Phase 12 Notification Preferences Screen (`RoutePaths.notificationPreferences`).
class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(notificationsControllerProvider.notifier).loadPreferences();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);
    final prefs = state.preferences;
    final pushSvc = ref.watch(notificationServiceProvider);

    return AppScaffold(
      appBar: const AppHeader(title: 'Notification Preferences'),
      body: Builder(
        builder: (context) {
          if (prefs == null) {
            return const AppLoadingIndicator(
              message: 'Loading preferences...',
            );
          }

          return SingleChildScrollView(
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Push Notification Service',
                          trailing: AppStatusBadge(
                            label: pushSvc.isConfigured
                                ? 'FCM Ready'
                                : 'FCM Pending Keys',
                            tone: pushSvc.isConfigured
                                ? AppStatusTone.success
                                : AppStatusTone.warning,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pushSvc.isConfigured
                              ? 'Firebase Cloud Messaging is active for background & lock-screen delivery alerts.'
                              : 'Firebase credentials are not configured yet (`FIREBASE_CONFIGURED=false`). Real-time Socket.IO & in-app alerts remain active.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (state.actionMessage != null) ...[
                    AppCard(
                      backgroundColor: AppColors.successBg,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Text(
                        state.actionMessage!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.safetyGreenDark),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Alert Channels & Categories',
                          subtitle:
                              'Operational dispatch alerts remain locked ON',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SwitchListTile(
                          key: const Key('pref_switch_inapp'),
                          title: const Text('In-App Notification Centre'),
                          subtitle: const Text('Mandatory operational feed'),
                          value: prefs.inApp,
                          onChanged: null,
                        ),
                        SwitchListTile(
                          key: const Key('pref_switch_order_updates'),
                          title: const Text(
                              'Delivery Assignments & Pickup Alerts'),
                          subtitle: const Text(
                            'Required for active dispatch operations',
                          ),
                          value: prefs.orderUpdates,
                          onChanged: null,
                        ),
                        SwitchListTile(
                          key: const Key('pref_switch_push'),
                          title: const Text('Push Notifications'),
                          value: prefs.push,
                          onChanged: state.isSavingPreferences
                              ? null
                              : (v) =>
                                  controller.updatePreferences({'push': v}),
                        ),
                        SwitchListTile(
                          key: const Key('pref_switch_settlement'),
                          title: const Text('Earnings & Settlement Updates'),
                          value: prefs.settlementUpdates,
                          onChanged: state.isSavingPreferences
                              ? null
                              : (v) => controller
                                  .updatePreferences({'settlementUpdates': v}),
                        ),
                        SwitchListTile(
                          key: const Key('pref_switch_announcements'),
                          title: const Text('System & Support Announcements'),
                          value: prefs.announcements,
                          onChanged: state.isSavingPreferences
                              ? null
                              : (v) => controller
                                  .updatePreferences({'announcements': v}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
