import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../../cart/presentation/widgets/quick_variant_picker_sheet.dart';
import '../../domain/entities/wishlist_entities.dart';
import '../providers/wishlist_providers.dart';

/// Complete backend-synchronized "My Wishlist" screen matching Customer Website's
/// authenticated wishlist behavior, stock accuracy, Move-to-Cart, and removal.
class WishlistScreen extends ConsumerStatefulWidget {
  const WishlistScreen({super.key});

  @override
  ConsumerState<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends ConsumerState<WishlistScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authFoundationProvider).isAuthenticated) {
        ref.read(wishlistProvider.notifier).loadWishlist();
      }
    });
  }

  Future<void> _handleMoveToCart(WishlistProductItem item) async {
    if (item.hasMultipleVariants) {
      await QuickVariantPickerSheet.show(
        context,
        productSlug: item.slug,
        productName: item.name,
        onAddedToCart: () {
          // Remove from wishlist only after verified variant cart addition succeeds.
          ref.read(wishlistProvider.notifier).removeItem(item.id);
        },
      );
      return;
    }

    final res = await ref.read(wishlistProvider.notifier).moveToCart(
          productId: item.id,
          variantId: item.defaultVariantId,
          quantity: item.moq,
        );
    if (!mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Moved "${item.name}" to your Cart.',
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

  Future<void> _handleRemove(WishlistProductItem item) async {
    final res = await ref.read(wishlistProvider.notifier).removeItem(item.id);
    if (!mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Removed "${item.name}" from Wishlist.',
        tone: BuildoraFeedbackTone.info,
      );
    } else if (res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAuth = ref.watch(authFoundationProvider).isAuthenticated;
    final state = ref.watch(wishlistProvider);
    final notifier = ref.read(wishlistProvider.notifier);

    return Scaffold(
      key: const Key('wishlist_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Wishlist'),
            if (isAuth && state.count > 0)
              Text(
                '${state.count} ${state.count == 1 ? 'saved item' : 'saved items'}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
          ],
        ),
        actions: [
          const CartBadgeActionButton(buttonKey: Key('wishlist_cart_button')),
          if (isAuth)
            IconButton(
              tooltip: 'Refresh wishlist',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: state.isLoading
                  ? null
                  : () => notifier.loadWishlist(forceRefresh: true),
            ),
        ],
      ),
      body: _buildBody(context, isAuth, state, notifier),
    );
  }

  Widget _buildBody(
    BuildContext context,
    bool isAuth,
    WishlistUiState state,
    WishlistNotifier notifier,
  ) {
    if (!isAuth) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: BuildoraSlideIn(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BuildoraEmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'Sign In Required',
                  subtitle:
                      'Please sign in to your BUILDORA 60 account to continue with this action.',
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    BuildoraButton(
                      key: const Key('wishlist_continue_browsing_cta'),
                      label: 'Continue Browsing',
                      fullWidth: false,
                      variant: BuildoraButtonVariant.outline,
                      onPressed: () => context.go(RouteNames.home),
                    ),
                    BuildoraButton(
                      key: const Key('wishlist_login_cta'),
                      label: 'Sign In',
                      fullWidth: false,
                      variant: BuildoraButtonVariant.brandOrange,
                      onPressed: () {
                        final encoded = Uri.encodeComponent(RouteNames.wishlist);
                        context.push('${RouteNames.login}?from=$encoded');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (state.isLoading && state.isEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(AppSpacing.md),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 0.62,
        ),
        itemCount: 4,
        itemBuilder: (_, __) => const ProductCardSkeleton(),
      );
    }

    if (state.errorMessage != null && state.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.loadWishlist(forceRefresh: true),
      );
    }

    if (state.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: BuildoraSlideIn(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BuildoraEmptyState(
                  icon: Icons.favorite_outline_rounded,
                  title: 'Your Wishlist is Empty',
                  subtitle:
                      'Save construction materials and supplies here to track availability and add them to cart when your site is ready.',
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: 220,
                  child: BuildoraPrimaryButton(
                    key: const Key('empty_wishlist_browse_button'),
                    label: 'Browse Products',
                    onPressed: () => context.push(RouteNames.productListing),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= AppDimensions.largeTabletMinWidth
            ? 4
            : width >= AppDimensions.tabletMinWidth
                ? 3
                : 2;
        final cardWidth = (width -
                AppSpacing.md * 2 -
                (crossAxisCount - 1) * AppSpacing.sm) /
            crossAxisCount;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
        final cardExtent = cardWidth + 168.0 * textScale;

        return RefreshIndicator(
          color: AppColors.brandBlue800,
          onRefresh: () => notifier.loadWishlist(forceRefresh: true),
          child: GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisExtent: cardExtent,
            ),
            itemCount: state.items.length,
            itemBuilder: (context, idx) {
              final item = state.items[idx];
              final isPending = state.isPending(item.id);
              return BuildoraFadeIn(
                duration: BuildoraMotion.fast,
                child: _WishlistProductCard(
                  item: item,
                  isPending: isPending,
                  onTap: () => context
                      .push('/products/${Uri.encodeComponent(item.slug)}'),
                  onRemove: () => _handleRemove(item),
                  onMoveToCart: () => _handleMoveToCart(item),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _WishlistProductCard extends StatelessWidget {
  final WishlistProductItem item;
  final bool isPending;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final VoidCallback onMoveToCart;

  const _WishlistProductCard({
    required this.item,
    required this.isPending,
    required this.onTap,
    required this.onRemove,
    required this.onMoveToCart,
  });

  @override
  Widget build(BuildContext context) {
    final inStock = item.inStock && item.availableStock > 0;

    return GestureDetector(
      key: Key('wishlist_card_${item.id}'),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card,
        ),
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: AppRadius.mdAll,
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Container(
                      color: AppColors.surfaceSubtle,
                      padding: const EdgeInsets.all(6),
                      child: BuildoraNetworkImage(
                        imageUrl: item.imageUrl,
                        fit: BoxFit.contain,
                        fallbackIcon: Icons.inventory_2_outlined,
                      ),
                    ),
                  ),
                ),
                if (item.hasValidDiscount)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: StatusBadge(
                      label: '${item.discountPercent}% OFF',
                      tone: StatusBadgeTone.orange,
                    ),
                  ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    key: Key('wishlist_remove_${item.id}'),
                    tooltip: 'Remove from Wishlist',
                    onPressed: isPending ? null : onRemove,
                    constraints:
                        const BoxConstraints.tightFor(width: 30, height: 30),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.94),
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            if (item.brand.isNotEmpty)
              Text(
                item.brand,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.brandBlue700,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
            ),
            const Spacer(),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  AppConstants.formatInr(item.price),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                if (item.mrp > item.price)
                  Text(
                    AppConstants.formatInr(item.mrp),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: AppColors.textMuted,
                        ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusBadge(
                label: inStock ? 'In Stock' : 'Out of Stock',
                tone: inStock ? StatusBadgeTone.success : StatusBadgeTone.error,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            SizedBox(
              height: 36,
              child: BuildoraButton(
                key: Key('wishlist_move_to_cart_${item.id}'),
                height: 36,
                variant: inStock
                    ? BuildoraButtonVariant.actionGreen
                    : BuildoraButtonVariant.outline,
                label: isPending
                    ? 'Moving...'
                    : !inStock
                        ? 'Out of Stock'
                        : item.hasMultipleVariants
                            ? 'Select Option'
                            : 'Move to Cart',
                isLoading: isPending,
                onPressed: inStock && !isPending ? onMoveToCart : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
