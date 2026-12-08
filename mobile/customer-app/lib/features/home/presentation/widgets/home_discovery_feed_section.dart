import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/entities/home_entities.dart';
import 'home_product_section.dart';

/// Header displayed immediately after Deals & Site Savings above the
/// randomized continuous discovery product feed.
class HomeDiscoveryFeedHeader extends StatelessWidget {
  final int totalCount;

  const HomeDiscoveryFeedHeader({
    super.key,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    return BuildoraSectionHeader(
      key: const Key('home_discovery_feed_header'),
      title: 'Discover Construction Materials',
      subtitle: totalCount > 0
          ? 'Curated catalog shuffle • Scroll for more'
          : 'Loading approved supplier materials',
    );
  }
}

/// Lazy responsive 2-column SliverGrid displaying randomized non-duplicate
/// customer-eligible products using the existing [BuildoraProductCard].
class HomeDiscoveryFeedSliverGrid extends ConsumerWidget {
  final List<HomeProduct> products;

  const HomeDiscoveryFeedSliverGrid({
    super.key,
    required this.products,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartSnapshot = ref.watch(cartProvider.select((s) => s.snapshot));
    final pendingCartLines =
        ref.watch(cartProvider.select((s) => s.pendingLineKeys));
    final wishlistItems = ref.watch(wishlistProvider.select((s) => s.items));
    final pendingWishlist =
        ref.watch(wishlistProvider.select((s) => s.pendingProductIds));
    final errorWishlist =
        ref.watch(wishlistProvider.select((s) => s.errorProductIds));
    final wishlistedIds = <String>{for (final w in wishlistItems) w.id};

    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    final uniqueProducts = <HomeProduct>[];
    final seenIds = <String>{};
    for (final item in products) {
      if (seenIds.add(item.id)) {
        uniqueProducts.add(item);
      }
    }

    return SliverLayoutBuilder(
      builder: (ctx, constraints) {
        final totalWidth = constraints.crossAxisExtent;
        final constrainedWidth =
            math.min(totalWidth, AppDimensions.maxContentWidth);
        final outerInset = math.max(0.0, (totalWidth - constrainedWidth) / 2);
        final innerPad = AppDimensions.horizontalPadding(ctx);
        final horizontalPad = outerInset + innerPad;
        final gridWidth = math.max(120.0, totalWidth - horizontalPad * 2);
        final cols = totalWidth < 280
            ? 1
            : (totalWidth < 600 ? 2 : (totalWidth < 900 ? 3 : 4));
        final cardWidth = (gridWidth - (cols - 1) * AppSpacing.md) / cols;
        final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
        final cardHeight = BuildoraProductCard.preferredGridExtent(
          cardWidth: cardWidth,
          textScale: textScale,
        );

        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPad),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              mainAxisExtent: cardHeight,
            ),
            delegate: SliverChildBuilderDelegate(
              (itemCtx, idx) {
                final product = uniqueProducts[idx];
                final effectiveStock = product.isEffectivelyOutOfStock
                    ? 0
                    : product.availableStock.clamp(1, 99999);
                final variantId = product.defaultVariantId;
                var cartQty = 0;
                for (final item in cartSnapshot.items) {
                  if (item.productId == product.id &&
                      (product.hasMultipleVariants ||
                          (variantId == null
                              ? (item.variantId == null ||
                                  item.variantId!.isEmpty)
                              : item.variantId == variantId))) {
                    cartQty += item.quantity;
                  }
                }
                final lineKey = '${product.id}::${variantId ?? ''}';
                final isCartLoading = pendingCartLines.contains(lineKey);

                return BuildoraProductCard(
                  key: Key('discovery_product_card_${product.id}'),
                  name: product.name,
                  brand: product.brand.isNotEmpty ? product.brand : null,
                  imageUrl: product.imageUrl,
                  imageUrls: product.imageUrls,
                  sellingPrice: product.price,
                  mrp: product.hasValidDiscount ? product.mrp : product.price,
                  discountPercent:
                      product.hasValidDiscount ? product.discountPercent : null,
                  unit: product.unit,
                  availableStock: effectiveStock,
                  isAsap60: product.isAsap60,
                  isWishlisted: wishlistedIds.contains(product.id),
                  isWishlistLoading: pendingWishlist.contains(product.id),
                  hasWishlistError: errorWishlist.contains(product.id),
                  cartQuantity: cartQty,
                  isCartLoading: isCartLoading,
                  minOrderQuantity: product.moq,
                  maxOrderQuantity: product.maxOrderQuantity,
                  hasMultipleVariants: product.hasMultipleVariants,
                  variantCount: product.variantCount,
                  rewardPointsPerUnit: product.rewardPointsPerUnit,
                  bulkPricing: product.bulkPricing,
                  freeDeliveryThreshold: freeThreshold,
                  specSubtitle: product.specSubtitle.isNotEmpty
                      ? product.specSubtitle
                      : null,
                  onTap: () => itemCtx.openProductDetail(product),
                  onToggleWishlist: () =>
                      ProductCardCoordinator.handleWishlistToggle(
                    context: itemCtx,
                    ref: ref,
                    productId: product.id,
                    fallbackRoute: RouteNames.home,
                  ),
                  onAddToCart: () => ProductCardCoordinator.handleAddToCart(
                    context: itemCtx,
                    ref: ref,
                    hasMultipleVariants: product.hasMultipleVariants,
                    request: CartAddRequest(
                      productId: product.id,
                      variantId: variantId,
                      quantity: product.moq,
                      expectedUnitPrice: product.price,
                      name: product.name,
                      slug: product.slug,
                      brand: product.brand,
                      imageUrl: product.imageUrl,
                      unit: product.unit,
                      price: product.price,
                      mrp: product.hasValidDiscount
                          ? product.mrp
                          : product.price,
                      moq: product.moq,
                      maxOrderQuantity: product.maxOrderQuantity,
                      maxStock: effectiveStock,
                      isAsap60: product.isAsap60,
                      vendorId: product.vendorId.isNotEmpty
                          ? product.vendorId
                          : 'vnd-apex-01',
                      vendorName: product.vendorName.isNotEmpty
                          ? product.vendorName
                          : 'Buildora Verified Supplier',
                    ),
                  ),
                  onIncrement: () => ProductCardCoordinator.handleStepQuantity(
                    context: itemCtx,
                    ref: ref,
                    productId: product.id,
                    variantId: variantId,
                    nextQuantity: cartQty + 1,
                  ),
                  onDecrement: () => ProductCardCoordinator.handleStepQuantity(
                    context: itemCtx,
                    ref: ref,
                    productId: product.id,
                    variantId: variantId,
                    nextQuantity: cartQty - 1,
                  ),
                );
              },
              childCount: uniqueProducts.length,
              addAutomaticKeepAlives: false,
            ),
          ),
        );
      },
    );
  }
}

/// Bottom status indicator for the continuous discovery feed:
/// skeleton on initial load, spinner during pagination, inline Retry on error,
/// or clean end-of-feed message when exhausted.
class HomeDiscoveryFeedFooter extends StatelessWidget {
  final bool isInitialLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool hasProducts;
  final String? errorMessage;
  final VoidCallback onRetry;

  const HomeDiscoveryFeedFooter({
    super.key,
    required this.isInitialLoading,
    required this.isLoadingMore,
    required this.hasMore,
    required this.hasProducts,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (isInitialLoading && !hasProducts) {
      return const Padding(
        key: Key('home_discovery_initial_skeleton'),
        padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
        child: Row(
          children: [
            Expanded(child: ProductCardSkeleton()),
            SizedBox(width: AppSpacing.md),
            Expanded(child: ProductCardSkeleton()),
          ],
        ),
      );
    }

    if (isLoadingMore) {
      return Padding(
        key: const Key('home_discovery_loading_more'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Loading more materials...',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Padding(
        key: const Key('home_discovery_error_bar'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.refresh_rounded,
                  size: 18, color: AppColors.brandBlue700),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  errorMessage!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              TextButton(
                key: const Key('home_discovery_retry_btn'),
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (!hasMore && hasProducts) {
      return Padding(
        key: const Key('home_discovery_end_message'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              "You've explored all available products.",
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ),
      );
    }

    return const SizedBox(height: AppSpacing.xxl);
  }
}
