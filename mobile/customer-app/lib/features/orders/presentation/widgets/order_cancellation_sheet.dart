import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';
import '../providers/order_providers.dart';

/// Backend-verified pre-dispatch cancellation workflow modal.
class OrderCancellationSheet extends ConsumerStatefulWidget {
  final String orderIdOrNumber;
  final void Function(CustomerOrderEntity cancelledOrder) onCancelled;

  const OrderCancellationSheet({
    super.key,
    required this.orderIdOrNumber,
    required this.onCancelled,
  });

  @override
  ConsumerState<OrderCancellationSheet> createState() =>
      _OrderCancellationSheetState();
}

class _OrderCancellationSheetState
    extends ConsumerState<OrderCancellationSheet> {
  final TextEditingController _commentsController = TextEditingController();
  String? _selectedReasonCode;
  String? _selectedReasonLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(orderCancellationProvider.notifier)
            .checkEligibility(widget.orderIdOrNumber);
      }
    });
  }

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  Future<void> _submitCancel() async {
    final code = _selectedReasonCode;
    final label = _selectedReasonLabel;
    if (code == null || label == null) return;

    final updated =
        await ref.read(orderCancellationProvider.notifier).confirmCancellation(
              idOrNumber: widget.orderIdOrNumber,
              reasonCode: code,
              reasonLabel: label,
              comments: _commentsController.text,
            );
    if (!mounted) return;
    if (updated != null) {
      Navigator.of(context).pop();
      widget.onCancelled(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cancelState = ref.watch(orderCancellationProvider);
    final elig = cancelState.eligibility;

    if (elig != null &&
        _selectedReasonCode == null &&
        elig.allowedReasons.isNotEmpty) {
      _selectedReasonCode = elig.allowedReasons.first.code;
      _selectedReasonLabel = elig.allowedReasons.first.label;
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cancel Order #${widget.orderIdOrNumber}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (cancelState.isCheckingEligibility) ...[
                const ShimmerBox(height: 80),
                const SizedBox(height: AppSpacing.md),
                const ShimmerBox(height: 120),
              ] else if (elig == null) ...[
                Text(
                  cancelState.errorMessage ??
                      'Unable to verify order cancellation eligibility.',
                  style: const TextStyle(color: AppColors.error),
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraButton(
                  label: 'Retry Check',
                  variant: BuildoraButtonVariant.outline,
                  onPressed: () => ref
                      .read(orderCancellationProvider.notifier)
                      .checkEligibility(widget.orderIdOrNumber),
                ),
              ] else if (!elig.canCancel) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Text(
                    elig.blockingReason ??
                        'Cancellation is no longer permitted at this fulfilment stage.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraButton(
                  label: 'Close',
                  variant: BuildoraButtonVariant.navy,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ] else ...[
                if (elig.willRefund)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue50,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(color: AppColors.brandBlue100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estimated Refund: ${AppConstants.formatInr(elig.totalRefund)}',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        if (elig.walletRefund > 0)
                          Text(
                            '• Buildora Cash Wallet: ${AppConstants.formatInr(elig.walletRefund)} (instant credit)',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (elig.gatewayRefund > 0)
                          Text(
                            '• Original Payment Method (Razorpay): ${AppConstants.formatInr(elig.gatewayRefund)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Select Cancellation Reason',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final reason in elig.allowedReasons)
                  InkWell(
                    onTap: () => setState(() {
                      _selectedReasonCode = reason.code;
                      _selectedReasonLabel = reason.label;
                    }),
                    borderRadius: AppRadius.smAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            _selectedReasonCode == reason.code
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: _selectedReasonCode == reason.code
                                ? AppColors.brandBlue900
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              reason.label,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                BuildoraTextField(
                  label: 'Additional Comments (Optional)',
                  hint: 'Share helpful context for the supplier...',
                  controller: _commentsController,
                  maxLines: 2,
                ),
                if (cancelState.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    cancelState.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                BuildoraButton(
                  key: const Key('confirm_order_cancel_btn'),
                  label: 'Confirm Order Cancellation',
                  variant: BuildoraButtonVariant.brandOrange,
                  isLoading: cancelState.isSubmitting,
                  onPressed:
                      _selectedReasonCode != null && !cancelState.isSubmitting
                          ? _submitCancel
                          : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
