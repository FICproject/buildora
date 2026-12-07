import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/buildora_network_image.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../addresses/domain/entities/address_entities.dart';
import '../../../addresses/domain/repositories/address_repository.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/widgets/cart_charge_info_modals.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../domain/entities/checkout_entities.dart';
import '../providers/checkout_providers.dart';

/// Server-authoritative BUILDORA 60 Checkout Order Summary & Pay-on-Delivery (COD) flow.
/// Phase 10 handles Razorpay Online Payment verification from [RouteNames.payment].
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _gstinController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final Set<String> _collapsedVendorIds = <String>{};
  String? _gstInlineError;
  bool _initialLoadTriggered = false;
  bool _saveGstToProfile = true;

  @override
  void initState() {
    super.initState();
    final existingCheckout = ref.read(checkoutProvider);
    if (existingCheckout.gstin.isNotEmpty) {
      _gstinController.text = existingCheckout.gstin;
    }
    if (existingCheckout.companyName.isNotEmpty) {
      _companyController.text = existingCheckout.companyName;
    }
    _saveGstToProfile = existingCheckout.saveGstToProfile;
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapCheckout());
  }

  Future<void> _bootstrapCheckout() async {
    if (!mounted || _initialLoadTriggered) return;
    _initialLoadTriggered = true;

    final isAuth = ref.read(authFoundationProvider).isAuthenticated;
    if (!isAuth) return;

    final addrState = ref.read(addressListProvider);
    if (!addrState.hasInitialized) {
      await ref.read(addressListProvider.notifier).loadAddresses();
    }
    if (!mounted) return;
    final checkoutState = ref.read(checkoutProvider);
    if (checkoutState.submittedOrder == null) {
      await ref.read(checkoutProvider.notifier).validateCurrentCheckout();
    }
  }

  @override
  void dispose() {
    _couponController.dispose();
    _gstinController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _openAddressPicker() async {
    await context.push('${RouteNames.addresses}?select=1');
    if (!mounted) return;
    if (ref.read(checkoutProvider).submittedOrder == null) {
      await ref.read(checkoutProvider.notifier).validateCurrentCheckout();
    }
  }

  Future<void> _openAddAddress() async {
    await context.push('${RouteNames.addresses}/new');
    if (!mounted) return;
    if (ref.read(checkoutProvider).submittedOrder == null) {
      await ref.read(checkoutProvider.notifier).validateCurrentCheckout();
    }
  }

  Future<void> _openInlineAddAddress() async {
    final created = await showModalBottomSheet<CustomerAddress>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _InlineAddAddressSheet(),
    );
    if (!mounted || created == null) return;
    await ref.read(addressListProvider.notifier).selectDeliveryAddress(created);
    if (!mounted) return;
    if (ref.read(checkoutProvider).submittedOrder == null) {
      await ref.read(checkoutProvider.notifier).validateCurrentCheckout();
    }
  }

  Future<void> _applyCoupon() async {
    final raw = _couponController.text.trim();
    if (raw.isEmpty) {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Enter a promo code to apply.',
        tone: BuildoraFeedbackTone.info,
      );
      return;
    }
    final ok = await ref.read(checkoutProvider.notifier).applyCoupon(raw);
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

  Future<void> _applyGstDetails(bool enabled) async {
    final gstin = _gstinController.text.trim().toUpperCase();
    final company = _companyController.text.trim();

    if (enabled) {
      if (gstin.isEmpty || !CheckoutNotifier.gstinRegex.hasMatch(gstin)) {
        setState(() {
          _gstInlineError =
              'Enter a valid 15-character GSTIN (e.g., 29ABCDE1234F1Z5).';
        });
        return;
      }
      if (company.isNotEmpty && company.length < 2) {
        setState(() {
          _gstInlineError =
              'Business / contractor name must be at least 2 characters.';
        });
        return;
      }
    }

    setState(() => _gstInlineError = null);
    await ref.read(checkoutProvider.notifier).updateGstDetails(
          isBusinessOrder: enabled,
          gstin: enabled ? gstin : '',
          companyName: enabled ? company : '',
          saveToProfile: _saveGstToProfile,
        );
    if (!mounted) return;
    BuildoraFeedback.showSnackbar(
      context,
      message: enabled
          ? 'GST tax invoice details applied.'
          : 'Business GST details cleared.',
      tone: BuildoraFeedbackTone.info,
    );
  }

  Future<void> _handlePlaceCodOrder() async {
    final checkoutState = ref.read(checkoutProvider);
    final val = checkoutState.validation;
    if (val == null || !val.isValid) return;

    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Confirm Pay on Delivery Order?',
      message:
          'Total payable on delivery: ${AppConstants.formatInr(val.payableAmount)} across ${val.vendorGroups.length} supplier order(s). Payment status remains PENDING until collected at delivery.',
      confirmLabel: 'Place Order',
      cancelLabel: 'Review Again',
    );
    if (confirmed != true || !mounted) return;

    final order = await ref.read(checkoutProvider.notifier).submitCodOrder();
    if (!mounted) return;
    if (order == null) {
      final err = ref.read(checkoutProvider).errorMessage ??
          'Unable to place order. Please review checkout alerts.';
      BuildoraFeedback.showSnackbar(
        context,
        message: err,
        tone: BuildoraFeedbackTone.error,
      );
    } else {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Order #${order.orderNumber} placed (Payment Pending).',
        tone: BuildoraFeedbackTone.success,
      );
    }
  }

  Future<void> _handlePlaceWalletOrder(double walletAmount) async {
    final checkoutState = ref.read(checkoutProvider);
    final val = checkoutState.validation;
    if (val == null || !val.isValid) return;

    final confirmed = await BuildoraFeedback.showConfirmDialog(
      context: context,
      title: 'Confirm Buildora Cash Order?',
      message:
          '${AppConstants.formatInr(walletAmount)} will be debited from your Buildora Cash Wallet across ${val.vendorGroups.length} supplier order(s).',
      confirmLabel: 'Pay with Wallet',
      cancelLabel: 'Review Again',
    );
    if (confirmed != true || !mounted) return;

    final order = await ref.read(checkoutProvider.notifier).submitCodOrder();
    if (!mounted) return;
    if (order == null) {
      final err = ref.read(checkoutProvider).errorMessage ??
          'Unable to place order with Buildora Cash. Please try again.';
      BuildoraFeedback.showSnackbar(
        context,
        message: err,
        tone: BuildoraFeedbackTone.error,
      );
    } else {
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Order #${order.orderNumber} paid with Buildora Cash.',
        tone: BuildoraFeedbackTone.success,
      );
    }
  }

  void _openOnlinePaymentGate() {
    final val = ref.read(checkoutProvider).validation;
    if (val == null || !val.isValid) return;
    context.push(RouteNames.payment);
  }

  @override
  Widget build(BuildContext context) {
    final checkoutState = ref.watch(checkoutProvider);
    final cartState = ref.watch(cartProvider);
    final selectedAddress = ref.watch(selectedAddressProvider);
    final addressListState = ref.watch(addressListProvider);

    // Re-validate checkout whenever address selection or cart quantities change.
    ref.listen<CustomerAddress?>(selectedAddressProvider, (prev, next) {
      if (checkoutState.submittedOrder != null) return;
      if (prev?.id != next?.id || prev?.pincode != next?.pincode) {
        ref.read(checkoutProvider.notifier).validateCurrentCheckout();
      }
    });

    ref.listen<int>(
      cartProvider.select((c) => c.totalQuantity * 1000 + c.items.length),
      (prev, next) {
        if (checkoutState.submittedOrder != null) return;
        if (prev != next && next > 0) {
          ref.read(checkoutProvider.notifier).validateCurrentCheckout();
        }
      },
    );

    final submitted = checkoutState.submittedOrder;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(submitted != null ? 'Order Confirmed' : 'Checkout'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (submitted != null) {
              ref.read(checkoutProvider.notifier).resetForNewCheckout();
            }
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.home);
            }
          },
        ),
      ),
      body: SafeArea(
        child: submitted != null
            ? _OrderConfirmedView(
                order: submitted,
                address: selectedAddress,
                onViewOrders: () {
                  ref.read(checkoutProvider.notifier).resetForNewCheckout();
                  context.go(RouteNames.orders);
                },
                onContinueShopping: () {
                  ref.read(checkoutProvider.notifier).resetForNewCheckout();
                  context.go(RouteNames.home);
                },
              )
            : (cartState.isEmpty || cartState.items.isEmpty)
                ? BuildoraEmptyState(
                    icon: Icons.shopping_cart_outlined,
                    title: 'Your cart is empty',
                    subtitle:
                        'Add construction materials from suppliers before proceeding to checkout.',
                    actionLabel: 'Browse Materials',
                    onAction: () => context.go(RouteNames.home),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref
                        .read(checkoutProvider.notifier)
                        .validateCurrentCheckout(),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isTablet = constraints.maxWidth >= 720;
                        final contentWidth =
                            isTablet ? 760.0 : constraints.maxWidth;

                        return SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.lg,
                            AppSpacing.lg,
                            AppSpacing.xxxl,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(maxWidth: contentWidth),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildAddressSection(
                                    selectedAddress: selectedAddress,
                                    isLoadingAddress:
                                        addressListState.isLoading,
                                    validation: checkoutState.validation,
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  if (checkoutState.isValidating &&
                                      checkoutState.validation == null) ...[
                                    const _CheckoutValidatingSkeleton(),
                                  ] else ...[
                                    if (checkoutState.errorMessage != null &&
                                        checkoutState.errorMessage!.isNotEmpty)
                                      _CheckoutValidationAlert(
                                        message: checkoutState.errorMessage!,
                                        onRetry: () => ref
                                            .read(checkoutProvider.notifier)
                                            .validateCurrentCheckout(),
                                      ),
                                    if (checkoutState.validation != null) ...[
                                      _buildDeliveryOptionsCard(checkoutState),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildVendorGroupsSection(
                                        checkoutState.validation!.vendorGroups,
                                      ),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildCouponSection(checkoutState),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildGstSection(checkoutState),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildWalletRedemptionCard(checkoutState),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildPriceSummaryCard(checkoutState),
                                      const SizedBox(height: AppSpacing.lg),
                                      _buildPaymentActionSection(
                                        checkoutState,
                                      ),
                                    ] else if (selectedAddress != null &&
                                        !checkoutState.isValidating) ...[
                                      BuildoraErrorState(
                                        message: checkoutState.errorMessage ??
                                            'Could not verify checkout totals with the server.',
                                        onRetry: () => ref
                                            .read(checkoutProvider.notifier)
                                            .validateCurrentCheckout(),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }

  Widget _buildAddressSection({
    required CustomerAddress? selectedAddress,
    required bool isLoadingAddress,
    required CheckoutValidationSnapshot? validation,
  }) {
    final eligibility = ref.watch(deliveryEligibilityProvider);

    return Container(
      key: const Key('checkout_address_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: 2,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: AppColors.brandBlue700,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      'Delivery Address',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  TextButton(
                    key: const Key('checkout_inline_add_address_btn'),
                    onPressed: _openInlineAddAddress,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('+ Add'),
                  ),
                  TextButton(
                    key: const Key('checkout_change_address_btn'),
                    onPressed: _openAddressPicker,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(selectedAddress == null ? 'Select' : 'Change'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isLoadingAddress && selectedAddress == null)
            const ShimmerBox(height: 64)
          else if (selectedAddress == null) ...[
            Text(
              'No saved delivery address selected yet. Add your construction site, home, or warehouse address to verify serviceability and delivery charges.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                BuildoraButton(
                  key: const Key('checkout_add_address_btn'),
                  label: 'Add Delivery Address',
                  leadingIcon: Icons.add_location_alt_outlined,
                  fullWidth: false,
                  height: 42,
                  onPressed: _openAddAddress,
                ),
                BuildoraButton(
                  label: 'Choose Saved',
                  variant: BuildoraButtonVariant.outline,
                  fullWidth: false,
                  height: 42,
                  onPressed: _openAddressPicker,
                ),
              ],
            ),
          ] else ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: selectedAddress.typeDisplayLabel,
                  tone: selectedAddress.type == DeliveryAddressType.other
                      ? StatusBadgeTone.orange
                      : StatusBadgeTone.info,
                ),
                if (selectedAddress.isDefault)
                  const StatusBadge(
                    label: 'DEFAULT',
                    tone: StatusBadgeTone.success,
                  ),
                Text(
                  selectedAddress.recipientName,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  '• ${selectedAddress.mobile}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              selectedAddress.formattedAddressLine,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textBody,
                    height: 1.35,
                  ),
            ),
            if (selectedAddress.deliveryInstructions != null &&
                selectedAddress.deliveryInstructions!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Note: ${selectedAddress.deliveryInstructions!.trim()}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('checkout_serviceability_banner'),
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: eligibility.isServiceable
                    ? AppColors.successBg
                    : AppColors.errorBg,
                borderRadius: AppRadius.mdAll,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    eligibility.isServiceable
                        ? Icons.verified_rounded
                        : Icons.location_off_rounded,
                    size: 18,
                    color: eligibility.isServiceable
                        ? AppColors.success
                        : AppColors.error,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eligibility.isServiceable
                              ? 'Serviceable Pincode (${selectedAddress.pincode})'
                              : 'Not Serviceable (${selectedAddress.pincode})',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: eligibility.isServiceable
                                        ? AppColors.actionGreenDark
                                        : AppColors.error,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          eligibility.isServiceable
                              ? (eligibility.etaText != null
                                  ? 'Estimated delivery: ${eligibility.etaText}'
                                  : (eligibility.message ??
                                      'Eligible for vendor-direct site delivery.'))
                              : (eligibility.message ??
                                  'Currently unavailable for this pincode. Choose another site address.'),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: eligibility.isServiceable
                                        ? AppColors.textBody
                                        : AppColors.error,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeliveryOptionsCard(CheckoutUiState checkoutState) {
    final val = checkoutState.validation!;
    final svc = val.serviceability;
    final expressAllowed = svc == null || svc.expressAvailable;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Delivery Speed & Site Unloading',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _SpeedOptionChip(
                label: CheckoutDeliverySpeed.asap60.label,
                subtitle: expressAllowed
                    ? (svc?.etaText.isNotEmpty == true
                        ? svc!.etaText
                        : 'Fastest vendor dispatch')
                    : 'Unavailable for pincode',
                selected:
                    checkoutState.deliverySpeed == CheckoutDeliverySpeed.asap60,
                enabled: expressAllowed && !checkoutState.isValidating,
                onTap: () => ref
                    .read(checkoutProvider.notifier)
                    .setDeliverySpeed(CheckoutDeliverySpeed.asap60),
              ),
              _SpeedOptionChip(
                label: CheckoutDeliverySpeed.standard.label,
                subtitle: 'Scheduled slot • Lower fee',
                selected: checkoutState.deliverySpeed ==
                    CheckoutDeliverySpeed.standard,
                enabled: !checkoutState.isValidating,
                onTap: () => ref
                    .read(checkoutProvider.notifier)
                    .setDeliverySpeed(CheckoutDeliverySpeed.standard),
              ),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: checkoutState.unloadingRequired,
              onChanged: checkoutState.isValidating
                  ? null
                  : (v) =>
                      ref.read(checkoutProvider.notifier).toggleUnloading(v),
              title: Text(
                'Site Unloading Support',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              subtitle: Text(
                'Optional helper labour at site gate (fee validated by server).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVendorGroupsSection(List<CheckoutVendorGroup> groups) {
    return Container(
      key: const Key('checkout_vendor_groups'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.storefront_rounded,
                size: 18,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  groups.length > 1
                      ? 'Multi-Vendor Order Summary (${groups.length} Suppliers)'
                      : 'Supplier Fulfilment & Items',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Items are dispatched directly from each verified supplier’s warehouse or registered hub.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (int i = 0; i < groups.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            _VendorGroupCard(
              group: groups[i],
              isExpanded: !_collapsedVendorIds.contains(groups[i].vendorId),
              onToggle: () {
                setState(() {
                  if (_collapsedVendorIds.contains(groups[i].vendorId)) {
                    _collapsedVendorIds.remove(groups[i].vendorId);
                  } else {
                    _collapsedVendorIds.add(groups[i].vendorId);
                  }
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCouponSection(CheckoutUiState checkoutState) {
    final applied = checkoutState.appliedCouponCode;
    return Container(
      key: const Key('checkout_coupon_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Promo / Coupon Code',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (applied != null && applied.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: AppRadius.mdAll,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_offer_rounded,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Applied: $applied',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppColors.actionGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  TextButton(
                    key: const Key('checkout_remove_coupon_btn'),
                    onPressed: checkoutState.isValidating
                        ? null
                        : () {
                            _couponController.clear();
                            ref.read(checkoutProvider.notifier).removeCoupon();
                          },
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: BuildoraTextField(
                    key: const Key('checkout_coupon_input'),
                    controller: _couponController,
                    hint: 'Enter coupon code (e.g. BUILD100)',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                BuildoraButton(
                  key: const Key('checkout_apply_coupon_btn'),
                  label: 'Apply',
                  fullWidth: false,
                  height: 48,
                  isLoading: checkoutState.isApplyingCoupon,
                  variant: BuildoraButtonVariant.navy,
                  onPressed: _applyCoupon,
                ),
              ],
            ),
          ],
          if (checkoutState.couponMessage != null &&
              checkoutState.couponMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              checkoutState.couponMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: checkoutState.couponError
                        ? AppColors.error
                        : AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGstSection(CheckoutUiState checkoutState) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: checkoutState.isBusinessOrder,
              onChanged: checkoutState.isValidating
                  ? null
                  : (v) async {
                      if (!v) {
                        _gstinController.clear();
                        _companyController.clear();
                        await _applyGstDetails(false);
                      } else {
                        await ref
                            .read(checkoutProvider.notifier)
                            .updateGstDetails(
                              isBusinessOrder: true,
                              gstin: _gstinController.text,
                              companyName: _companyController.text,
                            );
                      }
                    },
              title: Text(
                'Business / GST Tax Invoice',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              subtitle: Text(
                'Include your 15-digit GSTIN on vendor tax invoices.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
          ),
          if (checkoutState.isBusinessOrder) ...[
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'GSTIN (15 characters)',
              hint: 'e.g. 29ABCDE1234F1Z5',
              controller: _gstinController,
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraTextField(
              label: 'Business / Contractor Name (Optional)',
              hint: 'e.g. Sri Venkateswara Builders',
              controller: _companyController,
            ),
            const SizedBox(height: AppSpacing.xs),
            Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                key: const Key('checkout_save_gst_checkbox'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _saveGstToProfile,
                onChanged: (v) {
                  setState(() => _saveGstToProfile = v ?? true);
                },
                title: const Text(
                  'Save GSTIN to profile for future orders',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            if (_gstInlineError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _gstInlineError!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: const Key('checkout_open_gstin_modal_btn'),
                  onPressed: () async {
                    final res = await BuildoraGstinModal.show(
                      context,
                      initialGstin: _gstinController.text,
                      initialCompanyName: _companyController.text,
                      initialSaveToProfile: _saveGstToProfile,
                    );
                    if (!mounted || res == null) return;
                    setState(() {
                      _gstinController.text = res.gstin;
                      _companyController.text = res.companyName;
                      _saveGstToProfile = res.saveToProfile;
                    });
                    await _applyGstDetails(true);
                  },
                  child: const Text('Open GST Modal'),
                ),
                BuildoraButton(
                  label: 'Save GST Details',
                  fullWidth: false,
                  height: 40,
                  variant: BuildoraButtonVariant.outline,
                  onPressed: () => _applyGstDetails(true),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWalletRedemptionCard(CheckoutUiState checkoutState) {
    final redemption = ref.watch(walletRedemptionProvider);
    final hasBalance = redemption.availableBalance > 0;
    final canToggle = hasBalance && !checkoutState.isValidating;

    return Container(
      key: const Key('checkout_wallet_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: redemption.applyWallet && redemption.appliedAmount > 0
              ? AppColors.actionGreen
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                size: 20,
                color: AppColors.brandBlue700,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Use Buildora Cash Wallet',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      'Available Balance: ${AppConstants.formatInr(redemption.availableBalance)}',
                      key: const Key('checkout_wallet_balance_label'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const Key('checkout_wallet_toggle'),
                value: redemption.applyWallet && hasBalance,
                activeThumbColor: AppColors.actionGreen,
                onChanged: canToggle
                    ? (val) => ref
                        .read(checkoutProvider.notifier)
                        .toggleWalletRedemption(val)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (!hasBalance)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'No Buildora Cash available. Add funds to redeem on orders.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await context.push('${RouteNames.wallet}/topup');
                    if (mounted &&
                        ref.read(checkoutProvider).submittedOrder == null) {
                      await ref
                          .read(checkoutProvider.notifier)
                          .validateCurrentCheckout();
                    }
                  },
                  child: const Text('Add Money'),
                ),
              ],
            )
          else if (redemption.applyWallet && redemption.appliedAmount > 0)
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: AppRadius.mdAll,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      redemption.fullWalletCovered
                          ? 'Order 100% covered by Buildora Cash (${AppConstants.formatInr(redemption.appliedAmount)}).'
                          : 'Applied ${AppConstants.formatInr(redemption.appliedAmount)} • Remaining payable: ${AppConstants.formatInr(redemption.remainingPayable)}.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.actionGreenDark,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              'Toggle on to redeem up to ${AppConstants.formatInr(redemption.eligibleAmount)} on this order.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
        ],
      ),
    );
  }

  Widget _buildPriceSummaryCard(CheckoutUiState checkoutState) {
    final summary = checkoutState.validation?.summary;
    if (summary == null) return const SizedBox.shrink();

    return Container(
      key: const Key('checkout_price_summary'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Server-Verified Price Details',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (checkoutState.isValidating)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const StatusBadge(
                  label: 'LIVE TOTAL',
                  tone: StatusBadgeTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _PriceLine(
            label: 'Catalogue Subtotal (${summary.itemCount} qty)',
            value: AppConstants.formatInr(summary.subtotal),
          ),
          if (summary.itemDiscount > 0)
            _PriceLine(
              label: 'Catalogue Savings',
              value: '-${AppConstants.formatInr(summary.itemDiscount)}',
              valueColor: AppColors.success,
            ),
          if (summary.couponDiscount > 0)
            _PriceLine(
              label: 'Promo Discount',
              value: '-${AppConstants.formatInr(summary.couponDiscount)}',
              valueColor: AppColors.success,
            ),
          _PriceLine(
            label: 'Delivery Fee',
            value: summary.deliveryFee <= 0
                ? 'FREE'
                : AppConstants.formatInr(summary.deliveryFee),
            valueColor: summary.deliveryFee <= 0 ? AppColors.success : null,
            infoButtonKey: const Key('checkout_delivery_info_btn'),
            onInfoTap: () => BuildoraDeliveryChargeDialog.show(context),
          ),
          if (summary.handlingFee > 0)
            _PriceLine(
              label: 'Handling Charge',
              value: AppConstants.formatInr(summary.handlingFee),
              infoButtonKey: const Key('checkout_handling_info_btn'),
              onInfoTap: () => BuildoraHandlingChargeDialog.show(context),
            ),
          if (summary.unloadingFee > 0)
            _PriceLine(
              label: 'Site Unloading Fee',
              value: AppConstants.formatInr(summary.unloadingFee),
            ),
          _PriceLine(
            label: 'Included GST',
            value: AppConstants.formatInr(summary.gstTotal),
          ),
          if (summary.walletUsed > 0)
            _PriceLine(
              label: 'Buildora Cash Applied',
              value: '-${AppConstants.formatInr(summary.walletUsed)}',
              valueColor: AppColors.success,
            ),
          const Divider(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Final Payable Amount',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              Text(
                AppConstants.formatInr(summary.payableAmount),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandBlue900,
                    ),
              ),
            ],
          ),
          if (summary.estimatedRewardPoints > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const Key('checkout_reward_points_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: AppRadius.smAll,
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.stars_rounded,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You will earn ${summary.estimatedRewardPoints} Reward Points',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: const Color(0xFF92400E),
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        Text(
                          'Credited to Buildora Wallet 3 days after successful delivery',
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
        ],
      ),
    );
  }

  Widget _buildPaymentActionSection(CheckoutUiState checkoutState) {
    final val = checkoutState.validation!;
    final codAllowed =
        val.isValid && val.codConfig.canUseCod(val.payableAmount);
    final walletUsed = val.summary?.walletUsed ?? 0;
    final fullWallet = val.walletConfig?.fullWalletCovered ??
        (checkoutState.applyWallet && val.payableAmount <= 0 && walletUsed > 0);

    return Container(
      key: const Key('checkout_actions_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            fullWallet
                ? 'Complete Payment with Buildora Cash'
                : 'Choose Order Mode',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            fullWallet
                ? 'Your Buildora Cash covers 100% of this order (${AppConstants.formatInr(walletUsed)}). No Razorpay gateway charge is required.'
                : walletUsed > 0
                    ? 'Buildora Cash covers ${AppConstants.formatInr(walletUsed)}. Pay the remaining ${AppConstants.formatInr(val.payableAmount)} via Delivery or Razorpay.'
                    : 'Choose Pay on Delivery (Payment Status: PENDING) or complete verified online payment via Razorpay.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (fullWallet)
            BuildoraButton(
              key: const Key('checkout_full_wallet_button'),
              variant: BuildoraButtonVariant.actionGreen,
              isLoading: checkoutState.isSubmitting,
              leadingIcon: Icons.account_balance_wallet_rounded,
              label:
                  'Pay with Buildora Cash (${AppConstants.formatInr(walletUsed)})',
              onPressed: checkoutState.canSubmit
                  ? () => _handlePlaceWalletOrder(walletUsed)
                  : null,
            )
          else ...[
            BuildoraButton(
              key: const Key('checkout_cod_button'),
              variant: BuildoraButtonVariant.actionGreen,
              isLoading: checkoutState.isSubmitting,
              leadingIcon: Icons.local_shipping_outlined,
              label: codAllowed
                  ? 'Place Order (Pay on Delivery • ${AppConstants.formatInr(val.payableAmount)})'
                  : (!val.codConfig.codEnabled
                      ? 'Pay on Delivery Unavailable'
                      : 'COD Limit Exceeded (Max ${AppConstants.formatInr(val.codConfig.codMaxOrderValue)})'),
              onPressed: (checkoutState.canSubmit && codAllowed)
                  ? _handlePlaceCodOrder
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraButton(
              key: const Key('checkout_online_payment_button'),
              variant: BuildoraButtonVariant.outline,
              leadingIcon: Icons.credit_card_rounded,
              label: walletUsed > 0
                  ? 'Pay ${AppConstants.formatInr(val.payableAmount)} Online with Razorpay'
                  : 'Pay Online with Razorpay',
              onPressed:
                  checkoutState.canSubmit ? _openOnlinePaymentGate : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _SpeedOptionChip extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _SpeedOptionChip({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: AppRadius.mdAll,
      child: Container(
        constraints: const BoxConstraints(minWidth: 145),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: !enabled
              ? AppColors.surfaceSubtle
              : (selected ? AppColors.brandBlue50 : AppColors.surfaceWhite),
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: selected ? AppColors.brandBlue700 : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: !enabled
                        ? AppColors.textMuted
                        : (selected
                            ? AppColors.brandBlue900
                            : AppColors.textPrimary),
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: !enabled
                        ? AppColors.textMuted
                        : AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VendorGroupCard extends StatelessWidget {
  final CheckoutVendorGroup group;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _VendorGroupCard({
    required this.group,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final pickupDisplay = group.pickupLocationLabel.isNotEmpty
        ? group.pickupLocationLabel
        : (group.pickupCity.isNotEmpty
            ? group.pickupCity
            : 'Verified Supplier Hub');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.scaffoldBg,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: AppRadius.mdAll,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              group.vendorName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (group.vendorVerified)
                              const StatusBadge(
                                label: 'VERIFIED',
                                tone: StatusBadgeTone.success,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pickup Hub: $pickupDisplay',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                        ),
                        if (group.estimatedDeliveryTime.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'ETA: ${group.estimatedDeliveryTime}',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.brandBlue700,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppConstants.formatInr(group.vendorSubtotal),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        '${group.itemCount} item(s)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  for (int idx = 0; idx < group.items.length; idx++) ...[
                    if (idx > 0) const SizedBox(height: AppSpacing.sm),
                    _VendorLineItemRow(item: group.items[idx]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VendorLineItemRow extends StatelessWidget {
  final CheckoutLineItem item;

  const _VendorLineItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: AppRadius.smAll,
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: BuildoraNetworkImage(
            imageUrl: item.imageUrl,
            width: 44,
            height: 44,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                'Qty ${item.quantity} ${item.unit} × ${AppConstants.formatInr(item.unitPrice)} • GST ${item.gstRate.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          AppConstants.formatInr(item.totalAmount),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _PriceLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onInfoTap;
  final Key? infoButtonKey;

  const _PriceLine({
    required this.label,
    required this.value,
    this.valueColor,
    this.onInfoTap,
    this.infoButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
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
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? AppColors.textPrimary,
                ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutValidationAlert extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CheckoutValidationAlert({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                InkWell(
                  onTap: onRetry,
                  child: Text(
                    'Retry Server Validation',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutValidatingSkeleton extends StatelessWidget {
  const _CheckoutValidatingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        ShimmerBox(height: 110),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(height: 180),
        SizedBox(height: AppSpacing.md),
        ShimmerBox(height: 140),
      ],
    );
  }
}

class _OrderConfirmedView extends StatelessWidget {
  final CheckoutSubmittedOrder order;
  final CustomerAddress? address;
  final VoidCallback onViewOrders;
  final VoidCallback onContinueShopping;

  const _OrderConfirmedView({
    required this.order,
    required this.address,
    required this.onViewOrders,
    required this.onContinueShopping,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            key: const Key('checkout_order_confirmed_card'),
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRadius.xlAll,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: AppRadius.xlAll,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 38,
                      color: AppColors.success,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Order Placed Successfully!',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Order #${order.orderNumber}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.brandBlue700,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _PriceLine(label: 'Order Status', value: order.status),
                _PriceLine(
                  label: 'Payment Method',
                  value: order.paymentMethod == 'COD'
                      ? 'Pay on Delivery (COD)'
                      : order.paymentMethod,
                ),
                _PriceLine(
                  label: 'Payment Status',
                  value: order.paymentStatus,
                  valueColor: AppColors.brandOrange700,
                ),
                _PriceLine(
                  label: 'Vendor Fulfilment Split',
                  value: '${order.vendorGroupCount} supplier order(s)',
                ),
                _PriceLine(
                  label: 'Payable on Delivery',
                  value: AppConstants.formatInr(order.payableAmount),
                ),
                if (order.estimatedDeliveryTime.isNotEmpty)
                  _PriceLine(
                    label: 'Estimated Delivery',
                    value: order.estimatedDeliveryTime,
                  ),
                if (address != null) ...[
                  const Divider(height: AppSpacing.lg),
                  Text(
                    'Delivering to: ${address!.recipientName} • ${address!.formattedAddressLine}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                BuildoraButton(
                  label: 'View My Orders',
                  variant: BuildoraButtonVariant.navy,
                  onPressed: onViewOrders,
                ),
                const SizedBox(height: AppSpacing.sm),
                BuildoraButton(
                  label: 'Continue Shopping',
                  variant: BuildoraButtonVariant.outline,
                  onPressed: onContinueShopping,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineAddAddressSheet extends ConsumerStatefulWidget {
  const _InlineAddAddressSheet();

  @override
  ConsumerState<_InlineAddAddressSheet> createState() =>
      _InlineAddAddressSheetState();
}

class _InlineAddAddressSheetState
    extends ConsumerState<_InlineAddAddressSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _buildingCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Bengaluru');
  final _stateCtrl = TextEditingController(text: 'Karnataka');
  DeliveryAddressType _type = DeliveryAddressType.other;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _pincodeCtrl.dispose();
    _buildingCtrl.dispose();
    _streetCtrl.dispose();
    _areaCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) return;
    setState(() => _submitting = true);
    final res = await ref.read(addressFormProvider.notifier).submit(
          payload: AddressInputPayload(
            type: _type,
            recipientName: _nameCtrl.text.trim(),
            mobile: _mobileCtrl.text.trim(),
            building: _buildingCtrl.text.trim(),
            street: _streetCtrl.text.trim(),
            area: _areaCtrl.text.trim(),
            city: _cityCtrl.text.trim(),
            state: _stateCtrl.text.trim(),
            pincode: _pincodeCtrl.text.trim(),
            isDefault: ref.read(addressListProvider).addresses.isEmpty,
          ),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.success && res.address != null) {
      Navigator.of(context).pop(res.address);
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
    // Keep autoDispose AddressFormNotifier mounted across async submit.
    ref.watch(addressFormProvider);
    return SafeArea(
      key: const Key('checkout_inline_address_sheet'),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.add_location_alt_outlined,
                      color: AppColors.brandOrange600,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Add Site Address',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 6,
                  children: DeliveryAddressType.values
                      .map(
                        (t) => ChoiceChip(
                          label: Text(t.displayLabel),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                BuildoraTextField(
                  key: const Key('inline_addr_name'),
                  controller: _nameCtrl,
                  label: 'Site Contact Name *',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                BuildoraTextField(
                  key: const Key('inline_addr_mobile'),
                  controller: _mobileCtrl,
                  label: 'Mobile Number *',
                  keyboardType: TextInputType.phone,
                  validator: (v) =>
                      v == null || v.trim().length < 10 ? 'Enter 10 digits' : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: BuildoraTextField(
                        key: const Key('inline_addr_pincode'),
                        controller: _pincodeCtrl,
                        label: 'Pincode *',
                        keyboardType: TextInputType.number,
                        validator: (v) => !AppConstants.isValidPincode(v ?? '')
                            ? 'Invalid PIN'
                            : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: BuildoraTextField(
                        key: const Key('inline_addr_city'),
                        controller: _cityCtrl,
                        label: 'City *',
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                BuildoraTextField(
                  key: const Key('inline_addr_building'),
                  controller: _buildingCtrl,
                  label: 'Building / Site Gate *',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                BuildoraTextField(
                  key: const Key('inline_addr_street'),
                  controller: _streetCtrl,
                  label: 'Street / Road *',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                BuildoraTextField(
                  key: const Key('inline_addr_area'),
                  controller: _areaCtrl,
                  label: 'Area / Locality *',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                BuildoraPrimaryButton(
                  key: const Key('inline_addr_save_btn'),
                  label: _submitting ? 'Saving...' : 'Save & Use Address',
                  isLoading: _submitting,
                  onPressed: _submitting ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
