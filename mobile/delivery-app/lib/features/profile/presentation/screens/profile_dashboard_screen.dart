import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/entities/profile_entities.dart';
import '../providers/profile_providers.dart';

/// Phase 13 Profile & Account Hub (`RoutePaths.profile`).
class ProfileDashboardScreen extends ConsumerStatefulWidget {
  const ProfileDashboardScreen({super.key});

  @override
  ConsumerState<ProfileDashboardScreen> createState() =>
      _ProfileDashboardScreenState();
}

class _ProfileDashboardScreenState extends ConsumerState<ProfileDashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(profileControllerProvider.notifier).initialize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(profileControllerProvider.notifier).refresh(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Logout Securely',
      message:
          'This signs you out of BUILDORA 60 on this device, deregisters push alerts, and clears your encrypted session tokens.',
      confirmLabel: 'Logout',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(authSessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final controller = ref.read(profileControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final snap = state.snapshot;

    return AppScaffold(
      appBar: AppHeader(
        title: 'Partner Profile',
        actions: [
          IconButton(
            key: const Key('profile_refresh_btn'),
            tooltip: 'Refresh Profile',
            onPressed: state.isRefreshing ? null : () => controller.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && snap == null) {
            return const AppLoadingIndicator(
              message: 'Loading partner profile...',
            );
          }
          if (snap == null) {
            return SingleChildScrollView(
              child: ResponsivePadding(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppErrorView(
                      title: 'Unable to Load Profile',
                      message: state.errorMessage ??
                          'Could not retrieve partner details from server.',
                      retryLabel: 'Retry',
                      onRetry: () => controller.initialize(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      key: const Key('profile_logout_btn'),
                      label: 'Logout Securely',
                      variant: AppButtonVariant.outlined,
                      leadingIcon: Icons.logout_rounded,
                      isLoading: auth.isBusy,
                      onPressed:
                          auth.isBusy ? null : () => _confirmLogout(context),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => controller.refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ResponsivePadding(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfileIdentityHeader(
                      snapshot: snap,
                      photoBytes: state.photoBytes,
                      onEditTap: snap.capabilities.canEditProfile
                          ? () => _navigate(context, RoutePaths.profileEdit)
                          : null,
                    ),
                    if (!snap.partner.isOperationalApproved) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AccountRestrictionCard(snapshot: snap),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(title: 'Account & Compliance'),
                    const SizedBox(height: AppSpacing.sm),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _ProfileMenuTile(
                            key: const Key('profile_menu_personal'),
                            icon: Icons.person_outline_rounded,
                            title: 'Personal Information',
                            subtitle:
                                'Name, registered mobile, email & address',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.profilePersonalInfo,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_vehicle'),
                            icon: Icons.local_shipping_outlined,
                            title: 'Vehicle Details',
                            subtitle: snap.vehicleDetails.vehicleLabel ??
                                snap.vehicleDetails.vehicleType ??
                                'Vehicle registration & load capacity',
                            trailingText: snap.vehicleDetails.verificationStatus
                                .replaceAll('_', ' '),
                            onTap: () => _navigate(
                              context,
                              RoutePaths.profileVehicle,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_kyc'),
                            icon: Icons.verified_user_outlined,
                            title: 'KYC & Documents',
                            subtitle:
                                'Identity, driving licence & Admin status',
                            trailingText:
                                snap.kycSummary.kycStatus.replaceAll('_', ' '),
                            onTap: () => _navigate(
                              context,
                              RoutePaths.kycStatus,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_bank'),
                            icon: Icons.account_balance_outlined,
                            title: 'Bank Account Details',
                            subtitle: snap.bankDetails.isRegistered
                                ? '${snap.bankDetails.bankName ?? 'Bank'} · ${snap.bankDetails.accountNumberMasked ?? 'Masked'}'
                                : 'Payout account registration status',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.profileBankAccount,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(title: 'Preferences & Security'),
                    const SizedBox(height: AppSpacing.sm),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _ProfileMenuTile(
                            key: const Key('profile_menu_notifications'),
                            icon: Icons.notifications_active_outlined,
                            title: 'Notification Settings',
                            subtitle:
                                'Alerts, push channels & operational locks',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.notificationPreferences,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_settings'),
                            icon: Icons.tune_rounded,
                            title: 'App Settings',
                            subtitle:
                                'Theme mode, language, app version & legal',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.settings,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_security'),
                            icon: Icons.security_rounded,
                            title: 'Privacy & Security',
                            subtitle:
                                'OTP sign-in, session security & deactivation policy',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.profileSecurity,
                            ),
                          ),
                          const Divider(height: 1),
                          _ProfileMenuTile(
                            key: const Key('profile_menu_support'),
                            icon: Icons.support_agent_outlined,
                            title: 'Help & Support',
                            subtitle: 'FAQs, Knowledge Hub & support tickets',
                            onTap: () => _navigate(
                              context,
                              RoutePaths.support,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      key: const Key('profile_logout_btn'),
                      label: 'Logout Securely',
                      variant: AppButtonVariant.outlined,
                      leadingIcon: Icons.logout_rounded,
                      isLoading: auth.isBusy,
                      onPressed:
                          auth.isBusy ? null : () => _confirmLogout(context),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _navigate(BuildContext context, String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(path);
    }
  }
}

class _ProfileIdentityHeader extends StatelessWidget {
  final PartnerProfileSnapshot snapshot;
  final dynamic photoBytes;
  final VoidCallback? onEditTap;

  const _ProfileIdentityHeader({
    required this.snapshot,
    this.photoBytes,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = snapshot.partner;
    final textTheme = Theme.of(context).textTheme;
    final initials = p.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    final statusTone = switch (p.status.toUpperCase()) {
      'APPROVED' || 'ACTIVE' => AppStatusTone.success,
      'SUSPENDED' || 'REJECTED' => AppStatusTone.error,
      'INACTIVE' || 'PENDING_VERIFICATION' => AppStatusTone.warning,
      _ => AppStatusTone.info,
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.brandBlue100,
                backgroundImage:
                    photoBytes != null ? MemoryImage(photoBytes) : null,
                child: photoBytes == null
                    ? Text(
                        initials.isEmpty ? 'DP' : initials,
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.fullName,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Partner ID: ${p.id}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '+91 ${p.phone}',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if ((p.email ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        p.email!,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onEditTap != null)
                IconButton(
                  key: const Key('profile_header_edit_btn'),
                  tooltip: 'Edit Profile',
                  onPressed: onEditTap,
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              AppStatusBadge(
                label: 'Account: ${p.status.replaceAll('_', ' ')}',
                tone: statusTone,
              ),
              AppStatusBadge(
                label: 'KYC: ${p.kycStatus.replaceAll('_', ' ')}',
                tone: p.kycStatus.toUpperCase() == 'APPROVED' ||
                        p.kycStatus.toUpperCase() == 'VERIFIED'
                    ? AppStatusTone.success
                    : AppStatusTone.warning,
              ),
              AppStatusBadge(
                label: 'Shift: ${p.availabilityStatus}',
                tone: p.availabilityStatus == 'ONLINE'
                    ? AppStatusTone.success
                    : AppStatusTone.neutral,
              ),
              if ((snapshot.vehicleDetails.vehicleLabel ?? '').isNotEmpty)
                AppStatusBadge(
                  label: snapshot.vehicleDetails.vehicleLabel!,
                  tone: AppStatusTone.info,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountRestrictionCard extends StatelessWidget {
  final PartnerProfileSnapshot snapshot;

  const _AccountRestrictionCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final p = snapshot.partner;
    final reason = p.status == 'SUSPENDED'
        ? (p.suspensionReason ??
            'Account suspended by Company Admin. Dispatch eligibility disabled.')
        : (p.rejectionReason ??
            'Complete and get KYC approved to unlock dispatch requests and payouts.');

    return AppCard(
      backgroundColor:
          p.status == 'SUSPENDED' ? AppColors.errorBg : AppColors.warningBg,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.status == 'SUSPENDED'
                ? 'Account Operational Restriction'
                : 'Verification Notice',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.status == 'SUSPENDED'
                      ? AppColors.error
                      : AppColors.warning,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            reason,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailingText;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.brandBlue900),
      title: Text(
        title,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 84),
              child: Text(
                trailingText!,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
