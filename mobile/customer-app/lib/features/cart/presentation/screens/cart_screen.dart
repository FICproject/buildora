import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/entities/cart_entities.dart';
import '../../domain/repositories/cart_repository.dart';
import '../providers/cart_providers.dart';
import '../widgets/cart_price_summary_card.dart';
import '../widgets/cart_vendor_group_card.dart';

/// Complete multi-vendor "My Cart" screen with backend revalidation,
/// vendor subtotals, price/stock change warnings, Save-for-Later, and Phase 9 hooks.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen>
    with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(cartProvider.notifier).loadCart(forceValidate: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final elapsed = _pausedAt == null
          ? const Duration(minutes: 5)
          : DateTime.now().difference(_pausedAt!);
      if (elapsed >= const Duration(minutes: 2)) {
        ref.read(cartProvider.notifier).loadCart(forceValidate: true);
      }
    }
  }

  Future<void> _handleClearCart() async {
    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Clear My Cart?',
      message: 'All items in your current cart will be removed.',
      confirmLabel: 'Clear Cart',
      cancelLabel: 'Keep Items',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final res = await ref.read(cartProvider.notifier).clearCart();
    if (!mounted) return;
    if (res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Cart cleared successfully.',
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

  Future<void> _handleRemoveItem(CartItemEntity item) async {
    final res = await ref.read(cartProvider.notifier).removeItem(
          productId: item.productId,
          variantId: item.variantId,
        );
    if (!mounted) return;
    if (!res.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message ?? 'Could not remove item.',
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }

    if (item.isAvailable && item.inStock && item.effectiveMaxCap > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Removed "${item.name}"'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                ref.read(cartProvider.notifier).addItem(
                      CartAddRequest(
                        productId: item.productId,
                        variantId: item.variantId,
                        quantity: item.quantity,
                        expectedUnitPrice: item.effectiveUnitPrice,
                        name: item.name,
                        slug: item.slug,
                        brand: item.brand,
                        imageUrl: item.imageUrl,
                        unit: item.unit,
                        price: item.price,
                        mrp: item.mrp,
                        gstRate: item.gstRate,
                        moq: item.moq,
                        maxOrderQuantity: item.maxOrderQuantity,
                        maxStock: item.maxStock,
                        isAsap60: item.isAsap60,
                        vendorId: item.vendorId,
                        vendorName: item.vendorName,
                        variantName: item.variantName,
                        selectedOptions: item.selectedOptions,
                      ),
                    );
              },
            ),
          ),
        );
    }
  }

  Future<void> _handleChangeQuantity(CartItemEntity item, int nextQty) async {
    final res = await ref.read(cartProvider.notifier).updateQuantity(
          productId: item.productId,
          variantId: item.variantId,
          quantity: nextQty,
        );
    if (!mounted) return;
    if (!res.success && res.message != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.message!,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _handleMoveToWishlist(CartItemEntity item) async {
    final isAuth = ref.read(authFoundationProvider).isAuthenticated;
    if (!isAuth) {
      final encoded = Uri.encodeComponent(RouteNames.cart);
      context.push('${RouteNames.login}?from=$encoded');
      return;
    }

    final wlRes = await ref
        .read(wishlistProvider.notifier)
        .toggleWishlist(item.productId);
    if (!mounted) return;

    if (!wlRes.success) {
      BuildoraFeedback.showSnackbar(
        context,
        message: wlRes.message ?? 'Could not save to Wishlist.',
        tone: BuildoraFeedbackTone.error,
      );
      return;
    }

    if (wlRes.isWishlisted) {
      await ref.read(cartProvider.notifier).removeItem(
            productId: item.productId,
            variantId: item.variantId,
          );
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Saved "${item.name}" to your Wishlist.',
        tone: BuildoraFeedbackTone.success,
      );
    } else {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Already in Wishlist — removed duplicate.',
        tone: BuildoraFeedbackTone.info,
      );
    }
  }

  void _handleCheckoutHook(CartUiState state) {
    final isAuth = ref.read(authFoundationProvider).isAuthenticated;
    if (!isAuth) {
      final encoded = Uri.encodeComponent(RouteNames.cart);
      context.push('${RouteNames.login}?from=$encoded');
      return;
    }
    BuildoraFeedback.showSnackbar(
      context,
      message: 'Cart validated cleanly! Address & Checkout launch in Phase 9.',
      tone: BuildoraFeedbackTone.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final isAuth = ref.watch(authFoundationProvider).isAuthenticated;
    final notifier = ref.read(cartProvider.notifier);

    return Scaffold(
      key: const Key('cart_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        leading: IconButton(
          key: const Key('cart_back_button'),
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Cart'),
            if (!cartState.isEmpty)
              Text(
                '${cartState.totalQuantity} ${cartState.totalQuantity == 1 ? 'item' : 'items'} across ${cartState.vendorGroups.length} ${cartState.vendorGroups.length == 1 ? 'vendor' : 'vendors'}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
          ],
        ),
        actions: [
          if (!cartState.isEmpty)
            TextButton.icon(
              key: const Key('cart_clear_button'),
              onPressed: cartState.isLoading ? null : _handleClearCart,
              icon: const Icon(
                Icons.delete_sweep_outlined,
                size: 18,
                color: AppColors.error,
              ),
              label: const Text(
                'Clear',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          IconButton(
            tooltip: 'Refresh cart',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: cartState.isLoading
                ? null
                : () => notifier.loadCart(forceValidate: true),
          ),
        ],
      ),
      body: _buildBody(context, cartState, notifier, isAuth),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CartUiState state,
    CartNotifier notifier,
    bool isAuth,
  ) {
    if (state.isLoading && state.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: const [
          ShimmerBox(height: 150),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 150),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 190),
        ],
      );
    }

    if (state.errorMessage != null && state.isEmpty) {
      return BuildoraErrorState(
        message: state.errorMessage!,
        onRetry: () => notifier.loadCart(forceValidate: true),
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
                  icon: Icons.shopping_cart_outlined,
                  title: 'Your Cart is Empty',
                  subtitle:
                      'Explore certified construction materials, tools, and supplies from verified BUILDORA 60 vendors.',
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: 220,
                  child: BuildoraPrimaryButton(
                    key: const Key('empty_cart_browse_button'),
                    label: 'Browse Materials',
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
        final isWide = constraints.maxWidth >= AppDimensions.tabletMinWidth;
        final groups = state.vendorGroups;

        final banners = <Widget>[
          if (state.isValidating)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (state.errorMessage != null)
            _NoticeBanner(
              icon: Icons.error_outline_rounded,
              toneColor: AppColors.error,
              bgColor: AppColors.errorBg,
              message: state.errorMessage!,
              actionLabel: isAuth ? 'Retry' : null,
              onAction: isAuth ? notifier.retryGuestMerge : null,
              onDismiss: notifier.dismissNotice,
            ),
          if (state.validationNotice != null)
            _NoticeBanner(
              icon: Icons.info_outline_rounded,
              toneColor: AppColors.brandOrange700,
              bgColor: AppColors.brandOrange50,
              message: state.validationNotice!,
              onDismiss: notifier.dismissNotice,
            ),
          if (state.hasBlockingIssues)
            const _NoticeBanner(
              icon: Icons.warning_amber_rounded,
              toneColor: AppColors.warning,
              bgColor: AppColors.warningBg,
              message:
                  'Some items need attention (stock limits or availability). Adjust or remove flagged items before checkout.',
            ),
        ];

        final vendorWidgets = groups
            .map(
              (group) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: CartVendorGroupCard(
                  group: group,
                  pendingLineKeys: state.pendingLineKeys,
                  onOpenProduct: (it) => context.push(
                    '/products/${Uri.encodeComponent(it.slug)}',
                  ),
                  onChangeQuantity: _handleChangeQuantity,
                  onRemoveItem: _handleRemoveItem,
                  onMoveToWishlist: _handleMoveToWishlist,
                ),
              ),
            )
            .toList(growable: false);

        final summaryWidget = CartPriceSummaryCard(
          summary: state.summary,
          hasBlockingIssues: state.hasBlockingIssues,
          isGuest: !isAuth,
          onCheckoutHook: () => _handleCheckoutHook(state),
        );

        return RefreshIndicator(
          color: AppColors.brandBlue800,
          onRefresh: () => notifier.loadCart(forceValidate: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...banners,
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 7,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: vendorWidgets,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            flex: 4,
                            child: summaryWidget,
                          ),
                        ],
                      )
                    else ...[
                      ...vendorWidgets,
                      summaryWidget,
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final IconData icon;
  final Color toneColor;
  final Color bgColor;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  const _NoticeBanner({
    required this.icon,
    required this.toneColor,
    required this.bgColor,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: toneColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: toneColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: toneColor,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          if (onDismiss != null)
            IconButton(
              icon: Icon(Icons.close_rounded, size: 16, color: toneColor),
              onPressed: onDismiss,
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }
}
