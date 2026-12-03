import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';

class PickupStepperCard extends StatelessWidget {
  final DeliveryRequestEntity assignment;

  const PickupStepperCard({super.key, required this.assignment});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final arrived = assignment.pickup.arrivedAtPickupAt != null;
    final pickedUp = assignment.isPickedUp;
    final cancelled =
        assignment.requestStatus == DeliveryRequestStatus.cancelled;

    final tone = cancelled
        ? AppStatusTone.error
        : pickedUp
            ? AppStatusTone.success
            : arrived
                ? AppStatusTone.warning
                : AppStatusTone.info;
    final statusLabel = cancelled
        ? 'Cancelled'
        : pickedUp
            ? 'Picked Up'
            : arrived
                ? 'Arrived at Pickup'
                : 'En Route to Pickup';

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
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fulfilment: ${assignment.vendorOrderId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppStatusBadge(label: statusLabel, tone: tone),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _StepNode(
                  index: '1',
                  label: 'Assigned',
                  done: !cancelled,
                  active: !arrived && !pickedUp && !cancelled,
                ),
              ),
              const _StepConnector(),
              Expanded(
                child: _StepNode(
                  index: '2',
                  label: 'At Warehouse',
                  done: arrived || pickedUp,
                  active: arrived && !pickedUp && !cancelled,
                ),
              ),
              const _StepConnector(),
              Expanded(
                child: _StepNode(
                  index: '3',
                  label: 'Picked Up',
                  done: pickedUp,
                  active: false,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  final String index;
  final String label;
  final bool done;
  final bool active;

  const _StepNode({
    required this.index,
    required this.label,
    required this.done,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final bg = done
        ? AppColors.safetyGreen
        : active
            ? AppColors.brandOrange500
            : AppColors.surfaceSubtle;
    final fg = done || active ? AppColors.surfaceWhite : AppColors.textMuted;

    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: done
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Text(
                  index,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: done || active ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _StepConnector extends StatelessWidget {
  const _StepConnector();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 2,
      margin: const EdgeInsets.only(bottom: 16),
      color: AppColors.borderLight,
    );
  }
}
