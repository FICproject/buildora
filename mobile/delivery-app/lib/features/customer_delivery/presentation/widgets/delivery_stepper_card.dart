import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class DeliveryStepperCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;

  const DeliveryStepperCard({super.key, required this.assignment});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pickedUp = assignment.isPickedUp;
    final ofd = assignment.isOutForDelivery;
    final otpDone = assignment.deliveryVerification.otpVerified ||
        !assignment.deliveryVerification.otpRequired ||
        assignment.isDelivered;
    final delivered = assignment.isDelivered;
    final failed = assignment.isDeliveryFailed;
    final cancelled =
        assignment.requestStatus == DeliveryRequestStatus.cancelled;

    final statusLabel = cancelled
        ? 'CANCELLED'
        : failed
            ? 'FAILED ATTEMPT'
            : delivered
                ? 'DELIVERED'
                : ofd
                    ? 'OUT FOR DELIVERY'
                    : pickedUp
                        ? 'PICKED UP'
                        : 'AWAITING PICKUP';

    final statusTone = cancelled || failed
        ? AppStatusTone.error
        : delivered
            ? AppStatusTone.success
            : AppStatusTone.info;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${assignment.orderNumber}',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fulfilment ${assignment.vendorOrderId} • ${assignment.vendorName}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppStatusBadge(label: statusLabel, tone: statusTone),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _StepChip(label: '1. Picked Up', done: pickedUp),
              _StepChip(label: '2. Out for Delivery', done: ofd),
              _StepChip(label: '3. OTP Verified', done: otpDone),
              _StepChip(
                label: failed ? '4. Failed Attempt' : '4. Delivered',
                done: delivered,
                error: failed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  final String label;
  final bool done;
  final bool error;

  const _StepChip({
    required this.label,
    required this.done,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = error
        ? AppColors.errorBg
        : done
            ? AppColors.successBg
            : AppColors.surfaceSubtle;
    final fg = error
        ? AppColors.error
        : done
            ? AppColors.safetyGreenDark
            : AppColors.textMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
