import 'package:flutter/material.dart';

import '../../../../core/auth/auth_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';

/// Displays backend-authoritative vendor account lifecycle details, verification flags,
/// rejection notes, and contextual actions cleanly without granting unauthorized access.
class AccountStatusCard extends StatelessWidget {
  const AccountStatusCard({
    super.key,
    required this.vendor,
    this.isRefreshing = false,
    this.onRefreshStatus,
    this.onPrimaryAction,
    this.primaryActionLabel,
    this.onLogout,
  });

  final VendorSessionSummary vendor;
  final bool isRefreshing;
  final VoidCallback? onRefreshStatus;
  final VoidCallback? onPrimaryAction;
  final String? primaryActionLabel;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final tone = switch (vendor.accountStatus) {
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

    final headline = switch (vendor.accountStatus) {
      VendorAccountStatus.draft => 'Registration Draft Saved',
      VendorAccountStatus.pendingReview => 'Application Under Admin Review',
      VendorAccountStatus.needsChanges => 'Resubmission Requested',
      VendorAccountStatus.approved => 'Vendor Account Active',
      VendorAccountStatus.rejected => 'Application Not Approved',
      VendorAccountStatus.suspended ||
      VendorAccountStatus.disabled =>
        'Account Temporarily Restricted',
    };

    final description = switch (vendor.accountStatus) {
      VendorAccountStatus.draft =>
        'Your vendor credentials and saved draft details are preserved. Complete remaining registration steps and Phase 4 KYC verification to submit for review.',
      VendorAccountStatus.pendingReview =>
        'Your application has been submitted to the BUILDORA 60 verification team. Access to operational catalog and order modules unlocks once approved.',
      VendorAccountStatus.needsChanges =>
        'Our compliance team requested updates before approval. Full KYC document review and resubmission tools arrive in Phase 4.',
      VendorAccountStatus.approved =>
        'Your vendor portal account is verified and operational.',
      VendorAccountStatus.rejected =>
        'Your vendor application was rejected during review. Review the details below before appealing or revising in Phase 4.',
      VendorAccountStatus.suspended ||
      VendorAccountStatus.disabled =>
        'This vendor account is currently suspended. Please contact BUILDORA 60 Compliance Support for assistance.',
    };

    return AppCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              StatusBadge(
                label: vendor.rawStatus ?? vendor.accountStatus.displayLabel,
                tone: tone,
              ),
              if (vendor.applicationId != null &&
                  vendor.applicationId!.isNotEmpty)
                Text(
                  vendor.applicationId!,
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            headline,
            style: AppTextStyles.titleLarge.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _InfoRow(
                  label: 'Vendor ID',
                  value: vendor.vendorId,
                ),
                if (vendor.businessName != null &&
                    vendor.businessName!.isNotEmpty)
                  _InfoRow(
                    label: 'Business Name',
                    value: vendor.businessName!,
                  ),
                if (vendor.storeName != null && vendor.storeName!.isNotEmpty)
                  _InfoRow(
                    label: 'Store Name',
                    value: vendor.storeName!,
                  ),
                if (vendor.email != null && vendor.email!.isNotEmpty)
                  _InfoRow(
                    label: 'Email',
                    value:
                        '${vendor.email!} ${vendor.isEmailVerified ? '(Verified)' : ''}',
                  ),
                if (vendor.phone != null && vendor.phone!.isNotEmpty)
                  _InfoRow(
                    label: 'Mobile',
                    value:
                        '${vendor.phone!} ${vendor.isPhoneVerified ? '(Verified)' : ''}',
                  ),
              ],
            ),
          ),
          if (vendor.rejectionReason != null &&
              vendor.rejectionReason!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Review Notes',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    vendor.rejectionReason!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (onPrimaryAction != null &&
              primaryActionLabel != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: primaryActionLabel!,
              onPressed: onPrimaryAction,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              if (onRefreshStatus != null)
                Expanded(
                  child: AppButton(
                    label: 'Refresh Status',
                    variant: AppButtonVariant.outline,
                    icon: Icons.refresh_rounded,
                    isLoading: isRefreshing,
                    onPressed: onRefreshStatus,
                  ),
                ),
              if (onRefreshStatus != null && onLogout != null)
                const SizedBox(width: AppSpacing.sm),
              if (onLogout != null)
                Expanded(
                  child: AppButton(
                    label: 'Sign Out',
                    variant: AppButtonVariant.danger,
                    icon: Icons.logout_rounded,
                    onPressed: onLogout,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
