import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../kyc/presentation/providers/kyc_status_controller.dart';
import '../../../kyc/presentation/providers/kyc_wizard_controller.dart';
import '../../../kyc/presentation/widgets/vendor_kyc_section_widget.dart';
import '../widgets/account_status_card.dart';
import '../widgets/vendor_auth_layout.dart';

/// Displays backend-authoritative application status (`DRAFT`, `SUBMITTED`,
/// `UNDER_REVIEW`, `RESUBMISSION_REQUIRED`) and live KYC document compliance tracking.
class ApplicationStatusScreen extends ConsumerStatefulWidget {
  const ApplicationStatusScreen({super.key});

  @override
  ConsumerState<ApplicationStatusScreen> createState() =>
      _ApplicationStatusScreenState();
}

class _ApplicationStatusScreenState
    extends ConsumerState<ApplicationStatusScreen> {
  final TextEditingController _resubmitNotesController =
      TextEditingController();
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: false);
    });
  }

  @override
  void dispose() {
    _resubmitNotesController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    try {
      await ref
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: true);
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _resubmit() async {
    await ref
        .read(kycStatusControllerProvider.notifier)
        .resubmitApplication(notes: _resubmitNotesController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final vendor = ref.watch(authSessionProvider).vendor;
    if (vendor == null) {
      return const SizedBox.shrink();
    }

    final kycStatusState = ref.watch(kycStatusControllerProvider);

    final primaryActionLabel = switch (vendor.accountStatus) {
      VendorAccountStatus.draft =>
        (vendor.registrationStep >= 4 || vendor.kycDocuments.isNotEmpty)
            ? 'Continue KYC Verification'
            : 'Start Business KYC Verification',
      VendorAccountStatus.needsChanges => 'Edit Business & KYC Details',
      _ => null,
    };

    return VendorAuthLayout(
      title: 'Application Status',
      subtitle: 'Live verification state synced from BUILDORA 60',
      badgeIcon: Icons.verified_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AccountStatusCard(
            vendor: vendor,
            isRefreshing: _isRefreshing,
            onRefreshStatus: _refresh,
            primaryActionLabel: primaryActionLabel,
            onPrimaryAction: primaryActionLabel == null
                ? null
                : () {
                    if (vendor.accountStatus.isDraft) {
                      context.go(RoutePaths.kycIntro);
                    } else {
                      ref
                          .read(kycWizardControllerProvider.notifier)
                          .initialize(initialStep: 4);
                      context.go('${RoutePaths.kycWizard}?step=4');
                    }
                  },
            onLogout: () => ref.read(authSessionProvider.notifier).signOut(),
          ),
          if (vendor.accountStatus ==
              VendorAccountStatus.needsChanges) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Resubmit Corrected Application',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'After replacing flagged KYC documents or editing business details, submit optional notes for the Admin Compliance Desk.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    label: 'Clarification Notes for Admin (Optional)',
                    controller: _resubmitNotesController,
                    maxLines: 2,
                    hintText:
                        'E.g. Uploaded clear GST REG-06 PDF and updated IFSC',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Resubmit for Admin Review',
                    icon: Icons.send_rounded,
                    isLoading: kycStatusState.isResubmitting,
                    onPressed: kycStatusState.isResubmitting ? null : _resubmit,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const VendorKycSectionWidget(),
        ],
      ),
    );
  }
}

/// Displays backend rejection notes (`REJECTED`), flagged documents, and formal resubmission workflow.
class RejectionDetailsScreen extends ConsumerStatefulWidget {
  const RejectionDetailsScreen({super.key});

  @override
  ConsumerState<RejectionDetailsScreen> createState() =>
      _RejectionDetailsScreenState();
}

class _RejectionDetailsScreenState
    extends ConsumerState<RejectionDetailsScreen> {
  final TextEditingController _clarificationController =
      TextEditingController();
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: false);
    });
  }

  @override
  void dispose() {
    _clarificationController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    try {
      await ref
          .read(kycStatusControllerProvider.notifier)
          .refreshAll(refreshAuthProfile: true);
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _resubmitApplication() async {
    final ok = await ref
        .read(kycStatusControllerProvider.notifier)
        .resubmitApplication(notes: _clarificationController.text.trim());
    if (ok && mounted) {
      context.go(RoutePaths.applicationStatus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendor = ref.watch(authSessionProvider).vendor;
    if (vendor == null) {
      return const SizedBox.shrink();
    }

    final kycStatusState = ref.watch(kycStatusControllerProvider);

    return VendorAuthLayout(
      title: 'Application Rejected',
      subtitle: 'Correct rejected KYC items before resubmitting to Compliance',
      badgeIcon: Icons.report_problem_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AccountStatusCard(
            vendor: vendor,
            isRefreshing: _isRefreshing,
            onRefreshStatus: _refresh,
            primaryActionLabel: 'Edit Business & KYC Details',
            onPrimaryAction: () {
              ref
                  .read(kycWizardControllerProvider.notifier)
                  .initialize(initialStep: 4);
              context.go('${RoutePaths.kycWizard}?step=4');
            },
            onLogout: () => ref.read(authSessionProvider.notifier).signOut(),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Resubmit After Corrections',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  '• Review Admin rejection remarks on individual documents below.\n'
                  '• Replace rejected documents or edit business/bank information.\n'
                  '• Add clarification notes below and tap Resubmit Application.',
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: 'Clarification Notes for Compliance Team',
                  controller: _clarificationController,
                  maxLines: 3,
                  hintText:
                      'Describe the corrections made (e.g. re-uploaded readable PAN & GST REG-06)',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Resubmit Application',
                  icon: Icons.send_rounded,
                  isLoading: kycStatusState.isResubmitting,
                  onPressed: kycStatusState.isResubmitting
                      ? null
                      : _resubmitApplication,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const VendorKycSectionWidget(),
        ],
      ),
    );
  }
}

/// Displays restricted access details (`SUSPENDED` / `DISABLED`) with compliance escalation.
class AccountRestrictedScreen extends ConsumerStatefulWidget {
  const AccountRestrictedScreen({super.key});

  @override
  ConsumerState<AccountRestrictedScreen> createState() =>
      _AccountRestrictedScreenState();
}

class _AccountRestrictedScreenState
    extends ConsumerState<AccountRestrictedScreen> {
  bool _isRefreshing = false;

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    try {
      await ref.read(authSessionProvider.notifier).refreshVendorProfile();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendor = ref.watch(authSessionProvider).vendor;
    if (vendor == null) {
      return const SizedBox.shrink();
    }

    return VendorAuthLayout(
      title: 'Account Restricted',
      subtitle: 'Access to supplier operations is currently frozen',
      badgeIcon: Icons.shield_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AccountStatusCard(
            vendor: vendor,
            isRefreshing: _isRefreshing,
            onRefreshStatus: _refresh,
            onLogout: () => ref.read(authSessionProvider.notifier).signOut(),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Merchant Compliance Desk',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Toll-Free Helpline: 1800-60-BUILD (1800-602-8453)\n'
                  'Compliance Email: compliance@buildora.in',
                  style: AppTextStyles.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
