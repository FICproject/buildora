import 'package:flutter/material.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/cart_entities.dart';
import 'cart_charge_info_modals.dart';

/// Displays backend-calculated cart summary cleanly distinguishing estimated
/// totals from confirmed checkout payable totals.
class CartPriceSummaryCard extends StatelessWidget {
  final CartPriceSummary summary;
  final bool hasBlockingIssues;
  final bool isGuest;
  final double freeDeliveryThreshold;
  final bool unloadingRequired;
  final String? appliedCouponCode;
  final String? gstin;
  final VoidCallback? onCheckoutHook;
  final VoidCallback? onQuickCheckout;

  const CartPriceSummaryCard({
    super.key,
    required this.summary,
    required this.hasBlockingIssues,
    required this.isGuest,
    this.freeDeliveryThreshold = 1000,
    this.unloadingRequired = false,
    this.appliedCouponCode,
    this.gstin,
    this.onCheckoutHook,
    this.onQuickCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final totalSavings = summary.mrpSavings + summary.itemDiscount;

    return AnimatedSize(
      duration: reduceMotion ? Duration.zero : BuildoraMotion.normal,
      curve: Curves.easeOutCubic,
      child: Container(
        key: const Key('cart_price_summary_card'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cart Price Summary',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            _SummaryRow(
              label:
                  'Item Subtotal (${summary.itemCount} ${summary.itemCount == 1 ? 'unit' : 'units'})',
              value: AppConstants.formatInr(summary.subtotal),
            ),
            if (summary.itemDiscount > 0) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              _SummaryRow(
                label: 'Bulk / Tier Discounts',
                value: '-${AppConstants.formatInr(summary.itemDiscount)}',
                valueColor: AppColors.success,
              ),
            ],
            if (summary.mrpSavings > 0) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              _SummaryRow(
                label: 'Savings vs MRP',
                value: '-${AppConstants.formatInr(summary.mrpSavings)}',
                valueColor: AppColors.success,
              ),
            ],
            _SummaryRow(
              label: 'Estimated Handling Charges',
              value: AppConstants.formatInr(summary.handlingFee),
              onInfoTap: () => BuildoraHandlingChargeDialog.show(context),
              infoButtonKey: const Key('cart_handling_info_btn'),
            ),
            if (summary.handlingFee == 0) const SizedBox(height: 0),
            if (summary.gstTotal > 0) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              _SummaryRow(
                label: 'Included GST Estimate',
                value: AppConstants.formatInr(summary.gstTotal),
                valueColor: AppColors.textSecondary,
              ),
            ],
            if (unloadingRequired) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              const _SummaryRow(
                label: 'Site Gate Unloading Support',
                value: 'Validated at checkout',
                valueColor: AppColors.brandBlue700,
              ),
            ],
            if (appliedCouponCode != null && appliedCouponCode!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              _SummaryRow(
                label: 'Promo Coupon ($appliedCouponCode)',
                value: 'Applied',
                valueColor: AppColors.success,
              ),
            ],
            if (gstin != null && gstin!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              _SummaryRow(
                label: 'Tax Invoice GSTIN',
                value: gstin!,
                valueColor: AppColors.actionGreen,
              ),
            ],
            const SizedBox(height: AppSpacing.xs + 2),
            _SummaryRow(
              label: 'Delivery Charges',
              value: summary.deliveryFee != null
                  ? AppConstants.formatInr(summary.deliveryFee!)
                  : 'Calculated at checkout',
              valueColor: AppColors.brandBlue700,
              onInfoTap: () => BuildoraDeliveryChargeDialog.show(
                context,
                freeThreshold: freeDeliveryThreshold,
              ),
              infoButtonKey: const Key('cart_delivery_info_btn'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Divider(height: 1, color: AppColors.border),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Estimated Total',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                      ),
                      Text(
                        'Excl. checkout delivery & coupons',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AnimatedSwitcher(
                  duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                  child: Text(
                    AppConstants.formatInr(summary.estimatedTotal),
                    key: ValueKey<double>(summary.estimatedTotal),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.brandBlue900,
                        ),
                  ),
                ),
              ],
            ),
            if (totalSavings > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: AppRadius.smAll,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      size: 15,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'You save ${AppConstants.formatInr(totalSavings)} on catalogue prices.',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.success,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (summary.estimatedRewardPoints > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                key: const Key('cart_estimated_reward_points_banner'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: AppRadius.smAll,
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.stars_rounded,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estimated Reward Points: +${summary.estimatedRewardPoints} pts',
                            style:
                                Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: const Color(0xFF92400E),
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                          Text(
                            'Credited to Wallet 3 days post-delivery',
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: const Color(0xFFB45309),
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              'Final payable total, delivery fee, coupons, and GST invoice breakdown are validated and confirmed by the server at checkout.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraButton(
              key: const Key('cart_checkout_hook_button'),
              variant: BuildoraButtonVariant.actionGreen,
              label: hasBlockingIssues
                  ? 'Resolve Cart Issues First'
                  : isGuest
                      ? 'Sign In to Checkout'
                      : 'Proceed to Checkout',
              leadingIcon: hasBlockingIssues
                  ? Icons.warning_amber_rounded
                  : Icons.arrow_forward_rounded,
              onPressed: hasBlockingIssues ? null : onCheckoutHook,
            ),
            if (!isGuest && !hasBlockingIssues && onQuickCheckout != null) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                key: const Key('cart_quick_checkout_btn'),
                onPressed: onQuickCheckout,
                icon: const Icon(Icons.flash_on_rounded, size: 16),
                label: const Text('Quick Order Summary & Express Pay'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onInfoTap;
  final Key? infoButtonKey;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.onInfoTap,
    this.infoButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ),
              if (onInfoTap != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  key: infoButtonKey,
                  onTap: onInfoTap,
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: AppColors.brandBlue700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? AppColors.textPrimary,
                ),
          ),
        ),
      ],
    );
  }
}
