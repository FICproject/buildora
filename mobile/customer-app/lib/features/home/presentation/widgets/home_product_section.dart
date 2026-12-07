import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';

/// Reusable horizontal product section powered by [BuildoraProductCard] with
/// loading skeletons, section-isolated retry states, and auth-aware wishlist/cart hooks.
class HomeProductSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String actionLabel;
  final VoidCallback? onViewAll;
  final HomeSectionSlice<List<HomeProduct>> slice;
  final VoidCallback onRetry;
  final ValueChanged<HomeProduct> onProductTap;
  final ValueChanged<HomeProduct>? onWishlistTap;
  final ValueChanged<HomeProduct>? onAddToCartTap;
  final bool hideWhenEmpty;

  const HomeProductSection({
    super.key,
    required this.title,
    required this.slice,
    required this.onRetry,
    required this.onProductTap,
    this.onWishlistTap,
    this.onAddToCartTap,
    this.subtitle,
    this.actionLabel = 'View All',
    this.onViewAll,
    this.hideWhenEmpty = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!slice.isLoading &&
        slice.errorMessage == null &&
        slice.data.isEmpty &&
        hideWhenEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuildoraSectionHeader(
          title: title,
          subtitle: subtitle,
          actionLabel: actionLabel,
          onActionTap: onViewAll,
        ),
        const SizedBox(height: AppSpacing.md),
        if (slice.isLoading && slice.data.isEmpty)
          SizedBox(
            height: 300,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (_, __) => const SizedBox(
                width: 176,
                child: ProductCardSkeleton(),
              ),
            ),
          )
        else if (slice.errorMessage != null && slice.data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.inventory_2_outlined, color: AppColors.error),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    slice.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (slice.data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: AppRadius.lgAll,
            ),
            child: Text(
              'No products available in this section right now.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          ProductHorizontalList(
            products: slice.data,
            onProductTap: onProductTap,
            onWishlistTap: onWishlistTap,
            onAddToCartTap: onAddToCartTap,
          ),
      ],
    );
  }
}

/// Reusable lazy horizontal product carousel shared by Featured, Popular,
/// Deals, and New Launches sections.
class ProductHorizontalList extends ConsumerWidget {
  final List<HomeProduct> products;
  final ValueChanged<HomeProduct> onProductTap;
  final ValueChanged<HomeProduct>? onWishlistTap;
  final ValueChanged<HomeProduct>? onAddToCartTap;
  final String cardKeyPrefix;

  const ProductHorizontalList({
    super.key,
    required this.products,
    required this.onProductTap,
    this.onWishlistTap,
    this.onAddToCartTap,
    this.cardKeyPrefix = 'product_card_',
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

    return SizedBox(
      height: 344,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (ctx, idx) {
          final product = products[idx];
          final effectiveStock = product.isEffectivelyOutOfStock
              ? 0
              : product.availableStock.clamp(1, 99999);
          final variantId = product.defaultVariantId;
          var cartQty = 0;
          for (final item in cartSnapshot.items) {
            if (item.productId == product.id &&
                (product.hasMultipleVariants ||
                    (variantId == null
                        ? (item.variantId == null || item.variantId!.isEmpty)
                        : item.variantId == variantId))) {
              cartQty += item.quantity;
            }
          }
          final lineKey = '${product.id}::${variantId ?? ''}';
          final isCartLoading = pendingCartLines.contains(lineKey);

          return BuildoraFadeIn(
            duration: BuildoraMotion.fast,
            child: SizedBox(
              width: 184,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: BuildoraProductCard(
                      key: Key('$cardKeyPrefix${product.id}'),
                      name: product.name,
                      brand: product.brand.isNotEmpty ? product.brand : null,
                      imageUrl: product.imageUrl,
                      imageUrls: product.imageUrls,
                      sellingPrice: product.price,
                      mrp: product.hasValidDiscount
                          ? product.mrp
                          : product.price,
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
                      onTap: () => onProductTap(product),
                      onToggleWishlist: () {
                        if (onWishlistTap != null) {
                          onWishlistTap!(product);
                          return;
                        }
                        ProductCardCoordinator.handleWishlistToggle(
                          context: context,
                          ref: ref,
                          productId: product.id,
                          fallbackRoute: RouteNames.home,
                        );
                      },
                      onAddToCart: () {
                        if (onAddToCartTap != null &&
                            !product.hasMultipleVariants) {
                          onAddToCartTap!(product);
                          return;
                        }
                        ProductCardCoordinator.handleAddToCart(
                          context: context,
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
                        );
                      },
                      onIncrement: () =>
                          ProductCardCoordinator.handleStepQuantity(
                        context: context,
                        ref: ref,
                        productId: product.id,
                        variantId: variantId,
                        nextQuantity: cartQty + 1,
                      ),
                      onDecrement: () =>
                          ProductCardCoordinator.handleStepQuantity(
                        context: context,
                        ref: ref,
                        productId: product.id,
                        variantId: variantId,
                        nextQuantity: cartQty - 1,
                      ),
                    ),
                  ),
                  if (product.rating > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.brandOrange500,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            product.reviewCount > 0
                                ? '${product.rating.toStringAsFixed(1)} (${product.reviewCount})'
                                : product.rating.toStringAsFixed(1),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Extension navigation helper used across product action points.
extension HomeProductNavigation on BuildContext {
  void openProductDetail(HomeProduct product) {
    push('/products/${Uri.encodeComponent(product.slug)}');
  }
}
