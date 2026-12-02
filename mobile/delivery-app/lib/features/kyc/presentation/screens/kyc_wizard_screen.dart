import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/widgets/buildora_delivery_logo.dart';
import '../providers/kyc_providers.dart';
import '../widgets/bank_details_step.dart';
import '../widgets/driving_licence_step.dart';
import '../widgets/identity_documents_step.dart';
import '../widgets/kyc_intro_view.dart';
import '../widgets/kyc_review_step.dart';
import '../widgets/personal_information_step.dart';
import '../widgets/vehicle_information_step.dart';

/// Multi-step Delivery Partner KYC Onboarding & Resubmission Wizard.
class KycWizardScreen extends ConsumerStatefulWidget {
  final bool skipIntro;

  const KycWizardScreen({super.key, this.skipIntro = false});

  @override
  ConsumerState<KycWizardScreen> createState() => _KycWizardScreenState();
}

class _KycWizardScreenState extends ConsumerState<KycWizardScreen> {
  final _stepFormKeys = List.generate(5, (_) => GlobalKey<FormState>());
  final ScrollController _scrollController = ScrollController();

  static const List<String> _stepTitles = [
    'Personal Info',
    'Identity Docs',
    'Driving Licence',
    'Vehicle Info',
    'Bank Payout',
    'Review & Submit',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(kycWorkflowControllerProvider.notifier)
          .loadKyc(forceShowWizard: widget.skipIntro);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _handleNext() async {
    final kycState = ref.read(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final snap = kycState.snapshot;
    final visibleSteps = <int>[
      0,
      1,
      if (snap?.requirements.drivingLicenceRequired ?? true) 2,
      3,
      if (snap?.requirements.bankDetailsRequired ?? true) 4,
      5,
    ];
    final step = visibleSteps.contains(kycState.currentStep)
        ? kycState.currentStep
        : visibleSteps.first;
    final visibleIdx = visibleSteps.indexOf(step);

    if (step < 5) {
      final formValid = _stepFormKeys[step].currentState?.validate() ?? true;
      if (!formValid) return;

      if (step == 3 && kycState.form.vehicleType.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select your vehicle class.')),
        );
        return;
      }

      final ok = await controller.saveCurrentDraft(advanceToNextStep: false);
      if (ok) {
        if (visibleIdx + 1 < visibleSteps.length) {
          controller.setStep(visibleSteps[visibleIdx + 1]);
        }
        _scrollToTop();
      }
    } else {
      final ok = await controller.submitFinalKyc();
      if (ok && mounted) {
        context.go(RoutePaths.accountStatus);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kycState = ref.watch(kycWorkflowControllerProvider);
    final controller = ref.read(kycWorkflowControllerProvider.notifier);
    final auth = ref.watch(authSessionProvider);
    final snap = kycState.snapshot;

    return AppScaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: BuildoraDeliveryLogo(markSize: 28, showPartnerBadge: true),
        ),
        actions: [
          IconButton(
            key: const Key('kyc_status_shortcut_btn'),
            tooltip: 'KYC Status',
            onPressed: () => context.push(RoutePaths.kycStatus),
            icon: const Icon(Icons.fact_check_outlined),
          ),
          IconButton(
            key: const Key('kyc_logout_btn'),
            tooltip: 'Logout',
            onPressed: auth.isBusy
                ? null
                : () => ref.read(authSessionProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (kycState.isLoading && snap == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap == null) {
            return AppErrorView(
              title: 'Unable to Load KYC Profile',
              message: kycState.errorMessage ??
                  'Check your connection and retry loading your verification status.',
              retryLabel: 'Retry',
              onRetry: () => controller.loadKyc(),
            );
          }

          if (kycState.showIntro) {
            return KycIntroView(
              requirements: snap.requirements,
              onStartVerification: controller.startVerificationFromIntro,
            );
          }

          final allowEdit = snap.canEdit;
          final allowRemoveDraft = snap.kycStatus == 'NOT_STARTED' ||
              snap.kycStatus == 'NOT_SUBMITTED' ||
              snap.kycStatus == 'DRAFT';
          final visibleSteps = <int>[
            0,
            1,
            if (snap.requirements.drivingLicenceRequired) 2,
            3,
            if (snap.requirements.bankDetailsRequired) 4,
            5,
          ];
          final step = visibleSteps.contains(kycState.currentStep)
              ? kycState.currentStep
              : visibleSteps.first;
          final visibleIndex = visibleSteps.indexOf(step);
          final totalSteps = visibleSteps.length;

          return Column(
            children: [
              Container(
                color: AppColors.surfaceWhite,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Step ${visibleIndex + 1} of $totalSteps: ${_stepTitles[step]}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brandBlue900,
                                ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          '${(((visibleIndex + 1) / totalSteps) * 100).round()}%',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (visibleIndex + 1) / totalSteps,
                        minHeight: 7,
                        backgroundColor: AppColors.surfaceSubtle,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(visibleSteps.length, (vIdx) {
                          final stepId = visibleSteps[vIdx];
                          final active = stepId == step;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              key: Key('kyc_step_chip_$stepId'),
                              label:
                                  Text('${vIdx + 1}. ${_stepTitles[stepId]}'),
                              selected: active,
                              onSelected: (_) {
                                controller.setStep(stepId);
                                _scrollToTop();
                              },
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (snap.rejectionReason != null &&
                          snap.rejectionReason!.trim().isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            'Admin Rejection Note: ${snap.rejectionReason}',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                      ],
                      if (kycState.errorMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            kycState.errorMessage!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                      ],
                      if (kycState.successMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.safetyGreenBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            kycState.successMessage!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.safetyGreenDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                      ],
                      switch (step) {
                        0 => PersonalInformationStep(
                            key: ValueKey('${snap.partnerId}_step_0'),
                            formKey: _stepFormKeys[0],
                            allowEdit: allowEdit,
                          ),
                        1 => IdentityDocumentsStep(
                            key: ValueKey('${snap.partnerId}_step_1'),
                            formKey: _stepFormKeys[1],
                            allowEdit: allowEdit,
                            allowRemoveDraft: allowRemoveDraft,
                          ),
                        2 => DrivingLicenceStep(
                            key: ValueKey('${snap.partnerId}_step_2'),
                            formKey: _stepFormKeys[2],
                            allowEdit: allowEdit,
                            allowRemoveDraft: allowRemoveDraft,
                          ),
                        3 => VehicleInformationStep(
                            key: ValueKey('${snap.partnerId}_step_3'),
                            formKey: _stepFormKeys[3],
                            allowEdit: allowEdit,
                            allowRemoveDraft: allowRemoveDraft,
                          ),
                        4 => BankDetailsStep(
                            key: ValueKey('${snap.partnerId}_step_4'),
                            formKey: _stepFormKeys[4],
                            allowEdit: allowEdit,
                            allowRemoveDraft: allowRemoveDraft,
                          ),
                        _ => KycReviewStep(
                            key: ValueKey('${snap.partnerId}_step_5'),
                            allowEdit: allowEdit,
                            allowRemoveDraft: allowRemoveDraft,
                          ),
                      },
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceWhite,
                    border:
                        Border(top: BorderSide(color: AppColors.borderLight)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (visibleIndex > 0) ...[
                            Expanded(
                              child: AppButton(
                                key: const Key('kyc_back_btn'),
                                label: 'Back',
                                variant: AppButtonVariant.outlined,
                                onPressed: (kycState.isSavingDraft ||
                                        kycState.isSubmitting)
                                    ? null
                                    : () {
                                        controller.setStep(
                                            visibleSteps[visibleIndex - 1]);
                                        _scrollToTop();
                                      },
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              key: Key(step == 5
                                  ? 'kyc_submit_btn'
                                  : 'kyc_next_btn'),
                              label: step == 5
                                  ? 'Submit KYC for Verification'
                                  : 'Save & Continue',
                              isLoading: kycState.isSavingDraft ||
                                  kycState.isSubmitting,
                              onPressed: (!allowEdit ||
                                      kycState.isSavingDraft ||
                                      kycState.isSubmitting)
                                  ? null
                                  : _handleNext,
                            ),
                          ),
                        ],
                      ),
                      if (step < 5 && allowEdit) ...[
                        const SizedBox(height: AppSpacing.xs),
                        TextButton(
                          key: const Key('kyc_save_draft_btn'),
                          onPressed: kycState.isSavingDraft
                              ? null
                              : () => controller.saveCurrentDraft(
                                    advanceToNextStep: false,
                                  ),
                          child: const Text('Save Draft'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
