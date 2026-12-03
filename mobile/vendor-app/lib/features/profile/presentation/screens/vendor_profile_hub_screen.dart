import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/models/vendor_profile_models.dart';
import '../providers/profile_controller.dart';

class VendorProfileHubScreen extends ConsumerStatefulWidget {
  const VendorProfileHubScreen({super.key});

  @override
  ConsumerState<VendorProfileHubScreen> createState() =>
      _VendorProfileHubScreenState();
}

class _VendorProfileHubScreenState
    extends ConsumerState<VendorProfileHubScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(profileControllerProvider.notifier).loadAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(profileControllerProvider);
    final ctrl = ref.read(profileControllerProvider.notifier);
    final profile = state.profile;

    ref.listen<String?>(
      profileControllerProvider.select((s) => s.feedbackMessage),
      (_, next) {
        if (next != null && next.isNotEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(next)));
          ctrl.clearMessages();
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Profile & KYC'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(RoutePaths.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: state.isLoading && profile == null
          ? const Center(child: CircularProgressIndicator())
          : profile == null
              ? Center(
                  child: Padding(
                    padding: AppSpacing.screenPadding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 40,
                          color: AppColors.danger,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.errorMessage ??
                              'Unable to load your business profile.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => ctrl.loadAll(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ctrl.loadAll(isRefresh: true),
                  child: ListView(
                    padding: AppSpacing.screenPadding,
                    children: <Widget>[
                      _HeaderCard(profile: profile),
                      if (profile.isRestricted ||
                          (profile.resubmissionReason?.isNotEmpty ?? false) ||
                          (profile.rejectionReason?.isNotEmpty ?? false) ||
                          (profile.suspendedReason?.isNotEmpty ??
                              false)) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        _LifecycleNoticeBanner(profile: profile),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      _QuickActionsRow(
                        canEdit: !profile.isRestricted,
                        onEdit: () =>
                            context.push(RoutePaths.businessProfileEdit),
                        onKyc: () =>
                            context.push(RoutePaths.businessProfileKyc),
                        onWarehouses: () => context.push(RoutePaths.warehouses),
                        onBank: () => context.push(RoutePaths.earnings),
                        onSettings: () => context.push(RoutePaths.settings),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _SectionTitle(
                              title: 'Personal & Contact Details',
                              actionLabel:
                                  profile.isRestricted ? null : 'Edit Info',
                              onAction: profile.isRestricted
                                  ? null
                                  : () => context
                                      .push(RoutePaths.businessProfileEdit),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _InfoRow(
                              label: 'Authorized Contact',
                              value: profile.ownerName.isNotEmpty
                                  ? profile.ownerName
                                  : 'Not set',
                            ),
                            _InfoRow(
                              label: 'Business Email',
                              value: profile.email,
                              trailing: StatusBadge(
                                label: profile.isEmailVerified
                                    ? 'Verified'
                                    : 'Unverified',
                                tone: profile.isEmailVerified
                                    ? StatusTone.success
                                    : StatusTone.warning,
                              ),
                            ),
                            _InfoRow(
                              label: 'Mobile Number',
                              value: profile.phone,
                              trailing: StatusBadge(
                                label: profile.isPhoneVerified
                                    ? 'Verified'
                                    : 'Unverified',
                                tone: profile.isPhoneVerified
                                    ? StatusTone.success
                                    : StatusTone.warning,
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
                            const _SectionTitle(
                              title: 'Business Registration & Address',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _InfoRow(
                              label: 'Store Display Name',
                              value: profile.storeName.isNotEmpty
                                  ? profile.storeName
                                  : 'Not set',
                            ),
                            _InfoRow(
                              label: 'Legal Entity Name',
                              value: profile.legalName.isNotEmpty
                                  ? profile.legalName
                                  : 'Not set',
                            ),
                            if (profile.businessRegistrationType.isNotEmpty)
                              _InfoRow(
                                label: 'Constitution Type',
                                value: profile.businessRegistrationType,
                              ),
                            if (profile.yearOfEstablishment.isNotEmpty)
                              _InfoRow(
                                label: 'Established Year',
                                value: profile.yearOfEstablishment,
                              ),
                            if (profile.website.isNotEmpty)
                              _InfoRow(
                                label: 'Website',
                                value: profile.website,
                              ),
                            _InfoRow(
                              label: 'Registered Address',
                              value: profile.address.formattedSummary.isNotEmpty
                                  ? profile.address.formattedSummary
                                  : 'Not recorded',
                            ),
                            if (profile.description.isNotEmpty)
                              _InfoRow(
                                label: 'Capabilities',
                                value: profile.description,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _SectionTitle(
                              title: 'Tax & KYC Verification',
                              actionLabel: 'Open KYC Vault',
                              onAction: () =>
                                  context.push(RoutePaths.businessProfileKyc),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _InfoRow(
                              label: 'GST Status',
                              value: _formatTaxStatus(profile.gstStatus),
                            ),
                            _InfoRow(
                              label: profile.gstStatus == 'APPLIED'
                                  ? 'GST App Ref'
                                  : 'GSTIN',
                              value: profile.gstStatus == 'REGISTERED'
                                  ? (profile.gstin.isNotEmpty
                                      ? profile.gstin
                                      : 'Not Provided')
                                  : profile.gstStatus == 'APPLIED'
                                      ? (profile.gstApplicationNumber.isNotEmpty
                                          ? profile.gstApplicationNumber
                                          : 'Not Provided')
                                      : 'Not Applicable',
                            ),
                            _InfoRow(
                              label: 'PAN (Masked)',
                              value: profile.panMasked.isNotEmpty
                                  ? profile.panMasked
                                  : 'Not Provided',
                            ),
                            _InfoRow(
                              label: 'Aadhaar (Masked)',
                              value: profile.aadhaarMasked.isNotEmpty
                                  ? profile.aadhaarMasked
                                  : 'Not Provided',
                            ),
                            _InfoRow(
                              label: 'MSME / Udyam',
                              value: profile.msmeStatus == 'REGISTERED'
                                  ? (profile.udyamNumber.isNotEmpty
                                      ? profile.udyamNumber
                                      : 'Registered')
                                  : _formatTaxStatus(profile.msmeStatus),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${profile.kycDocumentsCount} KYC document(s) uploaded'
                              '${profile.kycPendingRequestsCount > 0 ? ' · ${profile.kycPendingRequestsCount} pending request(s)' : ''}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _BankSummaryCard(
                        bank: profile.bankDetails,
                        onOpenPayments: () => context.push(RoutePaths.earnings),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _WarehousesSummaryCard(
                        warehouses: profile.warehouses,
                        fallbackAddress: profile.address.formattedSummary,
                        onManageWarehouses: () =>
                            context.push(RoutePaths.warehouses),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () => _confirmSignOut(context),
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.danger,
                        ),
                        label: const Text(
                          'Sign Out',
                          style: TextStyle(color: AppColors.danger),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.danger),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text(
          'Sign out of this device and clear local authentication tokens?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authSessionProvider.notifier).signOut();
    }
  }

  String _formatTaxStatus(String status) {
    return switch (status) {
      'REGISTERED' => 'Registered',
      'APPLIED' => 'Applied',
      _ => 'Not Registered',
    };
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.profile});

  final VendorProfileDetails profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasLogo =
        profile.logoUrl != null && profile.logoUrl!.trim().isNotEmpty;
    final displayTitle = profile.storeName.isNotEmpty
        ? profile.storeName
        : (profile.legalName.isNotEmpty ? profile.legalName : 'Vendor Store');
    final initial = displayTitle.substring(0, 1).toUpperCase();

    final tone = switch (profile.accountStatus) {
      VendorAccountStatus.approved => StatusTone.success,
      VendorAccountStatus.pendingReview ||
      VendorAccountStatus.draft =>
        StatusTone.warning,
      VendorAccountStatus.needsChanges => StatusTone.info,
      VendorAccountStatus.rejected ||
      VendorAccountStatus.suspended ||
      VendorAccountStatus.disabled =>
        StatusTone.danger,
    };

    return AppCard(
      elevated: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: colors.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasLogo
                ? Image.network(
                    profile.logoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Text(
                        initial,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      initial,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(displayTitle, style: theme.textTheme.titleLarge),
                if (profile.legalName.isNotEmpty &&
                    profile.legalName != displayTitle) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(profile.legalName, style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    StatusBadge(
                      label: profile.accountStatus.displayLabel,
                      tone: tone,
                    ),
                    if (profile.applicationId != null &&
                        profile.applicationId!.isNotEmpty)
                      Text(
                        'ID: ${profile.applicationId}',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleNoticeBanner extends StatelessWidget {
  const _LifecycleNoticeBanner({required this.profile});

  final VendorProfileDetails profile;

  @override
  Widget build(BuildContext context) {
    final reason = profile.suspendedReason ??
        profile.rejectionReason ??
        profile.resubmissionReason ??
        'This vendor account has compliance restrictions.';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color:
            profile.isRestricted ? AppColors.dangerSoft : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: (profile.isRestricted ? AppColors.danger : AppColors.warning)
              .withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline_rounded,
            color: profile.isRestricted ? AppColors.danger : AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              reason,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.canEdit,
    required this.onEdit,
    required this.onKyc,
    required this.onWarehouses,
    required this.onBank,
    required this.onSettings,
  });

  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onKyc;
  final VoidCallback onWarehouses;
  final VoidCallback onBank;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        if (canEdit)
          FilledButton.tonalIcon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit Profile'),
          ),
        FilledButton.tonalIcon(
          onPressed: onKyc,
          icon: const Icon(Icons.verified_user_outlined, size: 18),
          label: const Text('KYC Vault'),
        ),
        OutlinedButton.icon(
          onPressed: onWarehouses,
          icon: const Icon(Icons.warehouse_outlined, size: 18),
          label: const Text('Warehouses'),
        ),
        OutlinedButton.icon(
          onPressed: onBank,
          icon: const Icon(Icons.account_balance_outlined, size: 18),
          label: const Text('Bank & Payouts'),
        ),
        OutlinedButton.icon(
          onPressed: onSettings,
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('App Settings'),
        ),
      ],
    );
  }
}

class _BankSummaryCard extends StatelessWidget {
  const _BankSummaryCard({
    required this.bank,
    required this.onOpenPayments,
  });

  final VendorBankAccountSummary bank;
  final VoidCallback onOpenPayments;

  @override
  Widget build(BuildContext context) {
    final tone = switch (bank.verificationStatus) {
      'VERIFIED' => StatusTone.success,
      'REJECTED' => StatusTone.danger,
      _ => StatusTone.warning,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionTitle(
            title: 'Settlement Bank Account',
            actionLabel: 'Manage in Payments',
            onAction: onOpenPayments,
          ),
          const SizedBox(height: AppSpacing.xs),
          StatusBadge(
            label: switch (bank.verificationStatus) {
              'VERIFIED' => 'Bank Verified',
              'REJECTED' => 'Bank Rejected',
              _ => 'Pending Verification',
            },
            tone: tone,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!bank.hasDetails)
            Text(
              'No settlement bank details recorded yet.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else ...<Widget>[
            _InfoRow(
              label: 'Beneficiary',
              value: bank.accountHolderName,
            ),
            _InfoRow(
              label: 'Bank',
              value: '${bank.bankName} (${bank.accountType})',
            ),
            _InfoRow(
              label: 'Account No.',
              value: bank.accountNumberMasked,
            ),
            _InfoRow(
              label: 'IFSC Code',
              value: bank.ifsc,
            ),
          ],
          if (bank.verificationStatus == 'REJECTED' &&
              (bank.rejectionReason?.isNotEmpty ?? false)) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Rejection Reason: ${bank.rejectionReason}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.danger,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarehousesSummaryCard extends StatelessWidget {
  const _WarehousesSummaryCard({
    required this.warehouses,
    required this.fallbackAddress,
    required this.onManageWarehouses,
  });

  final List<VendorWarehouseSummary> warehouses;
  final String fallbackAddress;
  final VoidCallback onManageWarehouses;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionTitle(
            title: 'Warehouses & Dispatch Hubs',
            actionLabel: 'Manage Warehouses',
            onAction: onManageWarehouses,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (warehouses.isEmpty)
            Text(
              fallbackAddress.isNotEmpty
                  ? 'Registered pickup address: $fallbackAddress'
                  : 'No dispatch warehouses added yet.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            ...warehouses.map(
              (wh) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.warehouse_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                wh.name,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              if (wh.isPrimary)
                                const StatusBadge(
                                  label: 'Default',
                                  tone: StatusTone.info,
                                ),
                              if (!wh.isActive)
                                const StatusBadge(
                                  label: 'Inactive',
                                  tone: StatusTone.neutral,
                                ),
                            ],
                          ),
                          if (wh.formattedAddress.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              wh.formattedAddress,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '—',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
