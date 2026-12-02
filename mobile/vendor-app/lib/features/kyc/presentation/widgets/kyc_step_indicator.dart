import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';

class KycStepMeta {
  const KycStepMeta({
    required this.stepNumber,
    required this.shortLabel,
    required this.fullTitle,
  });

  final int stepNumber;
  final String shortLabel;
  final String fullTitle;
}

const List<KycStepMeta> kycWizardSteps = <KycStepMeta>[
  KycStepMeta(
    stepNumber: 1,
    shortLabel: 'Personal',
    fullTitle: 'Personal & Owner Contact',
  ),
  KycStepMeta(
    stepNumber: 2,
    shortLabel: 'Business',
    fullTitle: 'Business Profile & Brand',
  ),
  KycStepMeta(
    stepNumber: 3,
    shortLabel: 'Address',
    fullTitle: 'Address & Dispatch Locations',
  ),
  KycStepMeta(
    stepNumber: 4,
    shortLabel: 'Tax & KYC',
    fullTitle: 'Identity, Tax & Registrations',
  ),
  KycStepMeta(
    stepNumber: 5,
    shortLabel: 'Bank & Terms',
    fullTitle: 'Bank Settlement & Consent',
  ),
];

class KycStepIndicator extends StatelessWidget {
  const KycStepIndicator({
    super.key,
    required this.currentStep,
    this.onStepSelected,
  });

  final int currentStep;
  final ValueChanged<int>? onStepSelected;

  @override
  Widget build(BuildContext context) {
    final activeMeta = kycWizardSteps.firstWhere(
      (s) => s.stepNumber == currentStep,
      orElse: () => kycWizardSteps.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Step $currentStep of 5 · ${activeMeta.fullTitle}',
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
            Text(
              '${((currentStep / 5) * 100).round()}%',
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: List<Widget>.generate(kycWizardSteps.length, (index) {
            final meta = kycWizardSteps[index];
            final isDone = meta.stepNumber < currentStep;
            final isActive = meta.stepNumber == currentStep;
            final canTap =
                onStepSelected != null && meta.stepNumber <= currentStep;

            return Expanded(
              child: InkWell(
                onTap: canTap ? () => onStepSelected!(meta.stepNumber) : null,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    children: <Widget>[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 6,
                        decoration: BoxDecoration(
                          color: isDone
                              ? AppColors.success
                              : isActive
                                  ? AppColors.primary
                                  : AppColors.border,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusFull,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meta.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 11,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
                          color: isActive
                              ? AppColors.primary
                              : isDone
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
