import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/notifications/firebase_push_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../providers/notifications_providers.dart';

class VendorNotificationPreferencesScreen extends ConsumerStatefulWidget {
  const VendorNotificationPreferencesScreen({super.key});

  @override
  ConsumerState<VendorNotificationPreferencesScreen> createState() =>
      _VendorNotificationPreferencesScreenState();
}

class _VendorNotificationPreferencesScreenState
    extends ConsumerState<VendorNotificationPreferencesScreen> {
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
    final prefs = state.preferences;
    final ctrl = ref.read(notificationsControllerProvider.notifier);

    ref.listen<String?>(
      notificationsControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(next)));
          ctrl.clearFeedback();
        }
      },
    );

    final pushStatusLabel = switch (state.pushStatus) {
      PushServiceStatus.ready => 'Push notifications ready on this device',
      PushServiceStatus.permissionDenied =>
        'Notification permission denied in OS settings',
      PushServiceStatus.unconfigured =>
        'FCM native config pending (Socket.IO real-time & in-app inbox active)',
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Notification Preferences'),
      ),
      body: state.isPreferencesLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: AppSpacing.screenPadding,
              children: <Widget>[
                AppCard(
                  child: Row(
                    children: <Widget>[
                      Icon(
                        state.pushStatus == PushServiceStatus.ready
                            ? Icons.notifications_active_rounded
                            : Icons.info_outline_rounded,
                        color: state.pushStatus == PushServiceStatus.ready
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          pushStatusLabel,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Delivery Channels',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _PrefSwitchTile(
                        title: 'In-App Notification Centre',
                        subtitle:
                            'Mandatory for critical order & compliance alerts',
                        value: prefs.inApp,
                        locked: prefs.isMandatory('inApp'),
                        onChanged: null,
                      ),
                      _PrefSwitchTile(
                        title: 'Push Notifications (FCM)',
                        subtitle:
                            'Receive mobile alerts when FCM is provisioned',
                        value: prefs.push,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) =>
                            ctrl.updatePreferences(prefs.copyWith(push: v)),
                      ),
                      _PrefSwitchTile(
                        title: 'Email Alerts',
                        subtitle:
                            'Receive summaries & review updates via email',
                        value: prefs.email,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) =>
                            ctrl.updatePreferences(prefs.copyWith(email: v)),
                      ),
                      _PrefSwitchTile(
                        title: 'SMS Alerts',
                        subtitle: 'Urgent order & payout notifications via SMS',
                        value: prefs.sms,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) =>
                            ctrl.updatePreferences(prefs.copyWith(sms: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Notification Categories',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _PrefSwitchTile(
                        title: 'Order Updates',
                        subtitle:
                            'New orders, cancellations, and pickup milestones',
                        value: prefs.orderUpdates,
                        locked: state.isPreferencesSaving ||
                            prefs.isMandatory('orderUpdates'),
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(orderUpdates: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Product Approval & Visibility',
                        subtitle:
                            'Admin approvals, rejection reasons, and suspensions',
                        value: prefs.productUpdates,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(productUpdates: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Inventory & Low-Stock Alerts',
                        subtitle: 'Low-stock & out-of-stock threshold warnings',
                        value: prefs.stockAlerts,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(stockAlerts: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Warehouse & Dispatch Hubs',
                        subtitle:
                            'Hub verification & operational status alerts',
                        value: prefs.warehouseUpdates,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(warehouseUpdates: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Payments & Settlements',
                        subtitle:
                            'Payout initiated, paid, and refund adjustments',
                        value: prefs.settlementUpdates,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(settlementUpdates: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Support Ticket Updates',
                        subtitle: 'Responses & ticket status resolutions',
                        value: prefs.supportUpdates,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(supportUpdates: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Business Announcements',
                        subtitle: 'Admin notices & platform updates',
                        value: prefs.announcements,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(announcements: v),
                        ),
                      ),
                      _PrefSwitchTile(
                        title: 'Promotional Campaigns',
                        subtitle:
                            'Optional seasonal campaigns & spotlight offers',
                        value: prefs.promotions,
                        locked: state.isPreferencesSaving,
                        onChanged: (v) => ctrl.updatePreferences(
                          prefs.copyWith(promotions: v),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _PrefSwitchTile extends StatelessWidget {
  const _PrefSwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.locked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final bool locked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: AppTextStyles.labelLarge),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
      ),
      value: value,
      onChanged: locked ? null : onChanged,
    );
  }
}
