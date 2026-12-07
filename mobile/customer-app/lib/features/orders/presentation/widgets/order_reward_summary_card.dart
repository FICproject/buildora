import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/order_entities.dart';

/// Compact reward points breakdown and 5-state eligibility status card
/// displayed inside My Orders list cards and Order Details screens.
class OrderRewardSummaryCard extends StatelessWidget {
  final String orderNumber;
  final OrderRewardSummary summary;
  final bool compact;

  const OrderRewardSummaryCard({
    super.key,
    required this.orderNumber,
    required this.summary,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!summary.hasRewards || summary.totalRewardPoints <= 0) {
      return const SizedBox.shrink();
    }

    final tone = switch (summary.status) {
      'CREDITED' => StatusBadgeTone.success,
      'ELIGIBLE_FOR_CREDIT' || 'PARTIAL' => StatusBadgeTone.info,
      'DELIVERED_VERIFICATION_PENDING' || 'PENDING' => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };

    final isCredited = summary.status == 'CREDITED';
    final displayPoints =
        isCredited ? summary.creditedRewardPoints : summary.totalRewardPoints;

    return Container(
      key: Key('order_reward_summary_$orderNumber'),
      padding: EdgeInsets.all(compact ? AppSpacing.sm : AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.card_giftcard_rounded,
                size: 16,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Reward Points: $displayPoints pts${isCredited && summary.walletCreditAmountInr > 0 ? ' (${AppConstants.formatInr(summary.walletCreditAmountInr)})' : ''}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF92400E),
                      ),
                ),
              ),
              StatusBadge(
                label: summary.statusLabel,
                tone: tone,
              ),
            ],
          ),
          if (summary.items.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final item in summary.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${item.rewardPointsPerUnit} pts × ${item.quantity} = ${item.totalPoints} pts',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  summary.statusMessage,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: const Color(0xFF92400E),
                        height: 1.3,
                      ),
                ),
              ),
              if (isCredited)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => context.push(RouteNames.wallet),
                  child: const Text(
                    'Wallet →',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
