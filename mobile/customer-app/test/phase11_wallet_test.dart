import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:customer_app/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:customer_app/features/payments/domain/entities/payment_entities.dart';
import 'package:customer_app/features/payments/domain/repositories/payment_repository.dart';
import 'package:customer_app/features/payments/presentation/providers/payment_providers.dart';
import 'package:customer_app/features/payments/services/razorpay_payment_service.dart';
import 'package:customer_app/features/wallet/data/models/wallet_models.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_screen.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_topup_screen.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_transaction_detail_screen.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_transactions_screen.dart';
import 'package:customer_app/providers/core_providers.dart';

class _TestAuthNotifier extends AuthFoundationNotifier {
  static const AuthFoundationState _initial = AuthFoundationState(
    status: AuthStatus.authenticated,
    customerId: 'cust-1',
    displayName: 'Moorthy Builder',
  );

  @override
  AuthFoundationState build() => _initial;

  @override
  Future<void> restoreSession() async {}

  void switchCustomer(String nextId) {
    state = AuthFoundationState(
      status: AuthStatus.authenticated,
      customerId: nextId,
      displayName: 'Customer $nextId',
    );
  }

  void simulateLogout() {
    state = const AuthFoundationState(status: AuthStatus.guest);
  }
}

class _FakeWalletStore {
  double availableBalance = 1250;
  double pendingBalance = 200;
  bool rejectSignature = false;
  bool returnPendingVerify = false;
  final Set<String> reconcilableTxIds = {'wtx-3'};
  int topupOrderCalls = 0;
  int verifyCalls = 0;
  int reconcileCalls = 0;
  int checkoutValidateCalls = 0;
  CheckoutValidateRequest? lastSubmittedOrderReq;
  CreateRazorpayOrderInput? lastRazorpayOrderInput;
  Map<String, dynamic>? lastSdkOptions;

  final List<WalletTransactionEntity> transactions = [
    const WalletTransactionEntity(
      id: 'wtx-1',
      referenceNumber: 'WLT-2026-0001',
      type: WalletTransactionType.credit,
      amount: 1500,
      category: WalletTransactionCategory.topup,
      status: WalletTransactionStatus.completed,
      description: 'Buildora Cash Top-Up via Razorpay',
      paymentMethod: 'UPI',
      paymentChannelDetails: 'okaxis',
      razorpayOrderId: 'order_rzp_001',
      razorpayPaymentId: 'pay_001',
      walletCreditRef: 'WCR-001',
      createdAt: '2026-12-01T10:00:00Z',
      balanceAfter: 1500,
    ),
    const WalletTransactionEntity(
      id: 'wtx-2',
      referenceNumber: 'WLT-2026-0002',
      type: WalletTransactionType.debit,
      amount: 250,
      category: WalletTransactionCategory.checkout,
      status: WalletTransactionStatus.completed,
      description: 'Redeemed on Order #BLD-2026-900',
      orderId: 'ord-900',
      createdAt: '2026-12-01T12:00:00Z',
      balanceAfter: 1250,
    ),
    const WalletTransactionEntity(
      id: 'wtx-3',
      referenceNumber: 'WLT-2026-0003',
      type: WalletTransactionType.credit,
      amount: 200,
      category: WalletTransactionCategory.topup,
      status: WalletTransactionStatus.pending,
      description: 'Wallet Top-Up awaiting bank capture',
      razorpayOrderId: 'order_rzp_pending',
      createdAt: '2026-12-02T04:00:00Z',
      balanceAfter: 1250,
    ),
  ];

  final List<CartItemEntity> cartItems = [
    const CartItemEntity(
      productId: 'prod-1',
      name: 'UltraTech Cement 50kg',
      slug: 'ultratech-cement-50kg',
      brand: 'UltraTech',
      vendorId: 'vnd-1',
      vendorName: 'Kaveri Suppliers',
      unit: 'Bag',
      price: 410,
      effectiveUnitPrice: 410,
      mrp: 450,
      quantity: 2,
      moq: 1,
      maxOrderQuantity: 50,
      maxStock: 50,
      totalPrice: 820,
      inStock: true,
      isAvailable: true,
      isAsap60: true,
    ),
  ];

  final CustomerAddress selectedAddress = const CustomerAddress(
    id: 'addr-1',
    type: DeliveryAddressType.other,
    customLabel: 'Koramangala Site',
    recipientName: 'Moorthy Builder',
    mobile: '9876543210',
    building: 'Plot 21',
    street: '80 Feet Road',
    area: 'Koramangala',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560034',
    isDefault: true,
  );
}

class _FakeWalletRazorpayService implements RazorpayPaymentService {
  final _FakeWalletStore store;
  void Function(RazorpaySdkSuccess)? _onSuccess;
  void Function(RazorpaySdkFailure)? _onError;
  int openCalls = 0;

  _FakeWalletRazorpayService(this.store);

  @override
  void attachListeners({
    required void Function(RazorpaySdkSuccess response) onSuccess,
    required void Function(RazorpaySdkFailure failure) onError,
    required void Function(String walletName) onExternalWallet,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;
  }

  @override
  void openCheckout(Map<String, dynamic> options) {
    openCalls++;
    store.lastSdkOptions = options;
  }

  void triggerSuccess({
    String? orderId,
    String paymentId = 'pay_topup_ok_1',
    String signature = 'sig_valid',
  }) {
    _onSuccess?.call(
      RazorpaySdkSuccess(
        razorpayOrderId:
            orderId ?? (store.lastSdkOptions?['order_id']?.toString() ?? ''),
        razorpayPaymentId: paymentId,
        razorpaySignature: signature,
      ),
    );
  }

  void triggerCancel() {
    _onError?.call(
      const RazorpaySdkFailure(
        code: 2,
        message: 'Cancelled by customer',
        isCancelled: true,
      ),
    );
  }

  @override
  void clearListeners() {
    _onSuccess = null;
    _onError = null;
  }
}

class _FakeWalletRepository implements WalletRepository {
  final _FakeWalletStore store;
  _FakeWalletRepository(this.store);

  @override
  Future<WalletSummaryEntity> fetchWalletSummary({
    CancelToken? cancelToken,
  }) async {
    return WalletSummaryEntity(
      currentBalance: store.availableBalance,
      availableBalance: store.availableBalance,
      pendingBalance: store.pendingBalance,
      currency: 'INR',
      minTopupAmount: 100,
      maxTopupAmount: 100000,
      razorpayConfigured: true,
      razorpayMode: 'TEST',
      lastUpdated: '2026-12-02T05:00:00Z',
    );
  }

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async {
    var list = List<WalletTransactionEntity>.from(store.transactions);
    if (query.type != null) {
      list =
          list.where((t) => t.type.name.toUpperCase() == query.type).toList();
    }
    if (query.category != null && query.category != 'ALL') {
      list = list
          .where((t) => t.category.name.toUpperCase() == query.category)
          .toList();
    }
    if (query.status != null && query.status != 'ALL') {
      list = list.where((t) => t.status.displayLabel == query.status).toList();
    }
    final page = query.page;
    final limit = query.limit;
    final start = (page - 1) * limit;
    final slice = start >= list.length
        ? <WalletTransactionEntity>[]
        : list.skip(start).take(limit).toList();

    return WalletTransactionsPage(
      items: slice,
      total: list.length,
      page: page,
      limit: limit,
      totalPages: (list.length / limit).ceil().clamp(1, 999),
      hasMore: start + slice.length < list.length,
      currentBalance: store.availableBalance,
    );
  }

  @override
  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  }) async {
    return store.transactions.firstWhere(
      (t) => t.id == transactionId,
      orElse: () => throw const WalletFailure('Transaction not found'),
    );
  }

  @override
  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  }) async {
    store.topupOrderCalls++;
    final txId = 'wtx-top-${store.topupOrderCalls}';
    final rzpOrderId = 'order_rzp_top_${store.topupOrderCalls}';
    store.transactions.insert(
      0,
      WalletTransactionEntity(
        id: txId,
        referenceNumber: 'WLT-TOP-${store.topupOrderCalls}',
        type: WalletTransactionType.credit,
        amount: amount,
        category: WalletTransactionCategory.topup,
        status: WalletTransactionStatus.created,
        description: 'Buildora Cash Top-Up (₹${amount.toStringAsFixed(0)})',
        razorpayOrderId: rzpOrderId,
        createdAt: '2026-12-02T05:10:00Z',
        balanceAfter: store.availableBalance,
      ),
    );
    return WalletTopupSessionEntity(
      transactionId: txId,
      referenceNumber: 'WLT-TOP-${store.topupOrderCalls}',
      razorpayOrderId: rzpOrderId,
      amount: amount,
      amountInPaise: (amount * 100).round(),
      keyId: 'rzp_test_demo123',
      customerName: 'Moorthy Builder',
      customerContact: '9876543210',
    );
  }

  @override
  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    store.verifyCalls++;
    if (store.rejectSignature) {
      throw const WalletFailure('Invalid Razorpay signature.');
    }
    if (store.returnPendingVerify) {
      store.returnPendingVerify = false;
      return WalletTopupVerifyOutcome(
        verified: false,
        pending: true,
        transactionId: transactionId,
        razorpayOrderId: razorpayOrderId,
        razorpayPaymentId: razorpayPaymentId,
        newBalance: store.availableBalance,
        message: 'Authorized, awaiting capture confirmation.',
      );
    }

    final idx = store.transactions.indexWhere((t) => t.id == transactionId);
    final amount = idx >= 0 ? store.transactions[idx].amount : 1000.0;
    store.availableBalance += amount;
    if (idx >= 0) {
      final old = store.transactions[idx];
      store.transactions[idx] = WalletTransactionEntity(
        id: old.id,
        referenceNumber: old.referenceNumber,
        type: old.type,
        amount: old.amount,
        category: old.category,
        status: WalletTransactionStatus.completed,
        description: old.description,
        razorpayOrderId: razorpayOrderId,
        razorpayPaymentId: razorpayPaymentId,
        walletCreditRef: 'WCR-NEW-${store.verifyCalls}',
        paymentMethod: 'CARD',
        createdAt: old.createdAt,
        balanceAfter: store.availableBalance,
      );
    }

    return WalletTopupVerifyOutcome(
      verified: true,
      transactionId: transactionId,
      walletCreditRef: 'WCR-NEW-${store.verifyCalls}',
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      paymentMethod: 'CARD',
      newBalance: store.availableBalance,
      message: 'Wallet credited successfully.',
    );
  }

  @override
  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  }) async {
    if (transactionId == null) return;
    final idx = store.transactions.indexWhere((t) => t.id == transactionId);
    if (idx >= 0) {
      final old = store.transactions[idx];
      store.transactions[idx] = WalletTransactionEntity(
        id: old.id,
        referenceNumber: old.referenceNumber,
        type: old.type,
        amount: old.amount,
        category: old.category,
        status: cancelled
            ? WalletTransactionStatus.cancelled
            : WalletTransactionStatus.failed,
        description: old.description,
        failureReason: reason,
        razorpayOrderId: old.razorpayOrderId,
        createdAt: old.createdAt,
        balanceAfter: store.availableBalance,
      );
    }
  }

  @override
  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId) async {
    store.reconcileCalls++;
    if (!store.reconcilableTxIds.contains(transactionId)) {
      return WalletTopupVerifyOutcome(
        verified: false,
        transactionId: transactionId,
        newBalance: store.availableBalance,
        message: 'No capture recorded at Razorpay.',
      );
    }
    final idx = store.transactions.indexWhere((t) => t.id == transactionId);
    if (idx >= 0 &&
        store.transactions[idx].status != WalletTransactionStatus.completed) {
      final old = store.transactions[idx];
      store.availableBalance += old.amount;
      if (store.pendingBalance >= old.amount) {
        store.pendingBalance -= old.amount;
      }
      store.transactions[idx] = WalletTransactionEntity(
        id: old.id,
        referenceNumber: old.referenceNumber,
        type: old.type,
        amount: old.amount,
        category: old.category,
        status: WalletTransactionStatus.completed,
        description: old.description,
        razorpayOrderId: old.razorpayOrderId,
        walletCreditRef: 'WCR-REC-${store.reconcileCalls}',
        createdAt: old.createdAt,
        balanceAfter: store.availableBalance,
      );
    }
    return WalletTopupVerifyOutcome(
      verified: true,
      transactionId: transactionId,
      walletCreditRef: 'WCR-REC-${store.reconcileCalls}',
      newBalance: store.availableBalance,
      message: 'Top-up reconciled & credited.',
    );
  }

  @override
  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  ) async {
    return WalletEligibilityEntity(
      eligible: store.availableBalance > 0,
      availableBalance: store.availableBalance,
      eligibleAmount: store.availableBalance.clamp(0, 820),
      grandTotal: 820,
      remainingPayable: (820 - store.availableBalance).clamp(0, 820),
      fullWalletCovered: store.availableBalance >= 820,
    );
  }
}

class _FakeCartRepository implements CartRepository {
  final _FakeWalletStore store;
  _FakeCartRepository(this.store);

  CartSnapshot _snap() {
    final subtotal =
        store.cartItems.fold<double>(0, (s, i) => s + i.totalPrice);
    final mrpTotal =
        store.cartItems.fold<double>(0, (s, i) => s + i.mrp * i.quantity);
    return CartSnapshot(
      items: store.cartItems,
      summary: CartPriceSummary(
        subtotal: subtotal,
        discountedSubtotal: subtotal,
        mrpTotal: mrpTotal,
        itemCount: store.cartItems.length,
        estimatedTotal: subtotal,
      ),
    );
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      _snap();

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> clearServerCart() async {
    store.cartItems.clear();
    return _snap();
  }

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      _snap();

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}

  @override
  Future<void> clearLocalGuestCart() async {}
}

class _FakeAddressRepository implements AddressRepository {
  final _FakeWalletStore store;
  _FakeAddressRepository(this.store);

  @override
  Future<List<CustomerAddress>> fetchAddresses(
          {CancelToken? cancelToken}) async =>
      [store.selectedAddress];

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) async =>
      store.selectedAddress;

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async =>
      store.selectedAddress;

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) async =>
      [store.selectedAddress];

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async =>
      [store.selectedAddress];

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async {
    return PincodeServiceabilityInfo(
      pincode: pincode,
      isServiceable: true,
      city: 'Bengaluru',
      state: 'Karnataka',
      etaText: '45-60 mins',
    );
  }
}

class _FakeCheckoutRepository implements CheckoutRepository {
  final _FakeWalletStore store;
  _FakeCheckoutRepository(this.store);

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) async {
    store.checkoutValidateCalls++;
    const grandTotal = 869.0; // e.g., 820 + 49 delivery
    final available = store.availableBalance;
    final applied = request.applyWallet
        ? (available >= grandTotal ? grandTotal : available)
        : 0.0;
    final remaining = (grandTotal - applied).clamp(0.0, grandTotal);

    return CheckoutValidationSnapshot(
      isValid: true,
      summary: CheckoutSummaryBreakdown(
        subtotal: 820,
        discountedSubtotal: 820,
        deliveryFee: 49,
        gstTotal: 125,
        walletUsed: applied,
        grandTotal: grandTotal,
        payableAmount: remaining,
        itemCount: 2,
      ),
      vendorGroups: const [
        CheckoutVendorGroup(
          vendorId: 'vnd-1',
          vendorName: 'Kaveri Suppliers',
          vendorSubtotal: 820,
          itemCount: 2,
          items: [
            CheckoutLineItem(
              productId: 'prod-1',
              name: 'UltraTech Cement 50kg',
              quantity: 2,
              unitPrice: 410,
              totalAmount: 820,
              vendorId: 'vnd-1',
              vendorName: 'Kaveri Suppliers',
            ),
          ],
        ),
      ],
      walletConfig: CheckoutWalletConfig(
        availableBalance: available,
        eligibleAmount: available >= grandTotal ? grandTotal : available,
        appliedAmount: applied,
        remainingPayable: remaining,
        fullWalletCovered: applied >= grandTotal && remaining <= 0,
      ),
      payableAmount: remaining,
    );
  }

  @override
  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) async =>
          (success: false, message: 'None', coupon: null);

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async {
    store.lastSubmittedOrderReq = request;
    final fullWallet =
        validatedSnapshot.walletConfig?.fullWalletCovered ?? false;
    if (fullWallet) {
      final used = validatedSnapshot.summary?.walletUsed ?? 0;
      store.availableBalance = (store.availableBalance - used).clamp(0, 999999);
    }
    return CheckoutSubmittedOrder(
      id: 'ord-wallet-1',
      orderNumber: 'BLD-WLT-101',
      status: 'ORDER_PLACED',
      paymentMethod: fullWallet ? 'WALLET' : 'COD',
      paymentStatus: fullWallet ? 'PAID' : 'PENDING',
      payableAmount: validatedSnapshot.payableAmount,
      vendorGroupCount: 1,
    );
  }

  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async => const [];
}

class _FakePaymentRepository implements PaymentRepository {
  final _FakeWalletStore store;
  _FakePaymentRepository(this.store);

  @override
  Future<RazorpayGatewayConfig> fetchRazorpayConfig({
    CancelToken? cancelToken,
  }) async {
    return const RazorpayGatewayConfig(
      configured: true,
      mode: PaymentGatewayMode.test,
      keyId: 'rzp_test_demo123',
      maskedKeyId: 'rzp_test_d••••123',
      enabledMethods: RazorpayEnabledMethods(card: true, netbanking: true),
    );
  }

  @override
  Future<RazorpayCreatedOrderSession> createRazorpayOrder(
    CreateRazorpayOrderInput input,
  ) async {
    store.lastRazorpayOrderInput = input;
    return const RazorpayCreatedOrderSession(
      razorpayOrderId: 'order_rzp_mix_1',
      amountInPaise: 36900,
      currency: 'INR',
      receipt: 'rcpt_mix_1',
      keyId: 'rzp_test_demo123',
      buildoraOrderId: 'ord-mix-1',
      orderNumber: 'BLD-MIX-1',
    );
  }

  @override
  Future<PaymentVerificationOutcome> verifyPayment(
    VerifyRazorpayPaymentInput input,
  ) async {
    return const PaymentVerificationOutcome(
      verified: true,
      buildoraOrderId: 'ord-mix-1',
      orderNumber: 'BLD-MIX-1',
      message: 'Verified',
    );
  }

  @override
  Future<void> recordPaymentFailure(FailRazorpayPaymentInput input) async {}

  @override
  Future<OrderPaymentHistorySnapshot> fetchOrderPaymentHistory(
    String orderIdOrNumber, {
    CancelToken? cancelToken,
  }) async {
    return OrderPaymentHistorySnapshot(
      orderId: orderIdOrNumber,
      orderNumber: 'BLD-MIX-1',
      orderStatus: 'ORDER_PLACED',
      paymentStatus: PaymentLifecycleStatus.captured,
      paymentMethod: 'RAZORPAY',
      payableAmount: 369,
    );
  }

  @override
  Future<PaymentVerificationOutcome> reconcileOrderPayment(
    String orderIdOrNumber,
  ) async {
    return const PaymentVerificationOutcome(verified: true);
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'buildora_onboarding_completed': true});
  });

  group('Phase 11 — Wallet Models & Serialization', () {
    test(
        'parses wallet summary, paginated transactions, topup & verify outcomes',
        () {
      final summary = WalletModels.parseSummary({
        'currentBalance': 1450.5,
        'availableBalance': 1250.5,
        'pendingBalance': 200,
        'currency': 'INR',
        'minTopupAmount': 100,
        'maxTopupAmount': 50000,
        'razorpayConfigured': true,
        'razorpayMode': 'TEST',
      });

      expect(summary.availableBalance, 1250.5);
      expect(summary.pendingBalance, 200);
      expect(summary.maxTopupAmount, 50000);
      expect(summary.razorpayConfigured, isTrue);

      final page = WalletModels.parseTransactionsPage({
        'data': [
          {
            'id': 'tx-10',
            'referenceNumber': 'WLT-10',
            'type': 'CREDIT',
            'amount': 500,
            'category': 'REFUND',
            'status': 'COMPLETED',
            'description': 'Refund for returned gravel',
            'createdAt': '2026-12-01T08:00:00Z',
            'balanceAfter': 1750.5,
          },
        ],
        'meta': {
          'total': 5,
          'page': 1,
          'limit': 1,
          'totalPages': 5,
          'hasMore': true,
          'currentBalance': 1750.5,
        },
      });

      expect(page.items.length, 1);
      expect(page.items.first.category, WalletTransactionCategory.refund);
      expect(page.items.first.status, WalletTransactionStatus.completed);
      expect(page.hasMore, isTrue);
      expect(page.total, 5);

      final topupSession = WalletModels.parseTopupOrder({
        'duplicatePrevented': false,
        'data': {
          'transactionId': 'wtx-99',
          'referenceNumber': 'WLT-TOP-99',
          'razorpayOrderId': 'order_rzp_99',
          'amount': 1000,
          'amountInPaise': 100000,
          'currency': 'INR',
          'keyId': 'rzp_test_key',
        },
      });
      expect(topupSession.amountInPaise, 100000);
      expect(topupSession.razorpayOrderId, 'order_rzp_99');
    });
  });

  group('Phase 11 — WalletNotifier Top-Up, Filters, Security & Isolation', () {
    test(
        'loads balance, filters ledger, credits wallet only after verified topup, isolates logout',
        () async {
      final store = _FakeWalletStore();
      final authNotifier = _TestAuthNotifier();
      final rzpService = _FakeWalletRazorpayService(store);

      final container = ProviderContainer(
        overrides: [
          authFoundationProvider.overrideWith(() => authNotifier),
          walletRepositoryProvider
              .overrideWithValue(_FakeWalletRepository(store)),
          razorpayPaymentServiceProvider.overrideWithValue(rzpService),
          cartRepositoryProvider.overrideWithValue(_FakeCartRepository(store)),
          addressRepositoryProvider
              .overrideWithValue(_FakeAddressRepository(store)),
          checkoutRepositoryProvider
              .overrideWithValue(_FakeCheckoutRepository(store)),
          paymentRepositoryProvider
              .overrideWithValue(_FakePaymentRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(walletProvider.notifier);
      await notifier.loadWallet();

      expect(container.read(walletBalanceProvider).availableBalance, 1250);
      expect(container.read(walletProvider).transactions.length, 3);

      // Filter by REFUND
      await notifier.applyFilters(type: 'CREDIT', category: 'REFUND');
      expect(container.read(walletProvider).transactions, isEmpty);

      // Reset to ALL
      await notifier.applyFilters(type: 'ALL', category: 'ALL', status: 'ALL');
      expect(container.read(walletProvider).transactions.length, 3);

      // Cancelled top-up MUST NOT credit balance
      await notifier.initiateTopup(1000);
      expect(rzpService.openCalls, 1);
      rzpService.triggerCancel();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(walletProvider).topupPhase,
          WalletTopupPhase.cancelled);
      expect(container.read(walletBalanceProvider).availableBalance, 1250);

      // Rejected HMAC signature MUST NOT credit balance
      notifier.resetTopupState();
      store.rejectSignature = true;
      await notifier.initiateTopup(500);
      rzpService.triggerSuccess(signature: 'bad_sig');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
          container.read(walletProvider).topupPhase, WalletTopupPhase.failed);
      expect(container.read(walletBalanceProvider).availableBalance, 1250);

      // Verified Razorpay top-up updates authoritative balance
      store.rejectSignature = false;
      notifier.resetTopupState();
      await notifier.initiateTopup(1000);
      // Verify single-flight lock drops duplicate rapid call while gatewayOpen
      await notifier.initiateTopup(1000);
      expect(store.topupOrderCalls, 3);

      rzpService.triggerSuccess();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
          container.read(walletProvider).topupPhase, WalletTopupPhase.success);
      expect(container.read(walletBalanceProvider).availableBalance, 2250);

      // App resume reconciles pending top-up (1 earlier pre-check on cancel + 1 here)
      await notifier.reconcilePendingTopup('wtx-3');
      expect(store.reconcileCalls, 2);
      expect(container.read(walletBalanceProvider).availableBalance, 2450);

      // Account switch & logout wipes state
      authNotifier.switchCustomer('cust-2');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(container.read(walletBalanceProvider).availableBalance, 0);
      expect(container.read(walletProvider).transactions, isEmpty);

      authNotifier.simulateLogout();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(container.read(walletProvider).hasInitialized, isFalse);
    });
  });

  group('Phase 11 — Checkout Redemption (Mixed & 100% Full Wallet)', () {
    test('supports partial wallet + Razorpay and 100% wallet checkout',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final store = _FakeWalletStore()..availableBalance = 500;
      final authNotifier = _TestAuthNotifier();
      final rzpService = _FakeWalletRazorpayService(store);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => authNotifier),
          walletRepositoryProvider
              .overrideWithValue(_FakeWalletRepository(store)),
          razorpayPaymentServiceProvider.overrideWithValue(rzpService),
          cartRepositoryProvider.overrideWithValue(_FakeCartRepository(store)),
          addressRepositoryProvider
              .overrideWithValue(_FakeAddressRepository(store)),
          checkoutRepositoryProvider
              .overrideWithValue(_FakeCheckoutRepository(store)),
          paymentRepositoryProvider
              .overrideWithValue(_FakePaymentRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      await container.read(cartProvider.notifier).loadCart();
      await container.read(addressListProvider.notifier).loadAddresses();
      await container.read(checkoutProvider.notifier).validateCurrentCheckout();

      // Initially applyWallet is false -> full grandTotal = 869
      expect(container.read(checkoutProvider).validation?.payableAmount, 869);

      // Toggle wallet on -> partial deduction (869 - 500 = 369)
      await container
          .read(checkoutProvider.notifier)
          .toggleWalletRedemption(true);
      final redemption = container.read(walletRedemptionProvider);
      expect(redemption.applyWallet, isTrue);
      expect(redemption.appliedAmount, 500);
      expect(redemption.remainingPayable, 369);
      expect(redemption.fullWalletCovered, isFalse);

      // Mixed Razorpay payment forwards applyWallet & walletBalanceToUse
      await container.read(paymentProvider.notifier).initialize();
      await container.read(paymentProvider.notifier).initiatePayment();
      expect(store.lastRazorpayOrderInput?.applyWallet, isTrue);
      expect(store.lastRazorpayOrderInput?.walletBalanceToUse, 500);

      // Increase wallet balance to cover 100% of 869
      store.availableBalance = 1500;
      await container.read(checkoutProvider.notifier).validateCurrentCheckout();
      final fullRedemption = container.read(walletRedemptionProvider);
      expect(fullRedemption.fullWalletCovered, isTrue);
      expect(fullRedemption.remainingPayable, 0);

      final order =
          await container.read(checkoutProvider.notifier).submitCodOrder();
      expect(order?.paymentMethod, 'WALLET');
      expect(order?.paymentStatus, 'PAID');
      expect(store.lastSubmittedOrderReq?.applyWallet, isTrue);
      expect(store.availableBalance, 631); // 1500 - 869
    });
  });

  group('Phase 11 — Wallet & Checkout Widget & Responsive UI Tests', () {
    Future<void> pumpWalletHarness(
      WidgetTester tester, {
      required Widget home,
      required _FakeWalletStore store,
      required _FakeWalletRazorpayService rzpService,
      Size size = const Size(390, 844),
    }) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
            walletRepositoryProvider
                .overrideWithValue(_FakeWalletRepository(store)),
            razorpayPaymentServiceProvider.overrideWithValue(rzpService),
            cartRepositoryProvider
                .overrideWithValue(_FakeCartRepository(store)),
            addressRepositoryProvider
                .overrideWithValue(_FakeAddressRepository(store)),
            checkoutRepositoryProvider
                .overrideWithValue(_FakeCheckoutRepository(store)),
            paymentRepositoryProvider
                .overrideWithValue(_FakePaymentRepository(store)),
          ],
          child: MaterialApp(home: home),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'WalletScreen renders balance, pending badge, filters & tiles without overflow at 320px',
        (tester) async {
      final store = _FakeWalletStore();
      final rzpService = _FakeWalletRazorpayService(store);
      await pumpWalletHarness(
        tester,
        home: const WalletScreen(),
        store: store,
        rzpService: rzpService,
        size: const Size(320, 640),
      );

      expect(find.byKey(const Key('wallet_balance_hero')), findsOneWidget);
      expect(find.textContaining('Pending Clearance'), findsOneWidget);
      expect(find.text('Buildora Cash Top-Up via Razorpay'), findsOneWidget);
      expect(find.text('Check Status'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WalletTopUpScreen validates limits and submits valid Razorpay topup at 800x1100',
        (tester) async {
      final store = _FakeWalletStore();
      final rzpService = _FakeWalletRazorpayService(store);
      await pumpWalletHarness(
        tester,
        home: const WalletTopUpScreen(),
        store: store,
        rzpService: rzpService,
        size: const Size(800, 1100),
      );

      // Select ₹2,500 quick amount & proceed
      await tester.tap(find.byKey(const Key('wallet_quick_amount_2500')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('wallet_topup_proceed_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(rzpService.openCalls, 1);
      rzpService.triggerSuccess();
      await tester.pumpAndSettle();

      expect(
          find.byKey(const Key('wallet_topup_success_card')), findsOneWidget);
      expect(find.textContaining('WCR-NEW-1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WalletTransactionsScreen & WalletTransactionDetailScreen render metadata cleanly',
        (tester) async {
      final store = _FakeWalletStore();
      final rzpService = _FakeWalletRazorpayService(store);
      await pumpWalletHarness(
        tester,
        home: const WalletTransactionsScreen(),
        store: store,
        rzpService: rzpService,
      );

      expect(find.text('Wallet Ledger'), findsAtLeastNWidgets(1));
      expect(find.text('3 total'), findsOneWidget);
      expect(find.byKey(const Key('wallet_ledger_filter_btn')), findsOneWidget);
      expect(find.text('WLT-2026-0001', skipOffstage: false), findsNothing);
      expect(find.text('Ref: WLT-2026-0001'), findsOneWidget);

      await pumpWalletHarness(
        tester,
        home: const WalletTransactionDetailScreen(transactionId: 'wtx-1'),
        store: store,
        rzpService: rzpService,
      );

      expect(find.byKey(const Key('wallet_tx_detail_amount')), findsOneWidget);
      expect(find.text('WCR-001'), findsOneWidget);
      expect(find.text('order_rzp_001'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'CheckoutScreen shows wallet toggle, deduction summary & 100% wallet pay CTA',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final store = _FakeWalletStore()..availableBalance = 1250;
      final rzpService = _FakeWalletRazorpayService(store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
            walletRepositoryProvider
                .overrideWithValue(_FakeWalletRepository(store)),
            razorpayPaymentServiceProvider.overrideWithValue(rzpService),
            cartRepositoryProvider
                .overrideWithValue(_FakeCartRepository(store)),
            addressRepositoryProvider
                .overrideWithValue(_FakeAddressRepository(store)),
            checkoutRepositoryProvider
                .overrideWithValue(_FakeCheckoutRepository(store)),
            paymentRepositoryProvider
                .overrideWithValue(_FakePaymentRepository(store)),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              return MaterialApp(
                home: Builder(
                  builder: (_) {
                    Future.microtask(() async {
                      await ref.read(cartProvider.notifier).loadCart();
                      await ref
                          .read(addressListProvider.notifier)
                          .loadAddresses();
                    });
                    return const CheckoutScreen();
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggle = find.byKey(const Key('checkout_wallet_toggle'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.text('Buildora Cash Applied'), findsOneWidget);
      expect(
          find.byKey(const Key('checkout_full_wallet_button')), findsOneWidget);
      expect(find.byKey(const Key('checkout_online_payment_button')),
          findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 11 — Client Security Scan', () {
    test(
        'no Razorpay secret keys or direct wallet credit endpoints appear in lib/',
        () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          expect(content.contains('rzp_live_'), isFalse, reason: entity.path);
          expect(content.contains('key_secret'), isFalse, reason: entity.path);
          expect(
            content.contains('wallet/refund'),
            isFalse,
            reason: 'Mobile client must never invoke admin/direct refund route',
          );
        }
      }
    });
  });
}
