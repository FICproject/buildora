import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../data/datasources/checkout_remote_datasource.dart';
import '../../data/repositories/checkout_repository_impl.dart';
import '../../domain/entities/checkout_entities.dart';
import '../../domain/repositories/checkout_repository.dart';

final checkoutRemoteDataSourceProvider =
    Provider<CheckoutRemoteDataSource>((ref) {
  return CheckoutRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final checkoutRepositoryProvider = Provider<CheckoutRepository>((ref) {
  return CheckoutRepositoryImpl(
    remoteDataSource: ref.watch(checkoutRemoteDataSourceProvider),
  );
});

class CheckoutUiState {
  final bool isValidating;
  final bool isSubmitting;
  final bool isApplyingCoupon;
  final CheckoutValidationSnapshot? validation;
  final CheckoutDeliverySpeed deliverySpeed;
  final bool unloadingRequired;
  final bool isBusinessOrder;
  final bool saveGstToProfile;
  final bool applyWallet;
  final String gstin;
  final String companyName;
  final String? appliedCouponCode;
  final String? couponMessage;
  final bool couponError;
  final String? errorMessage;
  final String? idempotencyKey;
  final CheckoutSubmittedOrder? submittedOrder;

  const CheckoutUiState({
    this.isValidating = false,
    this.isSubmitting = false,
    this.isApplyingCoupon = false,
    this.validation,
    this.deliverySpeed = CheckoutDeliverySpeed.asap60,
    this.unloadingRequired = false,
    this.isBusinessOrder = false,
    this.saveGstToProfile = true,
    this.applyWallet = false,
    this.gstin = '',
    this.companyName = '',
    this.appliedCouponCode,
    this.couponMessage,
    this.couponError = false,
    this.errorMessage,
    this.idempotencyKey,
    this.submittedOrder,
  });

  bool get canSubmit =>
      !isValidating &&
      !isSubmitting &&
      validation != null &&
      validation!.isValid &&
      validation!.vendorGroups.isNotEmpty;

  CheckoutUiState copyWith({
    bool? isValidating,
    bool? isSubmitting,
    bool? isApplyingCoupon,
    CheckoutValidationSnapshot? validation,
    bool clearValidation = false,
    CheckoutDeliverySpeed? deliverySpeed,
    bool? unloadingRequired,
    bool? isBusinessOrder,
    bool? saveGstToProfile,
    bool? applyWallet,
    String? gstin,
    String? companyName,
    String? appliedCouponCode,
    bool clearCoupon = false,
    String? couponMessage,
    bool clearCouponMessage = false,
    bool? couponError,
    String? errorMessage,
    bool clearError = false,
    String? idempotencyKey,
    bool clearIdempotencyKey = false,
    CheckoutSubmittedOrder? submittedOrder,
    bool clearSubmittedOrder = false,
  }) {
    return CheckoutUiState(
      isValidating: isValidating ?? this.isValidating,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isApplyingCoupon: isApplyingCoupon ?? this.isApplyingCoupon,
      validation: clearValidation ? null : (validation ?? this.validation),
      deliverySpeed: deliverySpeed ?? this.deliverySpeed,
      unloadingRequired: unloadingRequired ?? this.unloadingRequired,
      isBusinessOrder: isBusinessOrder ?? this.isBusinessOrder,
      saveGstToProfile: saveGstToProfile ?? this.saveGstToProfile,
      applyWallet: applyWallet ?? this.applyWallet,
      gstin: gstin ?? this.gstin,
      companyName: companyName ?? this.companyName,
      appliedCouponCode:
          clearCoupon ? null : (appliedCouponCode ?? this.appliedCouponCode),
      couponMessage:
          clearCouponMessage ? null : (couponMessage ?? this.couponMessage),
      couponError: couponError ?? this.couponError,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      idempotencyKey:
          clearIdempotencyKey ? null : (idempotencyKey ?? this.idempotencyKey),
      submittedOrder:
          clearSubmittedOrder ? null : (submittedOrder ?? this.submittedOrder),
    );
  }
}

class CheckoutNotifier extends Notifier<CheckoutUiState> {
  static final RegExp gstinRegex =
      RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
  int _validationToken = 0;

  @override
  CheckoutUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        state = const CheckoutUiState();
      }
    });
    ref.listen<(String, String, String?)>(
      appShellProvider.select((s) => (s.pincode, s.city, s.selectedAddressId)),
      (prev, next) {
        if (prev != next && state.validation != null) {
          unawaited(validateCurrentCheckout());
        }
      },
    );
    return const CheckoutUiState();
  }

  String _ensureIdempotencyKey() {
    if (state.idempotencyKey != null && state.idempotencyKey!.isNotEmpty) {
      return state.idempotencyKey!;
    }
    final custId = ref.read(authFoundationProvider).customerId ?? 'cust';
    final nextKey = 'chk_${custId}_${DateTime.now().microsecondsSinceEpoch}';
    state = state.copyWith(idempotencyKey: nextKey);
    return nextKey;
  }

  void resetForNewCheckout() {
    state = const CheckoutUiState();
  }

  Future<void> validateCurrentCheckout({bool preserveSubmitted = false}) async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        isValidating: false,
        clearValidation: true,
        errorMessage: 'Please sign in to proceed with checkout.',
      );
      return;
    }

    final cartState = ref.read(cartProvider);
    final selectedAddress = ref.read(selectedAddressProvider);

    if (cartState.isEmpty || cartState.items.isEmpty) {
      state = state.copyWith(
        isValidating: false,
        clearValidation: true,
        errorMessage: 'Your cart is empty. Add materials before checking out.',
      );
      return;
    }

    if (cartState.hasBlockingIssues) {
      state = state.copyWith(
        isValidating: false,
        clearValidation: true,
        errorMessage:
            'Some cart items are unavailable or exceed supplier stock. Please resolve them in Cart.',
      );
      return;
    }

    if (selectedAddress == null) {
      state = state.copyWith(
        isValidating: false,
        clearValidation: true,
        errorMessage: 'Please select or add a delivery address to continue.',
      );
      return;
    }

    final reqId = ++_validationToken;
    state = state.copyWith(
      isValidating: true,
      clearError: true,
      clearSubmittedOrder: !preserveSubmitted,
      clearIdempotencyKey: true,
    );

    try {
      final res = await ref.read(checkoutRepositoryProvider).validateCheckout(
            CheckoutValidateRequest(
              items: cartState.items,
              deliveryAddress: selectedAddress,
              couponCode: state.appliedCouponCode,
              deliverySpeed: state.deliverySpeed,
              unloadingRequired: state.unloadingRequired,
              isBusinessOrder: state.isBusinessOrder,
              gstin: state.isBusinessOrder ? state.gstin : null,
              companyName: state.isBusinessOrder ? state.companyName : null,
              applyWallet: state.applyWallet,
            ),
          );
      if (reqId != _validationToken) return;
      state = state.copyWith(
        isValidating: false,
        validation: res,
        errorMessage: res.isValid
            ? null
            : (res.errors.isNotEmpty
                ? res.errors.join(' ')
                : 'Checkout validation failed.'),
        clearError: res.isValid,
      );
    } catch (e) {
      if (reqId != _validationToken) return;
      state = state.copyWith(
        isValidating: false,
        clearValidation: true,
        errorMessage: e is CheckoutFailure
            ? e.message
            : 'Unable to validate checkout right now.',
      );
    }
  }

  Future<void> setDeliverySpeed(CheckoutDeliverySpeed speed) async {
    if (state.deliverySpeed == speed) return;
    state = state.copyWith(deliverySpeed: speed);
    await validateCurrentCheckout();
  }

  Future<void> toggleUnloading(bool required, {bool revalidate = true}) async {
    if (state.unloadingRequired == required) return;
    state = state.copyWith(unloadingRequired: required);
    if (revalidate) {
      await validateCurrentCheckout();
    }
  }

  Future<void> toggleWalletRedemption(bool useWallet) async {
    if (state.applyWallet == useWallet) return;
    state = state.copyWith(applyWallet: useWallet);
    await validateCurrentCheckout();
  }

  Future<void> updateGstDetails({
    required bool isBusinessOrder,
    required String gstin,
    required String companyName,
    bool? saveToProfile,
    bool revalidate = true,
  }) async {
    state = state.copyWith(
      isBusinessOrder: isBusinessOrder,
      saveGstToProfile: saveToProfile ?? state.saveGstToProfile,
      gstin: gstin.trim().toUpperCase(),
      companyName: companyName.trim(),
    );
    if (revalidate) {
      await validateCurrentCheckout();
    }
  }

  Future<bool> applyCoupon(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty || state.isApplyingCoupon) return false;

    final cartSubtotal = state.validation?.summary?.discountedSubtotal ??
        ref.read(cartSummaryProvider).discountedSubtotal;

    state = state.copyWith(
      isApplyingCoupon: true,
      clearCouponMessage: true,
    );

    try {
      final res = await ref.read(checkoutRepositoryProvider).validateCoupon(
            code: code,
            cartSubtotal: cartSubtotal,
          );
      if (!res.success || res.coupon == null) {
        state = state.copyWith(
          isApplyingCoupon: false,
          couponMessage: res.message,
          couponError: true,
        );
        return false;
      }

      state = state.copyWith(
        isApplyingCoupon: false,
        appliedCouponCode: res.coupon!.code,
        couponMessage: res.message,
        couponError: false,
      );
      await validateCurrentCheckout();
      return true;
    } catch (e) {
      state = state.copyWith(
        isApplyingCoupon: false,
        couponMessage: e is CheckoutFailure
            ? e.message
            : 'Unable to validate coupon right now.',
        couponError: true,
      );
      return false;
    }
  }

  Future<void> removeCoupon() async {
    state = state.copyWith(
      clearCoupon: true,
      clearCouponMessage: true,
      couponError: false,
    );
    await validateCurrentCheckout();
  }

  /// Submits a genuine Pay-on-Delivery (COD, paymentStatus = PENDING) order
  /// protected by single-attempt idempotency & timeout reconciliation.
  Future<CheckoutSubmittedOrder?> submitCodOrder() async {
    if (state.isSubmitting) return null;
    if (state.submittedOrder != null) return state.submittedOrder;

    final selectedAddress = ref.read(selectedAddressProvider);
    final cartItems = ref.read(cartProvider).items;
    final val = state.validation;

    if (selectedAddress == null ||
        cartItems.isEmpty ||
        val == null ||
        !val.isValid) {
      state = state.copyWith(
        errorMessage:
            'Please resolve cart and address checks before placing order.',
      );
      return null;
    }

    final isFullWallet = state.applyWallet &&
        (val.walletConfig?.fullWalletCovered ?? (val.payableAmount <= 0));

    if (!isFullWallet && !val.codConfig.canUseCod(val.payableAmount)) {
      state = state.copyWith(
        errorMessage: !val.codConfig.codEnabled
            ? 'Pay on Delivery is currently disabled.'
            : 'Pay on Delivery is available only up to ₹${val.codConfig.codMaxOrderValue.round()}.',
      );
      return null;
    }

    final idemKey = _ensureIdempotencyKey();
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final order = await ref.read(checkoutRepositoryProvider).placeCodOrder(
            request: CheckoutValidateRequest(
              items: cartItems,
              deliveryAddress: selectedAddress,
              couponCode: state.appliedCouponCode,
              deliverySpeed: state.deliverySpeed,
              unloadingRequired: state.unloadingRequired,
              isBusinessOrder: state.isBusinessOrder,
              gstin: state.isBusinessOrder ? state.gstin : null,
              companyName: state.isBusinessOrder ? state.companyName : null,
              applyWallet: state.applyWallet,
            ),
            validatedSnapshot: val,
            idempotencyKey: idemKey,
          );

      await ref.read(cartProvider.notifier).clearCart();
      if (state.applyWallet && (val.summary?.walletUsed ?? 0) > 0) {
        unawaited(
            ref.read(walletProvider.notifier).loadWallet(forceRefresh: true));
      }
      state = state.copyWith(
        isSubmitting: false,
        submittedOrder: order,
        clearError: true,
      );
      return order;
    } on CheckoutFailure catch (e) {
      if (e.isTimeout) {
        // Reconcile recent orders before allowing another submission to prevent duplicates.
        try {
          final existingOrders =
              await ref.read(checkoutRepositoryProvider).fetchRecentOrders();
          final recentMatch = existingOrders.where((o) {
            return (o.payableAmount - val.payableAmount).abs() <= 1 &&
                o.paymentMethod == 'COD';
          }).firstOrNull;
          if (recentMatch != null) {
            await ref.read(cartProvider.notifier).clearCart();
            state = state.copyWith(
              isSubmitting: false,
              submittedOrder: recentMatch,
              clearError: true,
            );
            return recentMatch;
          }
        } catch (_) {
          // Keep same idempotencyKey intact so retry safely hits backend idempotency cache.
        }
      }

      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Order submission failed. Please retry safely.',
      );
      return null;
    }
  }
}

final checkoutProvider =
    NotifierProvider<CheckoutNotifier, CheckoutUiState>(CheckoutNotifier.new);

final checkoutSummaryProvider = Provider<CheckoutSummaryBreakdown?>((ref) {
  return ref.watch(checkoutProvider.select((s) => s.validation?.summary));
});

final vendorCheckoutGroupProvider = Provider<List<CheckoutVendorGroup>>((ref) {
  return ref.watch(
    checkoutProvider.select((s) => s.validation?.vendorGroups ?? const []),
  );
});

final deliveryEligibilityProvider =
    Provider<({bool isServiceable, String? etaText, String? message})>((ref) {
  final svc = ref.watch(
    checkoutProvider.select((s) => s.validation?.serviceability),
  );
  if (svc != null) {
    return (
      isServiceable: svc.isServiceable,
      etaText: svc.etaText.isNotEmpty ? svc.etaText : null,
      message: svc.message.isNotEmpty ? svc.message : null,
    );
  }
  final addrSvc = ref.watch(addressServiceabilityProvider);
  if (addrSvc != null) {
    return (
      isServiceable: addrSvc.isServiceable,
      etaText: addrSvc.etaText.isNotEmpty ? addrSvc.etaText : null,
      message: addrSvc.message.isNotEmpty ? addrSvc.message : null,
    );
  }
  return (isServiceable: false, etaText: null, message: null);
});

final checkoutSubmissionProvider = Provider<
    ({
      bool isSubmitting,
      String? errorMessage,
      CheckoutSubmittedOrder? submittedOrder,
    })>((ref) {
  final s = ref.watch(checkoutProvider);
  return (
    isSubmitting: s.isSubmitting,
    errorMessage: s.errorMessage,
    submittedOrder: s.submittedOrder,
  );
});
