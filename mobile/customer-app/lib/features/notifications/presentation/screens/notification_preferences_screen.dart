import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/notifications/customer_push_notification_provider.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/notification_entities.dart';
import '../providers/notifications_providers.dart';

/// Customer Notification Preferences Screen (`RouteNames.notificationPreferences`).
/// Separates mandatory transactional notifications from configurable optional
/// categories and delivery channels, and distinguishes device OS permission from backend prefs.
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
      if (mounted) {
        ref.read(notificationPreferencesProvider.notifier).load();
      }
    });
  }

  Future<void> _toggle(String key, bool value) async {
    final ok = await ref
        .read(notificationPreferencesProvider.notifier)
        .updateField(key, value);
    if (!mounted) return;
    if (!ok) {
      final err = ref.read(notificationPreferencesProvider).errorMessage;
      if (err != null) {
        BuildoraFeedback.showSnackbar(
          context,
          message: err,
          tone: BuildoraFeedbackTone.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationPreferencesProvider);
    final pushStatusAsync = ref.watch(pushRegistrationStatusProvider);
    final pushStatus = pushStatusAsync.asData?.value ??
        ref.read(customerPushNotificationServiceProvider).currentStatus;

    return Scaffold(
      key: const Key('notification_preferences_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Notification Preferences')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(notificationPreferencesProvider.notifier)
              .load(forceRefresh: true),
          child: _buildBody(context, state, pushStatus),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationPreferencesUiState state,
    PushRegistrationStatus pushStatus,
  ) {
    if (state.isLoading && !state.hasInitialized) {
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (_, __) =>
            ShimmerBox(height: 110, borderRadius: AppRadius.lgAll),
      );
    }

    if (state.errorMessage != null && !state.hasInitialized) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => ref
            .read(notificationPreferencesProvider.notifier)
            .load(forceRefresh: true),
      );
    }

    final prefs = state.preferences;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxxl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DevicePushStatusCard(
                status: pushStatus,
                onRequestPermission: () async {
                  await ref
                      .read(customerPushNotificationServiceProvider)
                      .requestPermissionAndSync();
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              _SectionCard(
                title: 'Essential Transactional Alerts',
                subtitle:
                    'Required for order fulfilment, dispatch tracking, and payment security.',
                children: [
                  _PreferenceRow(
                    tileKey: const Key('pref_order_updates'),
                    title: 'Order & Dispatch Updates',
                    subtitle:
                        'Order confirmation, vendor acceptance, driver assignment, and delivery updates.',
                    value: prefs.orderUpdates,
                    locked: prefs.isMandatory('orderUpdates'),
                    onChanged: null,
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_payment_updates'),
                    title: 'Payment, Wallet & Refund Alerts',
                    subtitle:
                        'Payment verification, Buildora Cash credits, and refund status updates.',
                    value: prefs.paymentUpdates,
                    locked: prefs.isMandatory('paymentUpdates'),
                    onChanged: null,
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_in_app'),
                    title: 'In-App Notification Centre',
                    subtitle:
                        'Live activity history inside BUILDORA 60 mobile and web.',
                    value: prefs.inApp,
                    locked: prefs.isMandatory('inApp'),
                    onChanged: null,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _SectionCard(
                title: 'Optional & Promotional Categories',
                subtitle:
                    'Manage membership reminders, offers, and general announcements.',
                children: [
                  _PreferenceRow(
                    tileKey: const Key('pref_membership_updates'),
                    title: 'Membership & Renewal Reminders',
                    subtitle:
                        'Plan activation, upgrade eligibility, and expiry reminders.',
                    value: prefs.membershipUpdates,
                    locked: false,
                    onChanged: state.isSaving
                        ? null
                        : (v) => _toggle('membershipUpdates', v),
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_promotions'),
                    title: 'Deals, Offers & New Launches',
                    subtitle:
                        'Eligible promotional offers, deals of the day, and new launch collections.',
                    value: prefs.promotions,
                    locked: false,
                    onChanged:
                        state.isSaving ? null : (v) => _toggle('promotions', v),
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_announcements'),
                    title: 'Service Announcements',
                    subtitle:
                        'Dark store expansion, holiday dispatch hours, and service notices.',
                    value: prefs.announcements,
                    locked: false,
                    onChanged: state.isSaving
                        ? null
                        : (v) => _toggle('announcements', v),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _SectionCard(
                title: 'Notification Delivery Channels',
                subtitle:
                    'Choose how optional and transactional alerts reach you.',
                children: [
                  _PreferenceRow(
                    tileKey: const Key('pref_push'),
                    title: 'Mobile Push Notifications',
                    subtitle: pushStatus.firebaseConfigured
                        ? 'Receive alerts via Firebase Cloud Messaging on this device.'
                        : 'Saved in account profile; active once Firebase push is provisioned.',
                    value: prefs.push,
                    locked: false,
                    onChanged:
                        state.isSaving ? null : (v) => _toggle('push', v),
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_email'),
                    title: 'Email Notifications',
                    subtitle:
                        'Order receipts, tax invoice alerts, and support ticket updates.',
                    value: prefs.email,
                    locked: false,
                    onChanged:
                        state.isSaving ? null : (v) => _toggle('email', v),
                  ),
                  const Divider(height: 1),
                  _PreferenceRow(
                    tileKey: const Key('pref_sms'),
                    title: 'SMS Alerts',
                    subtitle:
                        'Critical delivery and dispatch SMS alerts when configured.',
                    value: prefs.sms,
                    locked: false,
                    onChanged: state.isSaving ? null : (v) => _toggle('sms', v),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DevicePushStatusCard extends StatelessWidget {
  final PushRegistrationStatus status;
  final VoidCallback onRequestPermission;

  const _DevicePushStatusCard({
    required this.status,
    required this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    final tone = !status.firebaseConfigured
        ? StatusBadgeTone.neutral
        : status.permissionStatus.isGranted
            ? StatusBadgeTone.success
            : StatusBadgeTone.warning;

    final badgeText = !status.firebaseConfigured
        ? 'NOT PROVISIONED'
        : status.permissionStatus.isGranted
            ? 'DEVICE ENABLED'
            : 'PERMISSION NEEDED';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.phonelink_ring_outlined,
                color: AppColors.brandBlue800,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Device Push Permission',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              StatusBadge(label: badgeText, tone: tone),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            !status.firebaseConfigured
                ? 'Firebase Cloud Messaging credentials are not provisioned in this build. In-app Notification Centre and live Socket.IO updates remain active.'
                : status.permissionStatus.isGranted
                    ? 'Device permission is granted (${status.permissionStatus.label}).${status.deviceTokenMasked != null ? ' Registered token: ${status.deviceTokenMasked}' : ''}'
                    : 'Device-level notification permission is currently "${status.permissionStatus.label}". This is separate from your account preferences below.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
          ),
          if (status.firebaseConfigured &&
              !status.permissionStatus.isGranted) ...[
            const SizedBox(height: AppSpacing.md),
            BuildoraOutlinedButton(
              label: 'Enable Device Notifications',
              leadingIcon: Icons.notifications_active_outlined,
              onPressed: onRequestPermission,
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  final Key tileKey;
  final String title;
  final String subtitle;
  final bool value;
  final bool locked;
  final ValueChanged<bool>? onChanged;

  const _PreferenceRow({
    required this.tileKey,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.locked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      key: tileKey,
      value: value,
      onChanged: locked ? null : onChanged,
      activeTrackColor: AppColors.brandBlue800,
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (locked)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: StatusBadge(
                label: 'REQUIRED',
                tone: StatusBadgeTone.info,
                icon: Icons.lock_outline_rounded,
              ),
            ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
      ),
    );
  }
}
