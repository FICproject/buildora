import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/buildora_logo.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/animations/app_animations.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../domain/entities/payment_entities.dart';
import '../providers/payment_providers.dart';

/// Phase 10 Razorpay Payment Selection, SDK Execution, Backend Verification,
/// Failure/Cancellation Recovery, Pending Reconciliation & Retry Screen.
class PaymentScreen extends ConsumerStatefulWidget {
  final String? orderId;

  const PaymentScreen({
    super.key,
    this.orderId,
  });

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen>
    with WidgetsBindingObserver {
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPaymentScreen());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(paymentProvider.notifier).onAppResumed();
    }
  }

  Future<void> _initPaymentScreen() async {
    if (!mounted || _bootstrapped) return;
    _bootstrapped = true;
    await ref
        .read(paymentProvider.notifier)
        .initialize(retryOrderId: widget.orderId);
  }

  Future<void> _handlePayNow() async {
    await ref.read(paymentProvider.notifier).initiatePayment();
  }

  Future<void> _handleRetry() async {
    await ref.read(paymentProvider.notifier).retryPayment();
  }

  Future<void> _handleReconcile() async {
    await ref.read(paymentProvider.notifier).reconcileActivePayment();
    if (!mounted) return;
    final st = ref.read(paymentProvider);
    if (st.phase != PaymentUiPhase.success && st.errorMessage != null) {
      BuildoraFeedback.showSnackbar(
        context,
        message: st.errorMessage!,
        tone: BuildoraFeedbackTone.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paymentState = ref.watch(paymentProvider);
    final checkoutState = ref.watch(checkoutProvider);
    final selectedAddress = ref.watch(selectedAddressProvider);
    final isAuth = ref.watch(authFoundationProvider).isAuthenticated;

    final double? displayAmount =
        paymentState.verificationOutcome?.amountPaid ??
            paymentState.orderHistory?.payableAmount ??
            checkoutState.validation?.payableAmount;

    return PopScope(
      canPop: !paymentState.isBusy,
      child: Scaffold(
        key: const Key('payment_screen_root'),
        backgroundColor: AppColors.scaffoldBg,
        appBar: AppBar(
          title: Text(
            switch (paymentState.phase) {
              PaymentUiPhase.success => 'Payment Confirmed',
              PaymentUiPhase.failed => 'Payment Failed',
              PaymentUiPhase.cancelled => 'Payment Cancelled',
              PaymentUiPhase.pendingVerification => 'Verifying Payment',
              _ => 'Secure Payment',
            },
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: paymentState.isBusy
                ? null
                : () {
                    if (paymentState.phase == PaymentUiPhase.success) {
                      ref.read(paymentProvider.notifier).resetSession();
                      context.go(RouteNames.home);
                    } else if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(RouteNames.checkout);
                    }
                  },
          ),
        ),
        body: SafeArea(
          child: !isAuth
              ? BuildoraEmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Sign in required for payments',
                  subtitle:
                      'Authenticate your customer account to process verified Razorpay payments.',
                  actionLabel: 'Sign In',
                  onAction: () => context.go(RouteNames.login),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final maxWidth = constraints.maxWidth >= 720
                        ? 680.0
                        : constraints.maxWidth;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.xxxl,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: _buildPhaseContent(
                            context: context,
                            state: paymentState,
                            checkoutState: checkoutState,
                            selectedAddress: selectedAddress,
                            displayAmount: displayAmount,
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

  Widget _buildPhaseContent({
    required BuildContext context,
    required PaymentUiState state,
    required CheckoutUiState checkoutState,
    required dynamic selectedAddress,
    required double? displayAmount,
  }) {
    if (state.phase == PaymentUiPhase.loadingConfig) {
      return const Column(
        children: [
          ShimmerBox(height: 110),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 160),
          SizedBox(height: AppSpacing.md),
          ShimmerBox(height: 140),
        ],
      );
    }

    if (state.phase == PaymentUiPhase.success &&
        state.verificationOutcome != null) {
      return _PaymentSuccessCard(
        outcome: state.verificationOutcome!,
        onViewOrder: () {
          final orderRef = state.verificationOutcome!.orderNumber ??
              state.verificationOutcome!.buildoraOrderId ??
              state.pendingOrderNumber ??
              state.pendingOrderId;
          ref.read(paymentProvider.notifier).resetSession();
          if (orderRef != null && orderRef.isNotEmpty) {
            context.go('${RouteNames.orders}/$orderRef');
          } else {
            context.go(RouteNames.orders);
          }
        },
        onContinueShopping: () {
          ref.read(paymentProvider.notifier).resetSession();
          context.go(RouteNames.home);
        },
      );
    }

    if (state.phase == PaymentUiPhase.creatingOrder ||
        state.phase == PaymentUiPhase.gatewayOpen ||
        state.phase == PaymentUiPhase.verifying) {
      return _PaymentProcessingCard(state: state);
    }

    if (state.phase == PaymentUiPhase.pendingVerification) {
      return _PaymentPendingVerificationCard(
        state: state,
        onRefreshStatus: _handleReconcile,
        onViewOrders: () {
          ref.read(paymentProvider.notifier).resetSession();
          context.go(RouteNames.orders);
        },
      );
    }

    if (state.phase == PaymentUiPhase.failed ||
        state.phase == PaymentUiPhase.cancelled ||
        state.phase == PaymentUiPhase.configError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PaymentRecoveryCard(
            state: state,
            onRetry: _handleRetry,
            onCheckStatus: _handleReconcile,
            onReturnCheckout: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RouteNames.checkout);
              }
            },
          ),
          if (state.orderHistory != null &&
              state.orderHistory!.attempts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _PaymentAttemptHistoryCard(history: state.orderHistory!),
          ],
        ],
      );
    }

    // Default Ready / Payment Method Selection Screen
    final cfg = state.gatewayConfig;
    final hasCheckoutOrRetry = (displayAmount != null && displayAmount > 0) &&
        (state.pendingOrderId != null ||
            (checkoutState.validation?.isValid ?? false));

    if (!hasCheckoutOrRetry) {
      return BuildoraEmptyState(
        icon: Icons.shopping_bag_outlined,
        title: 'No Active Checkout Session',
        subtitle:
            'Validate your cart and delivery address on the Checkout screen before paying online.',
        actionLabel: 'Go to Checkout',
        onAction: () => context.go(RouteNames.checkout),
      );
    }

    final methods = _buildSupportedMethodOptions(cfg?.enabledMethods);

    return Column(
      key: const Key('payment_selection_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PayableBannerCard(
          amount: displayAmount,
          mode: cfg?.mode ?? PaymentGatewayMode.test,
          orderNumber: state.pendingOrderNumber,
          vendorCount: checkoutState.validation?.vendorGroups.length,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (selectedAddress != null) ...[
          _DeliveryAddressCompactCard(
            recipientName: selectedAddress.recipientName,
            mobile: selectedAddress.mobile,
            formattedAddress: selectedAddress.formattedAddressLine,
            label: selectedAddress.typeDisplayLabel,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Container(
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
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: AppColors.brandBlue700,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Available Razorpay Payment Methods',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Card details, UPI PIN, and bank logins are collected securely inside Razorpay Checkout — never stored by BUILDORA 60.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
              ),
              if (cfg?.upiUnavailableReason != null &&
                  cfg!.upiUnavailableReason!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Text(
                    cfg.upiUnavailableReason!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.brandOrange700,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              for (int i = 0; i < methods.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _PaymentMethodTile(
                  option: methods[i],
                  selected: state.selectedMethodCode == methods[i].code,
                  onTap: () => ref
                      .read(paymentProvider.notifier)
                      .selectMethod(methods[i].code),
                ),
              ],
            ],
          ),
        ),
        if (state.orderHistory != null &&
            state.orderHistory!.attempts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _PaymentAttemptHistoryCard(history: state.orderHistory!),
        ],
        const SizedBox(height: AppSpacing.xl),
        BuildoraButton(
          key: const Key('payment_pay_now_button'),
          variant: BuildoraButtonVariant.actionGreen,
          isLoading: state.isBusy,
          leadingIcon: Icons.lock_rounded,
          label: 'Pay Now • ${AppConstants.formatInr(displayAmount)}',
          onPressed: state.canInitiatePayment ? _handlePayNow : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.verified_user_outlined,
              size: 15,
              color: AppColors.success,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '256-bit Encrypted • Authoritative Backend Verification',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<_PaymentMethodOption> _buildSupportedMethodOptions(
    RazorpayEnabledMethods? m,
  ) {
    final methods = <_PaymentMethodOption>[];
    if (m?.upiIntent ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'upi_intent',
          title: 'UPI Apps (GPay / PhonePe / Paytm)',
          subtitle: 'Instant UPI intent approval via installed apps',
          icon: Icons.qr_code_2_rounded,
        ),
      );
    }
    if (m?.upi ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'upi',
          title: 'UPI ID / VPA Collect',
          subtitle: 'Pay using your registered @upi handle',
          icon: Icons.alternate_email_rounded,
        ),
      );
    }
    if (m?.card ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'card',
          title: 'Credit / Debit Cards',
          subtitle: 'Visa, Mastercard, RuPay, Amex supported cleanly',
          icon: Icons.credit_card_rounded,
        ),
      );
    }
    if (m?.netbanking ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'netbanking',
          title: 'Net Banking',
          subtitle: 'All major Indian retail & corporate banks',
          icon: Icons.account_balance_rounded,
        ),
      );
    }
    if (m?.wallet ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'wallet',
          title: 'Digital Wallets',
          subtitle: 'Supported Razorpay merchant mobile wallets',
          icon: Icons.account_balance_wallet_rounded,
        ),
      );
    }
    if (m?.paylater ?? false) {
      methods.add(
        const _PaymentMethodOption(
          code: 'paylater',
          title: 'Pay Later',
          subtitle: 'Short-term credit partners enabled on gateway',
          icon: Icons.schedule_rounded,
        ),
      );
    }
    if (methods.isEmpty) {
      methods.add(
        const _PaymentMethodOption(
          code: 'razorpay',
          title: 'Razorpay Checkout',
          subtitle: 'View methods inside secure Razorpay Checkout sheet',
          icon: Icons.security_rounded,
        ),
      );
    }
    return methods;
  }
}

class _PaymentMethodOption {
  final String code;
  final String title;
  final String subtitle;
  final IconData icon;

  const _PaymentMethodOption({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class _PaymentMethodTile extends StatelessWidget {
  final _PaymentMethodOption option;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentMethodTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandBlue50 : AppColors.scaffoldBg,
      borderRadius: AppRadius.mdAll,
      child: InkWell(
        key: Key('payment_method_${option.code}'),
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdAll,
            border: Border.all(
              color: selected ? AppColors.brandBlue700 : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.brandBlue900
                      : AppColors.surfaceWhite,
                  borderRadius: AppRadius.smAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  option.icon,
                  size: 20,
                  color: selected ? Colors.white : AppColors.brandBlue800,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.brandBlue700 : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayableBannerCard extends StatelessWidget {
  final double amount;
  final PaymentGatewayMode mode;
  final String? orderNumber;
  final int? vendorCount;

  const _PayableBannerCard({
    required this.amount,
    required this.mode,
    this.orderNumber,
    this.vendorCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('payment_payable_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.brandBlue900,
        borderRadius: AppRadius.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'SERVER-VERIFIED PAYABLE',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.brandBlue100,
                      letterSpacing: 0.7,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (mode == PaymentGatewayMode.test)
                const StatusBadge(
                  label: 'TEST MODE',
                  tone: StatusBadgeTone.orange,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppConstants.formatInr(amount),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (orderNumber != null && orderNumber!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Order Reference: #$orderNumber',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.brandBlue100,
                  ),
            ),
          ] else if (vendorCount != null && vendorCount! > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              vendorCount! > 1
                  ? 'Single checkout covering $vendorCount supplier orders'
                  : 'Verified single supplier checkout',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.brandBlue100,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryAddressCompactCard extends StatelessWidget {
  final String recipientName;
  final String mobile;
  final String formattedAddress;
  final String label;

  const _DeliveryAddressCompactCard({
    required this.recipientName,
    required this.mobile,
    required this.formattedAddress,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            size: 20,
            color: AppColors.brandBlue700,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(
                      label: label.toUpperCase(),
                      tone: StatusBadgeTone.info,
                    ),
                    Text(
                      '$recipientName • $mobile',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formattedAddress,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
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

class _PaymentProcessingCard extends StatelessWidget {
  final PaymentUiState state;

  const _PaymentProcessingCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final title = switch (state.phase) {
      PaymentUiPhase.creatingOrder => 'Creating Secure Payment Order...',
      PaymentUiPhase.gatewayOpen => 'Razorpay Checkout Open',
      PaymentUiPhase.verifying => 'Verifying Payment with Server...',
      _ => 'Processing Payment...',
    };
    final subtitle = switch (state.phase) {
      PaymentUiPhase.creatingOrder =>
        'Revalidating items, stock, and calculating final authoritative total on the server.',
      PaymentUiPhase.gatewayOpen => state.externalWalletMessage ??
          'Complete payment inside the Razorpay Checkout window. Do not press back.',
      PaymentUiPhase.verifying =>
        'Checking cryptographic HMAC signature and gateway capture status before confirming your order.',
      _ => 'Please wait while we secure your transaction.',
    };

    return Container(
      key: const Key('payment_processing_card'),
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BuildoraLogo(markSize: 30),
          const SizedBox(height: AppSpacing.xl),
          const CircularProgressIndicator(
            strokeWidth: 3,
            color: AppColors.brandBlue900,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
          ),
        ],
      ),
    );
  }
}

class _PaymentPendingVerificationCard extends StatelessWidget {
  final PaymentUiState state;
  final VoidCallback onRefreshStatus;
  final VoidCallback onViewOrders;

  const _PaymentPendingVerificationCard({
    required this.state,
    required this.onRefreshStatus,
    required this.onViewOrders,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('payment_pending_verification_card'),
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
                color: AppColors.warningBg,
                borderRadius: AppRadius.xlAll,
              ),
              child: const Icon(
                Icons.hourglass_top_rounded,
                size: 36,
                color: AppColors.brandOrange700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Payment Verification in Progress',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.errorMessage ??
                'Your payment authorization is waiting for final confirmation from Razorpay. Do not pay again — tap Refresh Status to verify.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
          ),
          if (state.pendingOrderNumber != null &&
              state.pendingOrderNumber!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Center(
              child: StatusBadge(
                label: 'ORDER #${state.pendingOrderNumber}',
                tone: StatusBadgeTone.warning,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          BuildoraButton(
            key: const Key('payment_refresh_status_button'),
            label: 'Refresh Status',
            leadingIcon: Icons.refresh_rounded,
            isLoading: state.isReconciling,
            variant: BuildoraButtonVariant.navy,
            onPressed: state.isReconciling ? null : onRefreshStatus,
          ),
          const SizedBox(height: AppSpacing.sm),
          BuildoraButton(
            label: 'View My Orders',
            variant: BuildoraButtonVariant.outline,
            onPressed: onViewOrders,
          ),
        ],
      ),
    );
  }
}

class _PaymentSuccessCard extends StatelessWidget {
  final PaymentVerificationOutcome outcome;
  final VoidCallback onViewOrder;
  final VoidCallback onContinueShopping;

  const _PaymentSuccessCard({
    required this.outcome,
    required this.onViewOrder,
    required this.onContinueShopping,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return BuildoraFadeIn(
      duration: reduceMotion ? Duration.zero : BuildoraMotion.fast,
      child: Container(
        key: const Key('payment_success_card'),
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: BuildoraLogo(markSize: 30)),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.65, end: 1.0),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: AppRadius.xlAll,
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    size: 42,
                    color: AppColors.success,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Payment Successful',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.actionGreenDark,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Verified by BUILDORA 60 Server & Razorpay',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (outcome.amountPaid != null)
              _KeyValueLine(
                label: 'Amount Paid',
                value: AppConstants.formatInr(outcome.amountPaid!),
                bold: true,
              ),
            if (outcome.orderNumber != null && outcome.orderNumber!.isNotEmpty)
              _KeyValueLine(
                label: 'Order ID',
                value: '#${outcome.orderNumber}',
              ),
            if (outcome.paymentId != null && outcome.paymentId!.isNotEmpty)
              _KeyValueLine(
                label: 'Transaction Reference',
                value: outcome.paymentId!,
              ),
            _KeyValueLine(
              label: 'Payment Method',
              value: outcome.paymentChannelDetails?.isNotEmpty == true
                  ? outcome.paymentChannelDetails!
                  : outcome.paymentMethod,
            ),
            if (outcome.timestamp != null && outcome.timestamp!.isNotEmpty)
              _KeyValueLine(
                label: 'Verified Timestamp',
                value: outcome.timestamp!,
              ),
            const SizedBox(height: AppSpacing.xl),
            BuildoraButton(
              key: const Key('payment_view_order_button'),
              label: 'View Order',
              variant: BuildoraButtonVariant.navy,
              onPressed: onViewOrder,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraButton(
              key: const Key('payment_continue_shopping_button'),
              label: 'Continue Shopping',
              variant: BuildoraButtonVariant.outline,
              onPressed: onContinueShopping,
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentRecoveryCard extends StatelessWidget {
  final PaymentUiState state;
  final VoidCallback onRetry;
  final VoidCallback onCheckStatus;
  final VoidCallback onReturnCheckout;

  const _PaymentRecoveryCard({
    required this.state,
    required this.onRetry,
    required this.onCheckStatus,
    required this.onReturnCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final isCancelled = state.phase == PaymentUiPhase.cancelled;
    final isConfigErr = state.phase == PaymentUiPhase.configError;
    final cardKey = isCancelled
        ? const Key('payment_cancelled_card')
        : const Key('payment_failed_card');

    return Container(
      key: cardKey,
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
                color: isCancelled ? AppColors.warningBg : AppColors.errorBg,
                borderRadius: AppRadius.xlAll,
              ),
              child: Icon(
                isCancelled
                    ? Icons.cancel_outlined
                    : Icons.error_outline_rounded,
                size: 38,
                color: isCancelled ? AppColors.brandOrange700 : AppColors.error,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            isCancelled
                ? 'Payment Cancelled'
                : isConfigErr
                    ? 'Payment Gateway Configuration Required'
                    : 'Payment Failed',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.errorMessage ??
                (isCancelled
                    ? 'Razorpay Checkout was closed before payment completed. No duplicate charge occurred.'
                    : 'Your order payment could not be confirmed by the server.'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
          ),
          if (state.pendingOrderNumber != null &&
              state.pendingOrderNumber!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Center(
              child: StatusBadge(
                label: 'ORDER #${state.pendingOrderNumber} • RETRY SAFE',
                tone: StatusBadgeTone.warning,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (!isConfigErr && state.canRetry) ...[
            BuildoraButton(
              key: const Key('payment_retry_button'),
              label: 'Retry Payment',
              leadingIcon: Icons.refresh_rounded,
              variant: BuildoraButtonVariant.actionGreen,
              onPressed: onRetry,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.pendingOrderId != null) ...[
            BuildoraButton(
              key: const Key('payment_check_status_button'),
              label: 'Check Payment Status',
              isLoading: state.isReconciling,
              variant: BuildoraButtonVariant.navy,
              onPressed: state.isReconciling ? null : onCheckStatus,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          BuildoraButton(
            key: const Key('payment_back_checkout_button'),
            label: 'Return to Checkout',
            variant: BuildoraButtonVariant.outline,
            onPressed: onReturnCheckout,
          ),
        ],
      ),
    );
  }
}

class _PaymentAttemptHistoryCard extends StatelessWidget {
  final OrderPaymentHistorySnapshot history;

  const _PaymentAttemptHistoryCard({required this.history});

  @override
  Widget build(BuildContext context) {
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
            'Payment Attempt History (${history.attempts.length})',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final attempt in history.attempts) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.scaffoldBg,
                borderRadius: AppRadius.smAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attempt #${attempt.attemptNumber} • ${AppConstants.formatInr(attempt.amount)}',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        if (attempt.razorpayOrderId != null &&
                            attempt.razorpayOrderId!.isNotEmpty)
                          Text(
                            attempt.razorpayOrderId!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                          ),
                        if (attempt.failureReason != null &&
                            attempt.failureReason!.isNotEmpty)
                          Text(
                            attempt.failureReason!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                    ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  StatusBadge.fromStatus(attempt.status.name),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KeyValueLine extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _KeyValueLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                    color:
                        bold ? AppColors.brandBlue900 : AppColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
