import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../constants/app_constants.dart';
import '../../core/animations/app_animations.dart';
import '../../features/cart/presentation/widgets/cart_quantity_selector.dart';
import '../../features/wishlist/presentation/widgets/animated_wishlist_button.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'status_badge.dart';

/// Mobile-first BUILDORA 60 product card with image, ASAP/discount badges,
/// animated wishlist toggle, pricing + unit display, and Add-to-Cart / quantity stepper.
class BuildoraProductCard extends StatelessWidget {
  final String name;
  final String? brand;
  final String? imageUrl;
  final double sellingPrice;
  final double mrp;
  final String unit;
  final int availableStock;
  final bool isAsap60;
  final bool isWishlisted;
  final bool isWishlistLoading;
  final bool hasWishlistError;
  final int cartQuantity;
  final bool isCartLoading;
  final int minOrderQuantity;
  final int? maxOrderQuantity;
  final bool hasMultipleVariants;
  final double? rating;
  final bool showWishlistButton;
  final bool showCartActions;
  final VoidCallback? onTap;
  final VoidCallback? onToggleWishlist;
  final VoidCallback? onAddToCart;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  const BuildoraProductCard({
    super.key,
    required this.name,
    required this.sellingPrice,
    required this.mrp,
    required this.unit,
    this.brand,
    this.imageUrl,
    this.availableStock = 10,
    this.isAsap60 = true,
    this.isWishlisted = false,
    this.isWishlistLoading = false,
    this.hasWishlistError = false,
    this.cartQuantity = 0,
    this.isCartLoading = false,
    this.minOrderQuantity = 1,
    this.maxOrderQuantity,
    this.hasMultipleVariants = false,
    this.rating,
    this.showWishlistButton = true,
    this.showCartActions = true,
    this.onTap,
    this.onToggleWishlist,
    this.onAddToCart,
    this.onIncrement,
    this.onDecrement,
  });

  int get _discountPercent {
    if (mrp <= sellingPrice || mrp <= 0) return 0;
    return (((mrp - sellingPrice) / mrp) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final outOfStock = availableStock <= 0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image + Top Badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: AppRadius.mdAll,
                  child: AspectRatio(
                    aspectRatio: 1.45,
                    child: Container(
                      color: AppColors.surfaceSubtle,
                      child: (imageUrl != null && imageUrl!.isNotEmpty)
                          ? CachedNetworkImage(
                              imageUrl: imageUrl!,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.inventory_2_outlined,
                                color: AppColors.textMuted,
                                size: 32,
                              ),
                            )
                          : const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.textMuted,
                              size: 32,
                            ),
                    ),
                  ),
                ),
                if (_discountPercent > 0)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: StatusBadge(
                      label: '$_discountPercent% OFF',
                      tone: StatusBadgeTone.orange,
                    ),
                  ),
                if (showWishlistButton)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: AnimatedWishlistButton(
                      isWishlisted: isWishlisted,
                      isLoading: isWishlistLoading,
                      hasError: hasWishlistError,
                      size: 32,
                      onPressed: onToggleWishlist,
                    ),
                  ),
                if (rating != null && rating! > 0)
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 11,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            rating!.toStringAsFixed(1),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // ASAP 60 & Brand (single-line height preserved cleanly)
            Row(
              children: [
                if (isAsap60)
                  const Flexible(
                    fit: FlexFit.loose,
                    child: StatusBadge(
                      label: '60 MIN',
                      tone: StatusBadgeTone.info,
                      icon: Icons.bolt_rounded,
                    ),
                  ),
                if (isAsap60 && brand != null && brand!.isNotEmpty)
                  const SizedBox(width: 6),
                if (brand != null && brand!.isNotEmpty)
                  Expanded(
                    child: Text(
                      brand!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            // Product Title & Pack Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                              height: 1.2,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Per $unit',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          AppConstants.formatInr(sellingPrice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      if (mrp > sellingPrice) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            AppConstants.formatInr(mrp),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      decoration: TextDecoration.lineThrough,
                                      color: AppColors.textMuted,
                                    ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),

            // Stock availability / Add-to-Cart CTA
            if (outOfStock)
              Container(
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: AppRadius.smAll,
                ),
                child: Text(
                  'Out of Stock',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              )
            else if (!showCartActions)
              Container(
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: AppRadius.smAll,
                ),
                child: Text(
                  'In Stock',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              )
            else if (hasMultipleVariants)
              SizedBox(
                width: double.infinity,
                height: 36,
                child: OutlinedButton(
                  onPressed: isCartLoading ? null : onAddToCart,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                        color: AppColors.actionGreen, width: 1.3),
                    foregroundColor: AppColors.actionGreen,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 36),
                    shape:
                        RoundedRectangleBorder(borderRadius: AppRadius.smAll),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Flexible(
                        child: Text(
                          'SELECT OPTION',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (cartQuantity > 0) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.actionGreen,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$cartQuantity',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              AnimatedSwitcher(
                duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
                child: cartQuantity > 0
                    ? SizedBox(
                        key: const ValueKey<String>('stepper'),
                        width: double.infinity,
                        child: CartQuantitySelector(
                          quantity: cartQuantity,
                          minQuantity: math.min(
                            minOrderQuantity,
                            maxOrderQuantity != null && maxOrderQuantity! > 0
                                ? math.min(availableStock, maxOrderQuantity!)
                                : availableStock,
                          ),
                          maxQuantity:
                              maxOrderQuantity != null && maxOrderQuantity! > 0
                                  ? math.min(availableStock, maxOrderQuantity!)
                                  : availableStock,
                          isLoading: isCartLoading,
                          compact: true,
                          onDecrement: onDecrement,
                          onIncrement: onIncrement,
                        ),
                      )
                    : SizedBox(
                        key: const ValueKey<String>('add_btn'),
                        width: double.infinity,
                        height: 36,
                        child: OutlinedButton(
                          onPressed: isCartLoading ? null : onAddToCart,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: AppColors.actionGreen,
                              width: 1.3,
                            ),
                            foregroundColor: AppColors.actionGreen,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.smAll,
                            ),
                          ),
                          child: isCartLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.actionGreen,
                                    ),
                                  ),
                                )
                              : const Text(
                                  'ADD TO CART',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
