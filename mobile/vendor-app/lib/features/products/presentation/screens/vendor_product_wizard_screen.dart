import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../data/models/product_models.dart';
import '../providers/product_providers.dart';
import '../providers/product_wizard_controller.dart';
import '../widgets/wizard_step_sections.dart';

class VendorProductWizardScreen extends ConsumerStatefulWidget {
  const VendorProductWizardScreen({
    super.key,
    this.productId,
  });

  final String? productId;

  @override
  ConsumerState<VendorProductWizardScreen> createState() =>
      _VendorProductWizardScreenState();
}

class _VendorProductWizardScreenState
    extends ConsumerState<VendorProductWizardScreen> {
  static const List<String> _stepTitles = <String>[
    '1. Basic Info',
    '2. Specs & Variants',
    '3. Price & Stock',
    '4. Media & Policy',
    '5. Review',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(productWizardControllerProvider(widget.productId).notifier)
          .initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = productWizardControllerProvider(widget.productId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    ref.listen<VendorProductMutationResult?>(
      provider.select((s) => s.submissionResult),
      (_, result) {
        if (result != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.message)),
          );
          context.pop(result.product);
        }
      },
    );

    final title = state.isEditMode
        ? (state.isRejectedResubmission
            ? 'Fix & Resubmit Product'
            : 'Edit Product')
        : 'Add New Product';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.surface,
        actions: <Widget>[
          if (!state.isApprovedRevisionEdit)
            TextButton(
              onPressed: state.isSubmitting || !state.isInitialized
                  ? null
                  : () => controller.saveDraft(),
              child: const Text('Save Draft'),
            ),
        ],
      ),
      body: state.isLoadingInit && !state.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: <Widget>[
                _buildStepBar(state, controller),
                if (state.isRejectedResubmission &&
                    (state.existingProduct?.rejectionReason ?? '').isNotEmpty)
                  _buildRejectionNotice(
                    state.existingProduct!.rejectionReason!,
                  ),
                if (state.errorMessage != null)
                  Container(
                    width: double.infinity,
                    color: AppColors.dangerSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: _buildCurrentStepBody(state, controller),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: !state.isInitialized
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: <Widget>[
                    if (state.currentStep > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: state.isSubmitting
                              ? null
                              : () =>
                                  controller.goToStep(state.currentStep - 1),
                          child: const Text('Previous'),
                        ),
                      ),
                    if (state.currentStep > 0)
                      const SizedBox(width: AppSpacing.sm),
                    if (state.currentStep < 4)
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: state.isSubmitting
                              ? null
                              : () =>
                                  controller.goToStep(state.currentStep + 1),
                          child: const Text('Continue'),
                        ),
                      )
                    else
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: state.isSubmitting
                              ? null
                              : () => controller.submitForApproval(),
                          icon: state.isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            state.isRejectedResubmission
                                ? 'Resubmit for Approval'
                                : (state.isApprovedRevisionEdit
                                    ? 'Submit Revision'
                                    : 'Submit for Approval'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStepBar(
    ProductWizardState state,
    ProductWizardController controller,
  ) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List<Widget>.generate(_stepTitles.length, (index) {
            final isCurrent = state.currentStep == index;
            final isCompleted = index < state.currentStep;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: ChoiceChip(
                label: Text(_stepTitles[index]),
                selected: isCurrent,
                avatar: isCompleted
                    ? const Icon(Icons.check_circle_rounded,
                        size: 16, color: AppColors.success)
                    : null,
                selectedColor: AppColors.primarySoft,
                labelStyle: AppTextStyles.caption.copyWith(
                  color:
                      isCurrent ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) => controller.goToStep(index),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildRejectionNotice(String reason) {
    return Container(
      width: double.infinity,
      color: AppColors.dangerSoft,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.error_outline_rounded,
              size: 18, color: AppColors.danger),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Admin Rejection Reason: $reason',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepBody(
    ProductWizardState state,
    ProductWizardController controller,
  ) {
    switch (state.currentStep) {
      case 0:
        return WizardStep1BasicInfo(state: state, controller: controller);
      case 1:
        return WizardStep2AttributesVariants(
          state: state,
          controller: controller,
        );
      case 2:
        return WizardStep3PricingAndStock(
          state: state,
          controller: controller,
        );
      case 3:
        return WizardStep4MediaContentPolicy(
          state: state,
          controller: controller,
        );
      default:
        return WizardStep5PreviewAndSubmit(
          state: state,
          controller: controller,
        );
    }
  }
}
