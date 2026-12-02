import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../../addresses/presentation/providers/address_providers.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../data/datasources/payment_remote_datasource.dart';
import '../../data/repositories/payment_repository_impl.dart';
import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_repository.dart';
import '../../services/razorpay_payment_service.dart';

final razorpayPaymentServiceProvider = Provider<RazorpayPaymentService>((ref) {
  final svc = NativeRazorpayPaymentService();
  ref.onDispose(svc.clearListeners);
  return svc;
});

final paymentRemoteDataSourceProvider =
    Provider<PaymentRemoteDataSource>((ref) {
  return PaymentRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepositoryImpl(
    remoteDataSource: ref.watch(paymentRemoteDataSourceProvider),
  );
});

class PaymentUiState {
  final PaymentUiPhase phase;
  final RazorpayGatewayConfig? gatewayConfig;
  final String selectedMethodCode;
  final RazorpayCreatedOrderSession? activeSession;
  final PaymentVerificationOutcome? verificationOutcome;
  final OrderPaymentHistorySnapshot? orderHistory;
  final String? pendingOrderId;
  final String? pendingOrderNumber;
  final String? pendingRazorpayOrderId;
  final String? externalWalletMessage;
  final String? errorMessage;
  final String? idempotencyKey;
  final bool isLoadingHistory;
  final bool isReconciling;

  const PaymentUiState({
    this.phase = PaymentUiPhase.loadingConfig,
    this.gatewayConfig,
    this.selectedMethodCode = 'card',
    this.activeSession,
    this.verificationOutcome,
    this.orderHistory,
    this.pendingOrderId,
    this.pendingOrderNumber,
    this.pendingRazorpayOrderId,
    this.externalWalletMessage,
    this.errorMessage,
    this.idempotencyKey,
    this.isLoadingHistory = false,
    this.isReconciling = false,
  });

  bool get isBusy =>
      phase == PaymentUiPhase.loadingConfig ||
      phase == PaymentUiPhase.creatingOrder ||
      phase == PaymentUiPhase.gatewayOpen ||
      phase == PaymentUiPhase.verifying ||
      isReconciling;

  bool get canInitiatePayment =>
      !isBusy &&
      phase != PaymentUiPhase.success &&
      phase != PaymentUiPhase.configError &&
      (gatewayConfig?.configured ?? false);

  bool get canRetry =>
      !isBusy &&
      phase != PaymentUiPhase.success &&
      (pendingOrderId != null || pendingRazorpayOrderId != null) &&
      (orderHistory?.canRetryPayment ?? true);

  PaymentUiState copyWith({
    PaymentUiPhase? phase,
    RazorpayGatewayConfig? gatewayConfig,
    String? selectedMethodCode,
    RazorpayCreatedOrderSession? activeSession,
    bool clearActiveSession = false,
    PaymentVerificationOutcome? verificationOutcome,
    bool clearOutcome = false,
    OrderPaymentHistorySnapshot? orderHistory,
    bool clearOrderHistory = false,
    String? pendingOrderId,
    String? pendingOrderNumber,
    String? pendingRazorpayOrderId,
    bool clearPendingRefs = false,
    String? externalWalletMessage,
    bool clearExternalWallet = false,
    String? errorMessage,
    bool clearError = false,
    String? idempotencyKey,
    bool clearIdempotencyKey = false,
    bool? isLoadingHistory,
    bool? isReconciling,
  }) {
    return PaymentUiState(
      phase: phase ?? this.phase,
      gatewayConfig: gatewayConfig ?? this.gatewayConfig,
      selectedMethodCode: selectedMethodCode ?? this.selectedMethodCode,
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
      verificationOutcome: clearOutcome
          ? null
          : (verificationOutcome ?? this.verificationOutcome),
      orderHistory:
          clearOrderHistory ? null : (orderHistory ?? this.orderHistory),
      pendingOrderId:
          clearPendingRefs ? null : (pendingOrderId ?? this.pendingOrderId),
      pendingOrderNumber: clearPendingRefs
          ? null
          : (pendingOrderNumber ?? this.pendingOrderNumber),
      pendingRazorpayOrderId: clearPendingRefs
          ? null
          : (pendingRazorpayOrderId ?? this.pendingRazorpayOrderId),
      externalWalletMessage: clearExternalWallet
          ? null
          : (externalWalletMessage ?? this.externalWalletMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      idempotencyKey:
          clearIdempotencyKey ? null : (idempotencyKey ?? this.idempotencyKey),
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      isReconciling: isReconciling ?? this.isReconciling,
    );
  }
}

class PaymentNotifier extends Notifier<PaymentUiState> {
  bool _initiateLock = false;
  bool _handlingCallback = false;

  @override
  PaymentUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        _initiateLock = false;
        _handlingCallback = false;
        ref.read(razorpayPaymentServiceProvider).clearListeners();
        state = const PaymentUiState();
      }
    });
    return const PaymentUiState();
  }

  String _pickDefaultMethod(RazorpayEnabledMethods m) {
    if (m.upiIntent) return 'upi_intent';
    if (m.upi) return 'upi';
    if (m.card) return 'card';
    if (m.netbanking) return 'netbanking';
    if (m.wallet) return 'wallet';
    if (m.paylater) return 'paylater';
    return 'razorpay';
  }

  String _ensureIdempotencyKey() {
    if (state.idempotencyKey != null && state.idempotencyKey!.isNotEmpty) {
      return state.idempotencyKey!;
    }
    final custId = ref.read(authFoundationProvider).customerId ?? 'cust';
    final nextKey = 'pay_${custId}_${DateTime.now().microsecondsSinceEpoch}';
    state = state.copyWith(idempotencyKey: nextKey);
    return nextKey;
  }

  void resetSession() {
    _initiateLock = false;
    _handlingCallback = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();
    state = PaymentUiState(
      phase: (state.gatewayConfig?.configured ?? false)
          ? PaymentUiPhase.ready
          : PaymentUiPhase.loadingConfig,
      gatewayConfig: state.gatewayConfig,
      selectedMethodCode: state.gatewayConfig != null
          ? _pickDefaultMethod(state.gatewayConfig!.enabledMethods)
          : 'card',
    );
  }

  Future<void> initialize({String? retryOrderId}) async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        phase: PaymentUiPhase.failed,
        errorMessage: 'Please sign in to initiate secure online payment.',
      );
      return;
    }

    state = state.copyWith(
      phase: PaymentUiPhase.loadingConfig,
      clearError: true,
      clearOutcome: true,
      clearExternalWallet: true,
      isLoadingHistory: retryOrderId != null && retryOrderId.trim().isNotEmpty,
    );

    try {
      final repo = ref.read(paymentRepositoryProvider);
      final config = await repo.fetchRazorpayConfig();

      OrderPaymentHistorySnapshot? history;
      if (retryOrderId != null && retryOrderId.trim().isNotEmpty) {
        history = await repo.fetchOrderPaymentHistory(retryOrderId.trim());
      }

      if (!config.configured || (config.keyId ?? '').isEmpty) {
        state = state.copyWith(
          phase: PaymentUiPhase.configError,
          gatewayConfig: config,
          orderHistory: history,
          isLoadingHistory: false,
          errorMessage: config.message.isNotEmpty
              ? config.message
              : 'Razorpay payment gateway is not configured on backend.',
        );
        return;
      }

      // If retry order was already paid, show confirmed success state immediately
      if (history != null &&
          history.paymentStatus == PaymentLifecycleStatus.success) {
        final successAttempt = history.attempts
            .where((a) => a.status == PaymentLifecycleStatus.success)
            .firstOrNull;
        state = state.copyWith(
          phase: PaymentUiPhase.success,
          gatewayConfig: config,
          orderHistory: history,
          pendingOrderId: history.orderId,
          pendingOrderNumber: history.orderNumber,
          isLoadingHistory: false,
          verificationOutcome: PaymentVerificationOutcome(
            verified: true,
            alreadyPaid: true,
            paymentId: successAttempt?.razorpayPaymentId,
            razorpayOrderId: successAttempt?.razorpayOrderId,
            buildoraOrderId: history.orderId,
            orderNumber: history.orderNumber,
            paymentMethod: history.paymentMethod,
            paymentChannelDetails: successAttempt?.paymentChannelDetails,
            amountPaid: history.payableAmount,
            timestamp: successAttempt?.paidAt ?? successAttempt?.verifiedAt,
            message:
                'Payment for Order #${history.orderNumber} is already verified.',
          ),
        );
        return;
      }

      state = state.copyWith(
        phase: PaymentUiPhase.ready,
        gatewayConfig: config,
        selectedMethodCode: _pickDefaultMethod(config.enabledMethods),
        orderHistory: history,
        pendingOrderId: history?.orderId,
        pendingOrderNumber: history?.orderNumber,
        isLoadingHistory: false,
      );
    } catch (e) {
      final isCfg = e is PaymentFailure && e.isConfigError;
      state = state.copyWith(
        phase: isCfg ? PaymentUiPhase.configError : PaymentUiPhase.failed,
        isLoadingHistory: false,
        errorMessage: e is PaymentFailure
            ? e.message
            : 'Unable to load payment gateway configuration.',
      );
    }
  }

  void selectMethod(String methodCode) {
    if (state.isBusy) return;
    state = state.copyWith(selectedMethodCode: methodCode);
  }

  Future<void> initiatePayment({String? customerEmail}) async {
    if (_initiateLock ||
        state.isBusy ||
        state.phase == PaymentUiPhase.success) {
      return;
    }

    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        phase: PaymentUiPhase.failed,
        errorMessage: 'Session expired. Please sign in again to pay.',
      );
      return;
    }

    if (state.gatewayConfig == null || !state.gatewayConfig!.configured) {
      await initialize(retryOrderId: state.pendingOrderId);
      if (!(state.gatewayConfig?.configured ?? false)) return;
    }

    _initiateLock = true;
    _handlingCallback = false;
    state = state.copyWith(
      phase: PaymentUiPhase.creatingOrder,
      clearError: true,
      clearExternalWallet: true,
    );

    try {
      final repo = ref.read(paymentRepositoryProvider);
      final retryId = state.pendingOrderId;
      final idemKey = _ensureIdempotencyKey();

      CreateRazorpayOrderInput input;
      if (retryId != null && retryId.isNotEmpty) {
        input = CreateRazorpayOrderInput(
          buildoraOrderId: retryId,
          preferredMethod: _backendMethodCode(state.selectedMethodCode),
          customerEmail: customerEmail,
          idempotencyKey: idemKey,
        );
      } else {
        final cart = ref.read(cartProvider);
        final address = ref.read(selectedAddressProvider);
        final checkout = ref.read(checkoutProvider);
        final val = checkout.validation;

        if (cart.items.isEmpty ||
            address == null ||
            val == null ||
            !val.isValid) {
          _initiateLock = false;
          state = state.copyWith(
            phase: PaymentUiPhase.failed,
            errorMessage:
                'Checkout validation or delivery address missing. Return to Checkout to revalidate.',
          );
          return;
        }

        input = CreateRazorpayOrderInput(
          items: cart.items,
          deliveryAddress: address,
          couponCode: checkout.appliedCouponCode,
          deliverySpeed: checkout.deliverySpeed,
          unloadingRequired: checkout.unloadingRequired,
          isBusinessOrder: checkout.isBusinessOrder,
          gstin: checkout.isBusinessOrder ? checkout.gstin : null,
          companyName: checkout.isBusinessOrder ? checkout.companyName : null,
          customerEmail: customerEmail,
          preferredMethod: _backendMethodCode(state.selectedMethodCode),
          applyWallet: checkout.applyWallet,
          walletBalanceToUse:
              checkout.applyWallet ? (val.summary?.walletUsed ?? 0) : 0,
          idempotencyKey: idemKey,
        );
      }

      final session = await repo.createRazorpayOrder(input);
      state = state.copyWith(
        phase: PaymentUiPhase.gatewayOpen,
        activeSession: session,
        pendingOrderId: session.buildoraOrderId,
        pendingOrderNumber: session.orderNumber,
        pendingRazorpayOrderId: session.razorpayOrderId,
      );

      final sdk = ref.read(razorpayPaymentServiceProvider);
      sdk.attachListeners(
        onSuccess: _handleSdkSuccess,
        onError: _handleSdkError,
        onExternalWallet: (walletName) {
          state = state.copyWith(
            externalWalletMessage:
                'Redirected to $walletName. Waiting for payment verification...',
          );
        },
      );

      final address = ref.read(selectedAddressProvider);
      final rawMobile = (address?.mobile ?? '').replaceAll(RegExp(r'\D'), '');
      final phone10 = rawMobile.length >= 10
          ? rawMobile.substring(rawMobile.length - 10)
          : '';

      final options = <String, dynamic>{
        'key': session.keyId,
        'amount': session.amountInPaise,
        'currency': session.currency,
        'name': 'BUILDORA 60',
        'description': session.orderNumber.isNotEmpty
            ? 'Order #${session.orderNumber}'
            : 'BUILDORA 60 Construction Supply Order',
        'order_id': session.razorpayOrderId,
        'retry': <String, dynamic>{'enabled': false},
        'theme': <String, dynamic>{'color': '#1E3A8A'},
        'prefill': <String, dynamic>{
          if ((address?.recipientName ?? auth.displayName ?? '').isNotEmpty)
            'name': address?.recipientName ?? auth.displayName,
          if (phone10.length == 10) 'contact': '+91$phone10',
          if (customerEmail != null && customerEmail.trim().isNotEmpty)
            'email': customerEmail.trim(),
        },
        'notes': <String, dynamic>{
          'buildoraOrderId': session.buildoraOrderId,
          'orderNumber': session.orderNumber,
        },
      };

      sdk.openCheckout(options);
    } catch (e) {
      _initiateLock = false;
      final isCfg = e is PaymentFailure && e.isConfigError;
      state = state.copyWith(
        phase: isCfg ? PaymentUiPhase.configError : PaymentUiPhase.failed,
        errorMessage: e is PaymentFailure
            ? e.message
            : 'Could not launch Razorpay Checkout. Please retry.',
      );
    }
  }

  String _backendMethodCode(String code) {
    return switch (code) {
      'upi' || 'upi_intent' => 'UPI',
      'card' => 'CARD',
      'netbanking' => 'NETBANKING',
      'wallet' => 'WALLET',
      'paylater' => 'PAY_LATER',
      _ => 'RAZORPAY',
    };
  }

  Future<void> _handleSdkSuccess(RazorpaySdkSuccess resp) async {
    if (_handlingCallback || state.phase == PaymentUiPhase.success) return;
    _handlingCallback = true;
    _initiateLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    final orderId = resp.razorpayOrderId.isNotEmpty
        ? resp.razorpayOrderId
        : (state.pendingRazorpayOrderId ?? '');
    if (orderId.isEmpty ||
        resp.razorpayPaymentId.isEmpty ||
        resp.razorpaySignature.isEmpty) {
      _handlingCallback = false;
      await _recordFailureOrReconcile(
        cancelled: false,
        reason: 'Incomplete callback details returned by Razorpay SDK.',
      );
      return;
    }

    state = state.copyWith(
      phase: PaymentUiPhase.verifying,
      clearError: true,
    );

    try {
      final outcome = await ref.read(paymentRepositoryProvider).verifyPayment(
            VerifyRazorpayPaymentInput(
              razorpayOrderId: orderId,
              razorpayPaymentId: resp.razorpayPaymentId,
              razorpaySignature: resp.razorpaySignature,
              buildoraOrderId: state.pendingOrderId,
            ),
          );

      await _applyVerificationOutcome(outcome);
    } catch (e) {
      // On network timeout or transient error during /verify, keep pending reconciliation path open
      final isTimeout = e is PaymentFailure && e.isNetworkTimeout;
      state = state.copyWith(
        phase: isTimeout
            ? PaymentUiPhase.pendingVerification
            : PaymentUiPhase.failed,
        errorMessage: e is PaymentFailure
            ? e.message
            : 'Payment verification could not complete cleanly. Tap Refresh Status to verify.',
      );
    } finally {
      _handlingCallback = false;
    }
  }

  Future<void> _handleSdkError(RazorpaySdkFailure failure) async {
    if (_handlingCallback || state.phase == PaymentUiPhase.success) return;
    _handlingCallback = true;
    _initiateLock = false;
    ref.read(razorpayPaymentServiceProvider).clearListeners();

    try {
      await _recordFailureOrReconcile(
        cancelled: failure.isCancelled,
        reason: failure.message,
      );
    } finally {
      _handlingCallback = false;
    }
  }

  Future<void> _recordFailureOrReconcile({
    required bool cancelled,
    required String reason,
  }) async {
    final targetOrder = state.pendingOrderId ?? state.pendingOrderNumber;
    // Check backend reconciliation first so external wallet/UPI captures are never shown as failed!
    if (targetOrder != null && targetOrder.isNotEmpty) {
      try {
        final reconciled = await ref
            .read(paymentRepositoryProvider)
            .reconcileOrderPayment(targetOrder);
        if (reconciled.verified) {
          await _applyVerificationOutcome(reconciled);
          return;
        }
      } catch (_) {
        // Proceed cleanly to record failure/cancellation on backend
      }
    }

    await ref.read(paymentRepositoryProvider).recordPaymentFailure(
          FailRazorpayPaymentInput(
            razorpayOrderId: state.pendingRazorpayOrderId,
            buildoraOrderId: state.pendingOrderId,
            cancelled: cancelled,
            reason: reason,
          ),
        );

    OrderPaymentHistorySnapshot? history;
    if (targetOrder != null && targetOrder.isNotEmpty) {
      try {
        history = await ref
            .read(paymentRepositoryProvider)
            .fetchOrderPaymentHistory(targetOrder);
      } catch (_) {}
    }

    state = state.copyWith(
      phase: cancelled ? PaymentUiPhase.cancelled : PaymentUiPhase.failed,
      orderHistory: history ?? state.orderHistory,
      clearIdempotencyKey: true,
      errorMessage: reason,
    );
  }

  Future<void> reconcileActivePayment() async {
    final targetOrder = state.pendingOrderId ?? state.pendingOrderNumber;
    if (targetOrder == null || targetOrder.isEmpty || state.isReconciling) {
      return;
    }

    state = state.copyWith(isReconciling: true, clearError: true);
    try {
      final repo = ref.read(paymentRepositoryProvider);
      final outcome = await repo.reconcileOrderPayment(targetOrder);
      final history = await repo.fetchOrderPaymentHistory(targetOrder);
      state = state.copyWith(orderHistory: history, isReconciling: false);

      if (outcome.verified) {
        await _applyVerificationOutcome(outcome);
      } else {
        state = state.copyWith(
          phase: history.paymentStatus == PaymentLifecycleStatus.failed
              ? PaymentUiPhase.failed
              : PaymentUiPhase.pendingVerification,
          errorMessage: outcome.message.isNotEmpty
              ? outcome.message
              : 'Payment is still awaiting gateway confirmation.',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isReconciling: false,
        errorMessage: e is PaymentFailure
            ? e.message
            : 'Unable to refresh payment status right now.',
      );
    }
  }

  Future<void> onAppResumed() async {
    if (state.phase == PaymentUiPhase.gatewayOpen ||
        state.phase == PaymentUiPhase.pendingVerification ||
        state.phase == PaymentUiPhase.verifying) {
      await reconcileActivePayment();
    }
  }

  Future<void> retryPayment({String? customerEmail}) async {
    if (!state.canRetry) return;
    _initiateLock = false;
    state = state.copyWith(
      clearIdempotencyKey: true,
      clearError: true,
    );
    await initiatePayment(customerEmail: customerEmail);
  }

  Future<void> _applyVerificationOutcome(
    PaymentVerificationOutcome outcome,
  ) async {
    if (outcome.verified) {
      // Authority confirmed payment -> safely clear cart, checkout & refresh wallet
      await ref.read(cartProvider.notifier).clearCart();
      ref.read(checkoutProvider.notifier).resetForNewCheckout();
      unawaited(
        ref
            .read(walletProvider.notifier)
            .loadWallet(forceRefresh: true)
            .catchError((_) {}),
      );

      OrderPaymentHistorySnapshot? history;
      final oid = outcome.buildoraOrderId ?? state.pendingOrderId;
      if (oid != null && oid.isNotEmpty) {
        try {
          history = await ref
              .read(paymentRepositoryProvider)
              .fetchOrderPaymentHistory(oid);
        } catch (_) {}
      }

      state = state.copyWith(
        phase: PaymentUiPhase.success,
        verificationOutcome: outcome,
        orderHistory: history ?? state.orderHistory,
        pendingOrderId: oid,
        pendingOrderNumber: outcome.orderNumber ?? state.pendingOrderNumber,
        clearError: true,
        clearExternalWallet: true,
      );
    } else if (outcome.pendingVerification) {
      state = state.copyWith(
        phase: PaymentUiPhase.pendingVerification,
        verificationOutcome: outcome,
        errorMessage: outcome.message,
      );
    } else {
      state = state.copyWith(
        phase: PaymentUiPhase.failed,
        verificationOutcome: outcome,
        errorMessage: outcome.message.isNotEmpty
            ? outcome.message
            : 'Payment could not be verified on the server.',
      );
    }
  }
}

final paymentProvider =
    NotifierProvider<PaymentNotifier, PaymentUiState>(PaymentNotifier.new);

final paymentStatusProvider = Provider<PaymentUiPhase>((ref) {
  return ref.watch(paymentProvider.select((s) => s.phase));
});

final paymentVerificationProvider =
    Provider<PaymentVerificationOutcome?>((ref) {
  return ref.watch(paymentProvider.select((s) => s.verificationOutcome));
});

final paymentRetryProvider =
    Provider<({bool canRetry, String? orderId, String? orderNumber})>((ref) {
  final s = ref.watch(paymentProvider);
  return (
    canRetry: s.canRetry,
    orderId: s.pendingOrderId,
    orderNumber: s.pendingOrderNumber,
  );
});
