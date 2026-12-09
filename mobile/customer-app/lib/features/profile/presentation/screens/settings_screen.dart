import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../navigation/presentation/providers/navigation_providers.dart';
import '../providers/profile_providers.dart';

/// Account Settings & Privacy Screen (`RouteNames.settings`).
/// Integrates Appearance preferences, Notification Settings (Phase 14),
/// Security & Dual-OTP Mobile Change, Legal/Privacy policies, Help & Support,
/// and Secure Logout / Account Deletion dependency notice.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Sign Out',
      message:
          'Are you sure you want to sign out of BUILDORA 60? Your session tokens will be cleared from this device.',
      confirmLabel: 'Sign Out',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(authFoundationProvider.notifier).logout();
    ref.read(authDraftProvider.notifier).resetAll();
    if (!context.mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: 'Signed out. Continuing in Guest Mode.',
      tone: BuildoraFeedbackTone.info,
    );
    ref.read(selectedNavTabProvider.notifier).setTab(4);
    context.go(RouteNames.account);
  }

  void _showAccountDeletionPolicySheet(BuildContext context) {
    BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Account Deactivation & Retention',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StatusBadge(
            label: 'SELF-SERVICE PENDING BACKEND API',
            tone: StatusBadgeTone.warning,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Direct self-service account deletion is not currently enabled on the BUILDORA 60 customer API.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'To protect tax compliance and dispute history, completed orders, payment records, and GST invoices are retained even if an account is deactivated by an administrator. You may submit an official account review request to our Support team.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  height: 1.45,
                ),
          ),
          const SizedBox(height: AppSpacing.lg),
          BuildoraPrimaryButton(
            key: const Key('account_deletion_support_btn'),
            label: 'Request Support Review',
            leadingIcon: Icons.support_agent_rounded,
            onPressed: () {
              Navigator.of(context).pop();
              context.push('${RouteNames.supportNewTicket}?category=ACCOUNT');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final shell = ref.watch(appShellProvider);
    final profile = ref.watch(customerProfileProvider).profile;

    return Scaffold(
      key: const Key('settings_screen_root'),
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: ResponsiveContainer(
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // A. Personal Preferences
                _SettingsSectionCard(
                  title: 'Personal Preferences',
                  subtitle: 'Customize app appearance and delivery zone.',
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'App Appearance',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SegmentedButton<ThemeMode>(
                            key: const Key('settings_theme_segmented'),
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light'),
                                icon: Icon(Icons.light_mode_outlined, size: 16),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                                icon: Icon(Icons.dark_mode_outlined, size: 16),
                              ),
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('System'),
                                icon: Icon(Icons.settings_suggest_outlined,
                                    size: 16),
                              ),
                            ],
                            selected: {themeMode},
                            onSelectionChanged: (sel) {
                              if (sel.isNotEmpty) {
                                ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(sel.first);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const ListTile(
                      key: Key('settings_language_tile'),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.brandBlue50,
                        child: Icon(Icons.translate_rounded,
                            color: AppColors.brandBlue900, size: 18),
                      ),
                      title: Text('Language Preference'),
                      subtitle:
                          Text('English (India) — Default storefront language'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_addresses_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandOrange50,
                        child: Icon(Icons.location_on_outlined,
                            color: AppColors.brandOrange700, size: 18),
                      ),
                      title: const Text('Saved Delivery Addresses'),
                      subtitle:
                          Text('Active zone: ${shell.pincode} • ${shell.city}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.addresses),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // B. Notification Settings (Phase 14 integration)
                _SettingsSectionCard(
                  title: 'Notification Settings',
                  subtitle:
                      'Manage order, payment, membership & promotional alerts.',
                  children: [
                    ListTile(
                      key: const Key('settings_notification_prefs_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandBlue50,
                        child: Icon(Icons.notifications_active_outlined,
                            color: AppColors.brandBlue900, size: 18),
                      ),
                      title: const Text('Notification Preferences'),
                      subtitle: const Text(
                          'Configure Push, SMS, Email & promotional alerts'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(RouteNames.notificationPreferences),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_notifications_history_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.surfaceSubtle,
                        child: Icon(Icons.inbox_outlined,
                            color: AppColors.brandBlue800, size: 18),
                      ),
                      title: const Text('Notification Centre'),
                      subtitle:
                          const Text('View all recent account notifications'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.notifications),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // C. Security Settings
                _SettingsSectionCard(
                  title: 'Security & Access',
                  subtitle:
                      'Passwordless Mobile OTP protection & verified phone management.',
                  children: [
                    ListTile(
                      key: const Key('settings_otp_status_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandBlue50,
                        child: Icon(Icons.verified_user_outlined,
                            color: AppColors.brandBlue900, size: 18),
                      ),
                      title: const Text('Mobile OTP Authentication'),
                      subtitle: Text(
                        profile != null && profile.phone.isNotEmpty
                            ? 'Protected with OTP (+91 ${profile.phone}). Passwords & biometrics are not used.'
                            : 'Your account uses verified Mobile OTP authentication.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_change_phone_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandOrange50,
                        child: Icon(Icons.phonelink_lock_rounded,
                            color: AppColors.brandOrange700, size: 18),
                      ),
                      title: const Text('Change Registered Mobile Number'),
                      subtitle: const Text(
                          'Dual-OTP security verification & change audit logs'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.changePhone),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_edit_profile_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.surfaceSubtle,
                        child: Icon(Icons.badge_outlined,
                            color: AppColors.brandBlue800, size: 18),
                      ),
                      title: const Text('Edit Personal & GST Information'),
                      subtitle: const Text('Name, email, photo & tax details'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.editProfile),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // D. Help, Support & Privacy Policies
                _SettingsSectionCard(
                  title: 'Help, Support & Privacy',
                  subtitle:
                      'Official policies, data usage details, and customer support.',
                  children: [
                    ListTile(
                      key: const Key('settings_help_centre_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandOrange50,
                        child: Icon(Icons.help_outline_rounded,
                            color: AppColors.brandOrange700, size: 18),
                      ),
                      title: const Text('Help Centre & FAQs'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.helpCentre),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_support_tickets_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.brandBlue50,
                        child: Icon(Icons.confirmation_number_outlined,
                            color: AppColors.brandBlue900, size: 18),
                      ),
                      title: const Text('My Support Tickets'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.supportTickets),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_contact_support_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.surfaceSubtle,
                        child: Icon(Icons.support_agent_rounded,
                            color: AppColors.brandBlue800, size: 18),
                      ),
                      title: const Text('Contact Support'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(RouteNames.support),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_privacy_policy_tile'),
                      leading: const Icon(Icons.privacy_tip_outlined,
                          color: AppColors.brandBlue800),
                      title: const Text('Privacy Policy'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(RouteNames.legalPolicyPage('privacy')),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_terms_tile'),
                      leading: const Icon(Icons.gavel_outlined,
                          color: AppColors.brandBlue800),
                      title: const Text('Terms & Conditions'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(RouteNames.legalPolicyPage('terms')),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('settings_data_usage_tile'),
                      leading: const Icon(Icons.shield_outlined,
                          color: AppColors.brandBlue800),
                      title: const Text('Data Usage & Retention Info'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context
                          .push(RouteNames.legalPolicyPage('data-usage')),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // E. Session & Account Deactivation
                _SettingsSectionCard(
                  title: 'Account Actions',
                  subtitle: 'Session control and account deactivation policy.',
                  children: [
                    ListTile(
                      key: const Key('settings_account_deletion_tile'),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.warningBg,
                        child: Icon(Icons.person_off_outlined,
                            color: AppColors.warning, size: 18),
                      ),
                      title: const Text('Account Deactivation & Deletion'),
                      subtitle: const Text(
                          'View retention policy or request admin review'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showAccountDeletionPolicySheet(context),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: BuildoraOutlinedButton(
                        key: const Key('settings_sign_out_btn'),
                        label: 'Sign Out',
                        leadingIcon: Icons.logout_rounded,
                        onPressed: () => _handleLogout(context, ref),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _SettingsSectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: AppRadius.xlAll,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    style: Theme.of(context).textTheme.bodySmall,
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
