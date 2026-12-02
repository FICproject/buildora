import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/vendor_app_bar.dart';
import '../../../../core/widgets/vendor_logo.dart';
import '../../../auth/data/models/auth_models.dart';
import '../../data/models/kyc_models.dart';
import '../providers/kyc_wizard_controller.dart';
import '../widgets/kyc_step_indicator.dart';

class KycIntroScreen extends ConsumerWidget {
  const KycIntroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vendor = ref.watch(authSessionProvider).vendor;
    final wizardState = ref.watch(kycWizardControllerProvider);
    final hasProgress =
        (vendor?.registrationStep ?? 1) > 1 || wizardState.documents.isNotEmpty;
    final selectedRegType = VendorBusinessRegistrationType.values.firstWhere(
      (e) => e.apiValue == wizardState.businessRegistrationType,
      orElse: () => VendorBusinessRegistrationType.proprietorship,
    );

    final requiredChecklist = <_ChecklistItem>[
      const _ChecklistItem(
        title: 'Owner Aadhaar Card & Number',
        subtitle:
            '12-digit Aadhaar ID + PDF/Image scan for proprietor/authorized signatory.',
        mandatory: true,
      ),
      const _ChecklistItem(
        title: 'PAN Card (Individual / Entity)',
        subtitle: '10-character PAN identifier + clear PAN document copy.',
        mandatory: true,
      ),
      _ChecklistItem(
        title: 'Business Registration Proof (${selectedRegType.label})',
        subtitle:
            'Trade License, Shop & Establishment, LLP Agreement, or Certificate of Incorporation.',
        mandatory: true,
      ),
      _ChecklistItem(
        title: 'GST Registration Certificate (Form REG-06)',
        subtitle: wizardState.gstStatus == VendorGstStatus.notRegistered
            ? 'Exempt if business is not GST-registered.'
            : 'Mandatory for GST-registered suppliers (15-digit GSTIN + certificate).',
        mandatory: wizardState.gstStatus == VendorGstStatus.registered,
      ),
      const _ChecklistItem(
        title: 'Cancelled Cheque / Bank Passbook',
        subtitle:
            'Matches beneficiary name, account number & IFSC for payout settlements.',
        mandatory: true,
      ),
      const _ChecklistItem(
        title: 'MSME / Udyam Certificate',
        subtitle: 'Required only if registered under MSME Udyam.',
        mandatory: false,
      ),
    ];

    return Scaffold(
      appBar: VendorAppBar(
        title: 'Vendor KYC & Verification',
        subtitle: vendor?.businessName ?? 'BUILDORA 60 Supplier Onboarding',
        actions: <Widget>[
          IconButton(
            tooltip: 'Application Status',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () => context.go(RoutePaths.applicationStatus),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authSessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const VendorLogo(size: 40),
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          'Complete Business KYC to Unlock Selling on BUILDORA 60',
                          style: AppTextStyles.headlineMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'All construction material & hardware suppliers undergo KYC and bank settlement verification before listing SKUs, fulfilling hyperlocal orders, or receiving payouts. Submitted records are reviewed exclusively by the authorized BUILDORA Compliance Admin team.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (vendor?.applicationId != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          StatusBadge(
                            label: 'Application ID: ${vendor!.applicationId}',
                            tone: StatusTone.brand,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Required Document Checklist',
                          style: AppTextStyles.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Accepted formats: PDF, JPG, JPEG, PNG, or WEBP (up to 5 MB per file).',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ...requiredChecklist.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  item.mandatory
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 20,
                                  color: item.mandatory
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.title,
                                        style: AppTextStyles.labelLarge,
                                      ),
                                      Text(
                                        item.subtitle,
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                        const Text(
                          '5-Step Verification Journey',
                          style: AppTextStyles.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ...kycWizardSteps.map(
                          (step) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: <Widget>[
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: AppColors.primarySoft,
                                  child: Text(
                                    '${step.stepNumber}',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    step.fullTitle,
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.infoSoft,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 20,
                          color: AppColors.info,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Sensitive identifiers (Aadhaar, PAN, GSTIN, Bank Account) are encrypted in transit and masked in UI summaries. Documents are stored in private role-restricted storage.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: hasProgress
                        ? 'Resume KYC Verification'
                        : 'Start KYC Verification',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () {
                      ref.read(kycWizardControllerProvider.notifier).initialize(
                            initialStep: (vendor?.registrationStep ?? 1) >= 4
                                ? vendor!.registrationStep
                                : 1,
                          );
                      context.go(RoutePaths.kycWizard);
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Jump to KYC & Bank Documents (Step 4)',
                    variant: AppButtonVariant.outline,
                    onPressed: () {
                      ref
                          .read(kycWizardControllerProvider.notifier)
                          .initialize(initialStep: 4);
                      context.go('${RoutePaths.kycWizard}?step=4');
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChecklistItem {
  const _ChecklistItem({
    required this.title,
    required this.subtitle,
    required this.mandatory,
  });

  final String title;
  final String subtitle;
  final bool mandatory;
}
