import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../providers/product_providers.dart';
import '../widgets/product_image_gallery.dart';
import '../widgets/product_sections_widgets.dart';
import '../widgets/product_variant_selector.dart';

/// Complete Mobile-First BUILDORA 60 Product Details Page (`/products/:slug`).
class ProductDetailsScreen extends ConsumerWidget {
  final String idOrSlug;

  const ProductDetailsScreen({
    super.key,
    required this.idOrSlug,
  });

  Future<void> _handlePhase8CartIntegration(
    BuildContext context,
    WidgetRef ref,
    ProductDetailsViewState state,
  ) async {
    final prod = state.product;
    if (prod == null) return;
    if (!await ProductCardCoordinator.ensureAuthenticated(
      context,
      ref,
      redirectFrom: '/products/${Uri.encodeComponent(prod.slug)}',
    )) {
      return;
    }
    if (!context.mounted) return;
    if (state.hasMissingRequiredAttributes) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Please select all required product options first.',
        tone: BuildoraFeedbackTone.info,
      );
      return;
    }
    final variant = state.selectedVariant;
    if (prod.variants.isNotEmpty &&
        (variant == null || !variant.isCombinable || !variant.hasStock)) {
      BuildoraFeedback.showSnackbar(
        context,
        message: variant == null || !variant.isCombinable
            ? 'Please select a purchasable variant first.'
            : 'Selected option (${variant.name}) is currently out of stock.',
        tone: BuildoraFeedbackTone.info,
      );
      return;
    }

    final res = await ref.read(cartProvider.notifier).addItem(
          CartAddRequest(
            productId: prod.id,
            variantId: variant?.id,
            quantity: state.effectiveMinOrderQty,
            expectedUnitPrice: state.effectivePrice,
            name:
                variant != null ? '${prod.name} (${variant.name})' : prod.name,
            slug: prod.slug,
            brand: prod.brand,
            imageUrl:
                state.galleryImages.isNotEmpty ? state.galleryImages.first : '',
            unit: state.effectiveUnit,
            price: state.effectivePrice,
            mrp: state.effectiveMrp,
            gstRate: prod.gstRate ?? 18,
            moq: state.effectiveMinOrderQty,
            rewardPointsPerUnit: state.effectiveRewardPointsPerUnit,
            maxStock: state.effectiveAvailableStock,
            isAsap60: prod.isAsap60,
            vendorId: prod.vendorId,
            vendorName: prod.vendorName,
            variantName: variant?.name,
            selectedOptions: variant?.attributes ?? state.selectedAttributes,
          ),
        );
    if (!context.mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: '${prod.name} added to cart.',
        tone: BuildoraFeedbackTone.success,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _handlePhase8WishlistIntegration(
    BuildContext context,
    WidgetRef ref,
    ProductDetailsViewState state,
  ) async {
    final prod = state.product;
    if (prod == null) return;
    await ProductCardCoordinator.handleWishlistToggle(
      context: context,
      ref: ref,
      productId: prod.id,
      fallbackRoute: '/products/${Uri.encodeComponent(prod.slug)}',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(productDetailsProvider(idOrSlug));
    final notifier = ref.read(productDetailsProvider(idOrSlug).notifier);
    final shell = ref.watch(appShellProvider);
    final wishlistState = ref.watch(wishlistProvider);

    return Scaffold(
      key: Key('product_details_screen_$idOrSlug'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        leading: IconButton(
          key: const Key('pdp_back_button'),
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.home);
            }
          },
        ),
        title: Text(
          state.product?.name ?? 'Product Details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Search materials',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push(RouteNames.search),
          ),
          const CartBadgeActionButton(
            buttonKey: Key('pdp_cart_shortcut_button'),
          ),
          IconButton(
            tooltip: 'Refresh product',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: state.isLoading ? null : notifier.refresh,
          ),
        ],
      ),
      bottomNavigationBar: state.product != null && !state.isUnavailable
          ? ProductStickyBottomBar(
              state: state,
              onAddToCartHook: () =>
                  _handlePhase8CartIntegration(context, ref, state),
            )
          : null,
      body: _buildBody(
        context,
        ref,
        state,
        notifier,
        wishlistState,
        shell.pincode,
        shell.city,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    ProductDetailsViewState state,
    ProductDetailsController notifier,
    WishlistUiState wishlistState,
    String pincode,
    String city,
  ) {
    if (state.isLoading && state.product == null) {
      return const _ProductDetailSkeleton();
    }

    if (state.isUnavailable) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BuildoraEmptyState(
                icon: Icons.visibility_off_outlined,
                title: 'Product Unavailable',
                subtitle: state.errorMessage ??
                    'This product is currently unpublished, inactive, or out of catalogue.',
              ),
              const SizedBox(height: AppSpacing.md),
              BuildoraPrimaryButton(
                label: 'Browse Catalogue',
                onPressed: () => context.go(RouteNames.categories),
              ),
              const SizedBox(height: AppSpacing.sm),
              BuildoraTextButton(
                label: 'Back to Home',
                onPressed: () => context.go(RouteNames.home),
              ),
            ],
          ),
        ),
      );
    }

    if (state.errorMessage != null && state.product == null) {
      return BuildoraErrorState(
        message: 'Unable to load product details right now.',
        onRetry: notifier.refresh,
      );
    }

    final prod = state.product;
    if (prod == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      color: AppColors.brandBlue800,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          // SECTION 1 – PRODUCT IDENTIFICATION
          ProductImageGallery(
            imageUrls: state.galleryImages,
            activeIndex: state.activeImageIndex,
            discountPercent: state.effectiveDiscount,
            productName: prod.name,
            onIndexChanged: notifier.setImageIndex,
            showWishlistButton: true,
            isWishlisted: wishlistState.contains(prod.id),
            isWishlistLoading: wishlistState.isPending(prod.id),
            hasWishlistError: wishlistState.hasError(prod.id),
            onToggleWishlist: () =>
                _handlePhase8WishlistIntegration(context, ref, state),
          ),
          const SizedBox(height: AppSpacing.md),
          ProductIdentificationSection(state: state),

          // SECTION 2 – PRODUCT-SPECIFIC FILTERS / SELECTABLE ATTRIBUTES
          if (prod.attributes.isNotEmpty || prod.variants.length > 1) ...[
            const SizedBox(height: AppSpacing.md),
            ProductVariantSelector(
              product: prod,
              selectedAttributes: state.selectedAttributes,
              selectedVariant: state.selectedVariant,
              hasMissingRequiredAttributes: state.hasMissingRequiredAttributes,
              onSelectAttribute: notifier.selectAttribute,
              onSelectVariantDirect: notifier.selectVariantDirect,
            ),
          ],

          // SECTION 3 – DELIVERY AND AVAILABILITY INFORMATION
          const SizedBox(height: AppSpacing.md),
          ProductDeliveryAndAvailabilitySection(
            state: state,
            deliveryPincode: pincode,
            deliveryCity: city,
          ),

          // SECTION 4 – SECONDARY INFORMATION (Compare, Specs, Address, Policy)
          const SizedBox(height: AppSpacing.md),
          ProductCompareSpecsCard(state: state),
          if (prod.highlights.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ProductHighlightsSection(highlights: prod.highlights),
          ],
          const SizedBox(height: AppSpacing.md),
          ProductDescriptionSection(product: prod),
          if (prod.specifications.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ProductSpecificationsSection(
              specifications: prod.specifications,
              selectedVariant: state.selectedVariant,
              selectedAttributes: state.selectedAttributes,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ProductDeliveryDispatchDetailsSection(
            state: state,
            deliveryPincode: pincode,
            deliveryCity: city,
          ),
          if (prod.faqs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ProductFaqsAccordionSection(faqs: prod.faqs),
          ],
          const SizedBox(height: AppSpacing.md),
          ProductReturnPolicySection(product: prod),
          if (state.relatedProducts.isNotEmpty || state.isLoadingRelated) ...[
            const SizedBox(height: AppSpacing.lg),
            RelatedProductsHorizontalSection(
              categoryName: prod.childCategoryName,
              categorySlug: prod.childCategorySlug,
              products: state.relatedProducts,
              isLoading: state.isLoadingRelated,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductDetailSkeleton extends StatelessWidget {
  const _ProductDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        ShimmerBox(height: 280),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(width: 120, height: 14),
        SizedBox(height: AppSpacing.xs),
        ShimmerBox(height: 24),
        SizedBox(height: AppSpacing.xs),
        ShimmerBox(width: 160, height: 28),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(height: 92),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(height: 160),
      ],
    );
  }
}
