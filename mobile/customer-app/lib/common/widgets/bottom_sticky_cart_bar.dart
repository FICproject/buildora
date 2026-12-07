import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../constants/app_constants.dart';
import '../../features/cart/presentation/providers/cart_providers.dart';
import '../../routing/route_names.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Persistent bottom sticky cart summary bar matching Website `BottomStickyCartBar.tsx`.
/// Displays item count, payable estimate, and a high-contrast `Go to Cart` CTA when cart > 0.
class BottomStickyCartBar extends ConsumerWidget {
  const BottomStickyCartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final totalQty = cartState.totalQuantity;
    if (totalQty <= 0) {
      return const SizedBox.shrink();
    }

    final estimatedTotal = cartState.summary.estimatedTotal;

    return Container(
      key: const Key('bottom_sticky_cart_bar'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalQty ${totalQty == 1 ? 'Item' : 'Items'}',
                  key: const Key('sticky_cart_count_label'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  AppConstants.formatInr(estimatedTotal),
                  key: const Key('sticky_cart_amount_label'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.brandBlue900,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          ElevatedButton.icon(
            key: const Key('sticky_go_to_cart_btn'),
            onPressed: () => context.push(RouteNames.cart),
            icon: const Icon(Icons.shopping_cart_checkout_rounded, size: 17),
            label: const Text(
              'Go to Cart',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.actionGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
