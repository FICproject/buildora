import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../../home/presentation/widgets/home_top_bar.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/entities/cart_entities.dart';
import '../../domain/repositories/cart_repository.dart';
import '../providers/cart_providers.dart';
import '../widgets/cart_charge_info_modals.dart';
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
  final TextEditingController _couponController = TextEditingController();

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
    _couponController.dispose();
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

  Future<void> _handleCheckoutHook(CartUiState state) async {
    final isAuth = ref.read(authFoundationProvider).isAuthenticated;
    if (!isAuth) {
      final wantsSignIn =
          await BuildoraFeedback.showSignInRequiredDialog(context);
      if (wantsSignIn && mounted) {
        final encoded = Uri.encodeComponent(RouteNames.checkout);
        context.push('${RouteNames.login}?from=$encoded');
      }
      return;
    }
    context.push(RouteNames.checkout);
  }

  Future<void> _applyCartCoupon() async {
    final code = _couponController.text.trim();
    if (code.isEmpty) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Enter a promo code to apply.',
        tone: BuildoraFeedbackTone.info,
      );
      return;
    }
    final ok = await ref.read(checkoutProvider.notifier).applyCoupon(code);
    if (!mounted) return;
    final msg = ref.read(checkoutProvider).couponMessage;
    if (msg != null && msg.isNotEmpty) {
      BuildoraFeedback.showSnackbar(
        context,
        message: msg,
        tone: ok ? BuildoraFeedbackTone.success : BuildoraFeedbackTone.error,
      );
    }
  }

  Future<void> _openGstinSheet(CheckoutUiState checkoutState) async {
    final res = await BuildoraGstinModal.show(
      context,
      initialGstin: checkoutState.gstin,
      initialCompanyName: checkoutState.companyName,
      initialSaveToProfile: checkoutState.saveGstToProfile,
    );
    if (!mounted || res == null) return;
    await ref.read(checkoutProvider.notifier).updateGstDetails(
          isBusinessOrder: true,
          gstin: res.gstin,
          companyName: res.companyName,
          saveToProfile: res.saveToProfile,
          revalidate: false,
        );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: 'GSTIN ${res.gstin} applied to order.',
      tone: BuildoraFeedbackTone.success,
    );
  }

  Future<void> _openQuickCheckoutModal(CartUiState state) async {
    final shell = ref.read(appShellProvider);
    final checkoutState = ref.read(checkoutProvider);
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppColors.brandOrange600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Express Order Review',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Site Pincode: ${shell.city} • ${shell.pincode} (${shell.etaText})',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              '${state.totalQuantity} units • Estimated ${AppConstants.formatInr(state.summary.estimatedTotal)}'
              '${checkoutState.appliedCouponCode != null ? ' • Coupon ${checkoutState.appliedCouponCode}' : ''}'
              '${checkoutState.isBusinessOrder && checkoutState.gstin.isNotEmpty ? ' • GSTIN ${checkoutState.gstin}' : ''}',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              key: const Key('quick_checkout_continue_btn'),
              label: 'Confirm Address & Pay',
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
          ),
        ),
      ),
    );
    if (proceed == true && mounted) {
      context.push(RouteNames.checkout);
    }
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
        final shell = ref.watch(appShellProvider);
        final checkoutState = ref.watch(checkoutProvider);
        final freeThreshold =
            state.summary.freeDeliveryThreshold ??
            shell.freeDeliveryThreshold ??
            1000.0;
        final cartSub = state.summary.discountedSubtotal;
        final freeRemaining = (freeThreshold - cartSub).clamp(0.0, freeThreshold);
        final freeProgress = freeThreshold > 0
            ? (cartSub / freeThreshold).clamp(0.0, 1.0)
            : 1.0;

        final banners = <Widget>[
          if (state.isValidating)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          Container(
            key: const Key('cart_free_delivery_progress'),
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: freeRemaining <= 0
                  ? AppColors.successBg
                  : AppColors.brandBlue50,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: freeRemaining <= 0
                    ? AppColors.success.withValues(alpha: 0.35)
                    : AppColors.brandBlue100,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      freeRemaining <= 0
                          ? Icons.verified_rounded
                          : Icons.local_shipping_outlined,
                      size: 16,
                      color: freeRemaining <= 0
                          ? AppColors.actionGreen
                          : AppColors.brandBlue900,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        freeRemaining <= 0
                            ? 'Free Site Delivery Unlocked (Orders ₹${freeThreshold.round()}+)'
                            : 'Add ${AppConstants.formatInr(freeRemaining)} more for FREE site delivery!',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: freeRemaining <= 0
                                  ? AppColors.actionGreenDark
                                  : AppColors.brandBlue900,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: freeProgress,
                    minHeight: 5,
                    backgroundColor: Colors.white,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      freeRemaining <= 0
                          ? AppColors.actionGreen
                          : AppColors.brandOrange500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            key: const Key('cart_location_bar'),
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(
                  shell.isServiceable
                      ? Icons.location_on_outlined
                      : Icons.location_off_outlined,
                  size: 17,
                  color: shell.isServiceable
                      ? AppColors.brandOrange600
                      : AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Delivering to ${shell.city} • ${shell.pincode}${shell.etaText.isNotEmpty ? ' (${shell.etaText})' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const Key('cart_change_location_btn'),
                  onTap: () => showBuildoraLocationSelector(context, ref),
                  child: Text(
                    'Change',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandBlue700,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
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

        final addonsCard = _CartSiteAddonsCard(
          couponController: _couponController,
          appliedCouponCode: checkoutState.appliedCouponCode,
          isApplyingCoupon: checkoutState.isApplyingCoupon,
          unloadingRequired: checkoutState.unloadingRequired,
          gstin: checkoutState.isBusinessOrder ? checkoutState.gstin : null,
          onApplyCoupon: _applyCartCoupon,
          onRemoveCoupon: () {
            _couponController.clear();
            ref.read(checkoutProvider.notifier).removeCoupon();
          },
          onToggleUnloading: (v) => ref
              .read(checkoutProvider.notifier)
              .toggleUnloading(v, revalidate: false),
          onOpenGstinModal: () => _openGstinSheet(checkoutState),
          onClearGstin: () => ref.read(checkoutProvider.notifier).updateGstDetails(
                isBusinessOrder: false,
                gstin: '',
                companyName: '',
                revalidate: false,
              ),
        );

        final summaryWidget = CartPriceSummaryCard(
          summary: state.summary,
          hasBlockingIssues: state.hasBlockingIssues,
          isGuest: !isAuth,
          freeDeliveryThreshold: freeThreshold,
          unloadingRequired: checkoutState.unloadingRequired,
          appliedCouponCode: checkoutState.appliedCouponCode,
          gstin: checkoutState.isBusinessOrder ? checkoutState.gstin : null,
          onCheckoutHook: () => _handleCheckoutHook(state),
          onQuickCheckout:
              isAuth ? () => _openQuickCheckoutModal(state) : null,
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                addonsCard,
                                const SizedBox(height: AppSpacing.md),
                                summaryWidget,
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      ...vendorWidgets,
                      addonsCard,
                      const SizedBox(height: AppSpacing.md),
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

class _CartSiteAddonsCard extends StatelessWidget {
  final TextEditingController couponController;
  final String? appliedCouponCode;
  final bool isApplyingCoupon;
  final bool unloadingRequired;
  final String? gstin;
  final VoidCallback onApplyCoupon;
  final VoidCallback onRemoveCoupon;
  final ValueChanged<bool> onToggleUnloading;
  final VoidCallback onOpenGstinModal;
  final VoidCallback onClearGstin;

  const _CartSiteAddonsCard({
    required this.couponController,
    this.appliedCouponCode,
    required this.isApplyingCoupon,
    required this.unloadingRequired,
    this.gstin,
    required this.onApplyCoupon,
    required this.onRemoveCoupon,
    required this.onToggleUnloading,
    required this.onOpenGstinModal,
    required this.onClearGstin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('cart_coupon_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (appliedCouponCode != null && appliedCouponCode!.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: AppRadius.smAll,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_offer_rounded,
                    size: 16,
                    color: AppColors.actionGreen,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Promo Applied: $appliedCouponCode',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.actionGreenDark,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  TextButton(
                    key: const Key('cart_remove_coupon_btn'),
                    onPressed: onRemoveCoupon,
                    child: const Text('Remove'),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('cart_coupon_input'),
                    controller: couponController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Promo / Coupon Code',
                      hintText: 'e.g. BUILD60',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                BuildoraButton(
                  key: const Key('cart_apply_coupon_btn'),
                  label: 'Apply',
                  fullWidth: false,
                  height: 44,
                  isLoading: isApplyingCoupon,
                  variant: BuildoraButtonVariant.navy,
                  onPressed: onApplyCoupon,
                ),
              ],
            ),
          const Divider(height: AppSpacing.md),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              key: const Key('cart_unloading_toggle'),
              contentPadding: EdgeInsets.zero,
              value: unloadingRequired,
              onChanged: onToggleUnloading,
              title: Text(
                'Site Gate Unloading Helper',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              subtitle: Text(
                'Optional site labour support for heavy loads.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
          ),
          const Divider(height: AppSpacing.md),
          InkWell(
            key: const Key('cart_gstin_trigger'),
            onTap: onOpenGstinModal,
            borderRadius: AppRadius.smAll,
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: AppColors.brandBlue800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gstin != null && gstin!.isNotEmpty
                            ? 'Business GSTIN: $gstin'
                            : 'Add GSTIN for Business Tax Invoice',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandBlue900,
                            ),
                      ),
                      Text(
                        'Claim GST Input Tax Credit (ITC)',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                if (gstin != null && gstin!.isNotEmpty)
                  IconButton(
                    key: const Key('cart_clear_gstin_btn'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onClearGstin,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
