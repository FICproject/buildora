import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/kyc_entities.dart';

/// KYC Introduction view explaining verification purpose, backend-configured document
/// checklist, upload limits, privacy protections, and optional configured SLA.
class KycIntroView extends StatelessWidget {
  final KycRequirementsConfig requirements;
  final VoidCallback onStartVerification;

  const KycIntroView({
    super.key,
    required this.requirements,
    required this.onStartVerification,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppStatusBadge(
                  label: 'BUILDORA 60 • PARTNER VERIFICATION',
                  tone: AppStatusTone.info,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Complete Your Delivery Partner KYC',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Verification confirms your identity, valid driving eligibility, vehicle load capacity for construction materials, and payout bank details before dispatching orders.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (requirements.estimatedProcessingTime != null &&
                    requirements.estimatedProcessingTime!
                        .trim()
                        .isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule_outlined,
                            size: 18, color: AppColors.brandBlue900),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Configured Review Time: ${requirements.estimatedProcessingTime}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.brandBlue900,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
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
                SectionHeader(
                  title: 'Required Documents Checklist',
                  subtitle:
                      'Keep clear ${requirements.uploadLimits.allowedExtensions.map((e) => e.toUpperCase()).join('/')} files ready (max ${requirements.uploadLimits.maxFileSizeMb} MB each)',
                ),
                const SizedBox(height: AppSpacing.md),
                ..._buildChecklistItems(requirements).map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: AppColors.safetyGreen,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            item,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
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
            backgroundColor: AppColors.brandBlue50,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.brandBlue900,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Document Security & Privacy: Sensitive IDs and account numbers are encrypted at rest, masked across app views, and stored in private access-controlled storage — never public URLs.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.brandBlue900,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('kyc_start_btn'),
            label: 'Start Verification',
            leadingIcon: Icons.verified_user_outlined,
            onPressed: onStartVerification,
          ),
        ],
      ),
    );
  }

  List<String> _buildChecklistItems(KycRequirementsConfig cfg) {
    final labels = <String>[];
    for (final doc in cfg.mandatoryDocTypes) {
      labels.add(switch (doc) {
        'PROFILE_PHOTO' => 'Clear Profile Selfie Photo',
        'AADHAAR_FRONT' => 'Aadhaar Card (Front Side)',
        'AADHAAR_BACK' => 'Aadhaar Card (Back Side)',
        'PAN_CARD' => 'PAN Card (10-character Tax ID)',
        'DRIVING_LICENCE_FRONT' =>
          'Valid Driving Licence (Front & Expiry Date)',
        'DRIVING_LICENCE_BACK' => 'Driving Licence (Back Side)',
        'VEHICLE_RC' => 'Vehicle Registration Certificate (RC)',
        'INSURANCE' => 'Vehicle Insurance Policy',
        'POLLUTION_CERTIFICATE' => 'Pollution Under Control (PUC) Certificate',
        'BANK_PROOF' => 'Bank Payout Proof (Cancelled Cheque / Passbook)',
        _ => doc.replaceAll('_', ' '),
      });
    }
    return labels;
  }
}
