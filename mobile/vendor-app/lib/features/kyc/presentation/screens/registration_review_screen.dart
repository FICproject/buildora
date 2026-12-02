import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/vendor_app_bar.dart';
import '../../../auth/presentation/widgets/auth_alert_banner.dart';
import '../../domain/kyc_validators.dart';
import '../providers/kyc_wizard_controller.dart';

class RegistrationReviewScreen extends ConsumerStatefulWidget {
  const RegistrationReviewScreen({super.key});

  @override
  ConsumerState<RegistrationReviewScreen> createState() =>
      _RegistrationReviewScreenState();
}

class _RegistrationReviewScreenState
    extends ConsumerState<RegistrationReviewScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(kycWizardControllerProvider.notifier).initialize();
    });
  }

  Future<void> _submit() async {
    final result = await ref
        .read(kycWizardControllerProvider.notifier)
        .submitApplication();
    if (result != null && mounted) {
      context.go(RoutePaths.applicationStatus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(kycWizardControllerProvider);
    final controller = ref.read(kycWizardControllerProvider.notifier);

    return Scaffold(
      appBar: VendorAppBar(
        title: 'Review & Submit KYC',
        subtitle: 'Confirm every detail before Admin verification',
        leading: IconButton(
          tooltip: 'Back to Bank & Consent',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('${RoutePaths.kycWizard}?step=5'),
        ),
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
                  if (state.errorMessage != null) ...<Widget>[
                    AuthAlertBanner(
                      message: state.errorMessage!,
                      isError: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _ReviewSectionCard(
                    title: '1. Owner & Contact Details',
                    onEdit: () => context.go(
                      '${RoutePaths.kycWizard}?step=1&returnTo=review',
                    ),
                    rows: <_ReviewRow>[
                      _ReviewRow('Owner Name', state.ownerName),
                      _ReviewRow('Email', state.email),
                      _ReviewRow('Mobile', '+91 ${state.phone}'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ReviewSectionCard(
                    title: '2. Business Profile',
                    onEdit: () => context.go(
                      '${RoutePaths.kycWizard}?step=2&returnTo=review',
                    ),
                    rows: <_ReviewRow>[
                      _ReviewRow('Legal Name', state.legalBusinessName),
                      _ReviewRow('Store Name', state.storeName),
                      _ReviewRow('Business Type', state.businessType),
                      _ReviewRow(
                        'Constitution',
                        state.businessRegistrationType,
                      ),
                      if (state.logoUrl.isNotEmpty)
                        const _ReviewRow('Business Logo', 'Uploaded'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ReviewSectionCard(
                    title: '3. Address & Dispatch Locations',
                    onEdit: () => context.go(
                      '${RoutePaths.kycWizard}?step=3&returnTo=review',
                    ),
                    rows: <_ReviewRow>[
                      _ReviewRow('Address', state.completeAddress),
                      _ReviewRow(
                        'City / District',
                        '${state.city}, ${state.district}',
                      ),
                      _ReviewRow(
                        'State / PIN',
                        '${state.state} - ${state.pincode}',
                      ),
                      _ReviewRow(
                        'Dispatch Locations',
                        state.warehouses.isEmpty
                            ? 'Default registered address hub'
                            : state.warehouses
                                .map((w) => w.warehouseName)
                                .join(', '),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ReviewSectionCard(
                    title: '4. Tax, Identity & KYC Documents',
                    onEdit: () => context.go(
                      '${RoutePaths.kycWizard}?step=4&returnTo=review',
                    ),
                    rows: <_ReviewRow>[
                      _ReviewRow(
                        'Aadhaar (Masked)',
                        KycValidators.maskAadhaar(state.aadhaarNumber),
                      ),
                      _ReviewRow(
                        'PAN (Masked)',
                        KycValidators.maskPan(state.pan),
                      ),
                      _ReviewRow('GST Status', state.gstStatus.label),
                      if (state.gstin.isNotEmpty)
                        _ReviewRow('GSTIN', state.gstin),
                      _ReviewRow('MSME Status', state.msmeStatus.label),
                      if (state.udyamNumber.isNotEmpty)
                        _ReviewRow('Udyam No', state.udyamNumber),
                    ],
                    extraFooter: state.documents.isEmpty
                        ? Text(
                            'No KYC documents uploaded yet.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.danger,
                            ),
                          )
                        : Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: state.documents
                                .map(
                                  (doc) => StatusBadge(
                                    label: '${doc.title}: ${doc.fileName}',
                                    tone: doc.isRejected
                                        ? StatusTone.danger
                                        : StatusTone.success,
                                  ),
                                )
                                .toList(growable: false),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ReviewSectionCard(
                    title: '5. Bank Settlement Details',
                    onEdit: () => context.go(
                      '${RoutePaths.kycWizard}?step=5&returnTo=review',
                    ),
                    rows: <_ReviewRow>[
                      _ReviewRow('Account Holder', state.accountHolderName),
                      _ReviewRow('Bank Name', state.bankName),
                      _ReviewRow(
                        'Account Number',
                        KycValidators.maskBankAccount(state.accountNumber),
                      ),
                      _ReviewRow('IFSC', state.ifsc),
                      _ReviewRow('Account Type', state.accountType.label),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: state.reviewConfirmed,
                          onChanged: (val) =>
                              controller.setReviewConfirmed(val ?? false),
                          title: const Text(
                            'I declare that all business, identity, tax, and bank details entered above are genuine and belong to my authorized enterprise. I understand that KYC approval is solely conducted by authorized BUILDORA Compliance Administrators.',
                          ),
                        ),
                        if (state.fieldErrors['reviewConfirmed'] != null)
                          Text(
                            state.fieldErrors['reviewConfirmed']!,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.danger,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Submit Application for Admin Verification',
                    icon: Icons.verified_user_outlined,
                    isLoading: state.isSubmitting,
                    onPressed: state.isSubmitting ? null : _submit,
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

class _ReviewRow {
  const _ReviewRow(this.label, this.value);

  final String label;
  final String value;
}

class _ReviewSectionCard extends StatelessWidget {
  const _ReviewSectionCard({
    required this.title,
    required this.onEdit,
    required this.rows,
    this.extraFooter,
  });

  final String title;
  final VoidCallback onEdit;
  final List<_ReviewRow> rows;
  final Widget? extraFooter;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(title, style: AppTextStyles.titleMedium)),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Edit'),
              ),
            ],
          ),
          const Divider(),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 132,
                    child: Text(
                      r.label,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.value.isEmpty ? '—' : r.value,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (extraFooter != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            extraFooter!,
          ],
        ],
      ),
    );
  }
}
