import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/cart/domain/repositories/cart_repository.dart';
import '../../features/cart/presentation/providers/cart_providers.dart';
import '../../features/cart/presentation/providers/product_card_actions.dart';
import '../../features/home/domain/entities/home_entities.dart';
import '../../features/search/domain/entities/search_entities.dart';
import '../../features/wishlist/presentation/providers/wishlist_providers.dart';
import '../../providers/core_providers.dart';
import '../../routing/route_names.dart';
import '../../theme/app_spacing.dart';
import 'product_card.dart';

/// Shared responsive product grid powered by [BuildoraProductCard] and
/// [ProductCardCoordinator], reused across Deals, Offer Detail, and New Launches.
class StorefrontProductGrid extends ConsumerWidget {
  final List<HomeProduct> products;
  final String fallbackRoute;

  const StorefrontProductGrid({
    super.key,
    required this.products,
    this.fallbackRoute = RouteNames.home,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w < 350 ? 1 : (w < 680 ? 2 : 3);
        final cardWidth = (w - (cols - 1) * AppSpacing.md) / cols;
        final cardHeight = BuildoraProductCard.preferredGridExtent(
          cardWidth: cardWidth,
          textScale: MediaQuery.textScalerOf(context).scale(1.0),
        );

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: products.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            mainAxisExtent: cardHeight,
          ),
          itemBuilder: (ctx, idx) {
            final product = products[idx];
            final effectiveStock = product.isEffectivelyOutOfStock
                ? 0
                : product.availableStock.clamp(1, 99999);
            final variantId = product.defaultVariantId;
            final cartQty = product.hasMultipleVariants
                ? cartState.totalQuantityForProduct(product.id)
                : cartState.quantityFor(product.id, variantId);
            final isCartLoading = cartState.isLineBusy(product.id, variantId);

            return BuildoraProductCard(
              key: Key('grid_product_${product.id}'),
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
              isWishlisted: wishlistState.contains(product.id),
              isWishlistLoading: wishlistState.isPending(product.id),
              hasWishlistError: wishlistState.hasError(product.id),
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
              onTap: () => context.push('/products/${product.slug}'),
              onToggleWishlist: () =>
                  ProductCardCoordinator.handleWishlistToggle(
                context: context,
                ref: ref,
                productId: product.id,
                fallbackRoute: fallbackRoute,
              ),
              onAddToCart: () => ProductCardCoordinator.handleAddToCart(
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
                  mrp: product.hasValidDiscount ? product.mrp : product.price,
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
                context: context,
                ref: ref,
                productId: product.id,
                variantId: variantId,
                nextQuantity: cartQty + 1,
              ),
              onDecrement: () => ProductCardCoordinator.handleStepQuantity(
                context: context,
                ref: ref,
                productId: product.id,
                variantId: variantId,
                nextQuantity: cartQty - 1,
              ),
            );
          },
        );
      },
    );
  }
}

/// Shared catalog product card wired to [cartProvider], [wishlistProvider],
/// and [appShellProvider], reused across SearchResults, Brands & OrderMaterials.
class CatalogProductGridCard extends ConsumerWidget {
  final CatalogProductItem product;
  final String fallbackRoute;
  final String keyPrefix;

  const CatalogProductGridCard({
    super.key,
    required this.product,
    this.fallbackRoute = RouteNames.productListing,
    this.keyPrefix = 'catalog_product_card_',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    final variantId = product.defaultVariantId;
    final cartQty = product.hasMultipleVariants
        ? cartState.totalQuantityForProduct(product.id)
        : cartState.quantityFor(product.id, variantId);
    final busy = cartState.isLineBusy(product.id, variantId);
    final effectiveStock = product.isEffectivelyOutOfStock
        ? 0
        : product.availableStock.clamp(1, 99999);

    return BuildoraProductCard(
      key: Key('$keyPrefix${product.id}'),
      name: product.name,
      brand: product.brand.isNotEmpty ? product.brand : null,
      imageUrl: product.imageUrl,
      imageUrls: product.imageUrls,
      sellingPrice: product.price,
      mrp: product.mrp,
      discountPercent: product.discount > 0 ? product.discount : null,
      unit: product.unit.isNotEmpty ? product.unit : 'unit',
      availableStock: effectiveStock,
      isAsap60: product.isAsap60,
      isWishlisted: wishlistState.contains(product.id),
      isWishlistLoading: wishlistState.isPending(product.id),
      hasWishlistError: wishlistState.hasError(product.id),
      cartQuantity: cartQty,
      isCartLoading: busy,
      minOrderQuantity: product.moq,
      maxOrderQuantity: product.maxOrderQuantity,
      hasMultipleVariants: product.hasMultipleVariants,
      variantCount: product.variantCount,
      rewardPointsPerUnit: product.rewardPointsPerUnit,
      bulkPricing: product.bulkPricing,
      freeDeliveryThreshold: freeThreshold,
      specSubtitle:
          product.specSubtitle.isNotEmpty ? product.specSubtitle : null,
      onTap: () => context.push('/products/${Uri.encodeComponent(product.slug)}'),
      onToggleWishlist: () => ProductCardCoordinator.handleWishlistToggle(
        context: context,
        ref: ref,
        productId: product.id,
        fallbackRoute: fallbackRoute,
      ),
      onAddToCart: () => ProductCardCoordinator.handleAddToCart(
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
          unit: product.unit.isNotEmpty ? product.unit : 'unit',
          price: product.price,
          mrp: product.mrp,
          gstRate: product.gstRate,
          moq: product.moq,
          rewardPointsPerUnit: product.rewardPointsPerUnit,
          maxOrderQuantity: product.maxOrderQuantity,
          maxStock: effectiveStock,
          isAsap60: product.isAsap60,
          vendorId:
              product.vendorId.isNotEmpty ? product.vendorId : 'vnd-apex-01',
          vendorName: product.vendorName.isNotEmpty
              ? product.vendorName
              : 'Buildora Verified Supplier',
        ),
      ),
      onIncrement: () => ProductCardCoordinator.handleStepQuantity(
        context: context,
        ref: ref,
        productId: product.id,
        variantId: variantId,
        nextQuantity: cartQty + 1,
      ),
      onDecrement: () => ProductCardCoordinator.handleStepQuantity(
        context: context,
        ref: ref,
        productId: product.id,
        variantId: variantId,
        nextQuantity: cartQty - 1,
      ),
    );
  }
}
