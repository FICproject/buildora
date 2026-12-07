import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';
import 'order_reward_summary_card.dart';

/// Compact mobile-first summary card for My Orders list.
/// Displays the parent order with clear multi-vendor badge & Track / View Details CTAs.
class OrderSummaryCard extends StatelessWidget {
  final CustomerOrderEntity order;
  final VoidCallback onViewDetails;
  final VoidCallback onTrackOrder;

  const OrderSummaryCard({
    super.key,
    required this.order,
    required this.onViewDetails,
    required this.onTrackOrder,
  });

  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  Widget build(BuildContext context) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final extraCount = order.items.length > 1 ? order.items.length - 1 : 0;

    return Container(
      key: Key('order_card_${order.orderNumber}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${order.orderNumber}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandBlue900,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(order.createdAt),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              StatusBadge.fromStatus(order.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OrderThumbnail(imageUrl: firstItem?.imageUrl ?? ''),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstItem != null
                          ? (extraCount > 0
                              ? '${firstItem.name} + $extraCount more item(s)'
                              : firstItem.name)
                          : 'Construction Material Order',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${order.totalQuantity} qty',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const Text(
                          '•',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                        Text(
                          order.primaryVendorLabel,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.brandBlue700,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ],
                    ),
                    if (order.estimatedDeliveryTime != null &&
                        order.estimatedDeliveryTime!.trim().isNotEmpty &&
                        !order.isTerminalState) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: AppColors.brandOrange600,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'ETA: ${order.estimatedDeliveryTime}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.brandOrange700,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppConstants.formatInr(order.grandTotal),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 2),
                  StatusBadge.fromStatus(order.paymentStatus),
                ],
              ),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  BuildoraButton(
                    key: Key('order_track_btn_${order.orderNumber}'),
                    label: 'Track Order',
                    variant: BuildoraButtonVariant.secondary,
                    fullWidth: false,
                    height: 36,
                    onPressed: onTrackOrder,
                  ),
                  BuildoraButton(
                    key: Key('order_details_btn_${order.orderNumber}'),
                    label: 'Details',
                    variant: BuildoraButtonVariant.navy,
                    fullWidth: false,
                    height: 36,
                    onPressed: onViewDetails,
                  ),
                ],
              ),
            ],
          ),
          if (order.rewardSummary.hasRewards &&
              order.rewardSummary.totalRewardPoints > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            OrderRewardSummaryCard(
              orderNumber: order.orderNumber,
              summary: order.rewardSummary,
              compact: true,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _dateFmt.format(dt);
  }
}

class _OrderThumbnail extends StatelessWidget {
  final String imageUrl;

  const _OrderThumbnail({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: BuildoraNetworkImage(
        imageUrl: imageUrl,
        width: 58,
        height: 58,
      ),
    );
  }
}
