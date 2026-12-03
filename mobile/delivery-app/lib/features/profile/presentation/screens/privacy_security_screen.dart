import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../providers/profile_providers.dart';
import '../widgets/legal_policy_sheet.dart';

/// Phase 13 Privacy, Security & Account Lifecycle (`RoutePaths.profileSecurity`).
class PrivacySecurityScreen extends ConsumerStatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  ConsumerState<PrivacySecurityScreen> createState() =>
      _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends ConsumerState<PrivacySecurityScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(profileControllerProvider.notifier);
      if (ref.read(profileControllerProvider).snapshot == null) {
        ctrl.initialize();
      }
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Logout from Current Device',
      message:
          'Revokes refresh token on backend, clears encrypted session keys, and stops background push alerts on this device.',
      confirmLabel: 'Logout Securely',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(authSessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final auth = ref.watch(authSessionProvider);
    final snap = state.snapshot;
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      appBar: const AppHeader(title: 'Privacy & Security'),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading security settings...',
            );
          }

          final sec = snap?.security;
          final cap = snap?.capabilities;

          return SingleChildScrollView(
            child: ResponsivePadding(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Authentication & Credentials',
                          trailing: AppStatusBadge(
                            label: (sec?.isPhoneVerified ?? true)
                                ? 'OTP Verified'
                                : 'OTP Pending',
                            tone: AppStatusTone.success,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Authentication Method: Mobile OTP Verification (+91 ${snap?.partner.phone ?? auth.phone ?? '--'})',
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Password login and password changes are not enabled on Delivery Partner accounts. Every sign-in uses encrypted OTP challenge verification and device-keystore JWT tokens.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if ((sec?.lastLoginAt ?? '').isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Last Sign-In: ${DateTimeUtils.formatDateTime(sec!.lastLoginAt)}',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Active Sessions'),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'This session runs on your current device using encrypted refresh tokens. Multi-device session listing and remote logout-all endpoints are not yet configured on the backend.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          key: const Key('security_logout_btn'),
                          label: 'Logout from Current Device',
                          variant: AppButtonVariant.outlined,
                          leadingIcon: Icons.logout_rounded,
                          isLoading: auth.isBusy,
                          onPressed: auth.isBusy ? null : _confirmLogout,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.privacy_tip_outlined,
                              color: AppColors.brandBlue900),
                          title: const Text('Privacy Policy'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showPartnerLegalSheet(
                            context,
                            title: 'BUILDORA 60 Privacy Policy',
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.gavel_rounded,
                              color: AppColors.brandBlue900),
                          title: const Text('Terms & Conditions'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showPartnerLegalSheet(
                            context,
                            title: 'Delivery Partner Terms & Conditions',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    backgroundColor: AppColors.surfaceSubtle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Account Deactivation & Deletion Policy',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          (cap?.deactivationPolicyNotice ?? '').isNotEmpty
                              ? cap!.deactivationPolicyNotice
                              : 'Self-service deactivation or permanent deletion is not supported directly in the app. Active deliveries and financial settlement obligations must settle cleanly before Company Admin marks an account INACTIVE.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          key: const Key('security_request_deactivation_btn'),
                          label: 'Request Account Deactivation via Support',
                          variant: AppButtonVariant.outlined,
                          leadingIcon: Icons.support_agent_outlined,
                          onPressed: () => GoRouter.maybeOf(context)
                              ?.push(RoutePaths.createSupportTicket),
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
