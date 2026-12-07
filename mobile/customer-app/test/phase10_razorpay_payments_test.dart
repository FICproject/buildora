import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:customer_app/app.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/cart/data/models/cart_models.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/payments/data/models/payment_models.dart';
import 'package:customer_app/features/payments/domain/entities/payment_entities.dart';
import 'package:customer_app/features/payments/domain/repositories/payment_repository.dart';
import 'package:customer_app/features/payments/presentation/providers/payment_providers.dart';
import 'package:customer_app/features/payments/presentation/screens/payment_screen.dart';
import 'package:customer_app/features/payments/services/razorpay_payment_service.dart';
import 'package:customer_app/features/products/domain/entities/product_entities.dart';
import 'package:customer_app/features/products/domain/repositories/product_repository.dart';
import 'package:customer_app/features/products/presentation/providers/product_providers.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';

class _TestAuthNotifier extends AuthFoundationNotifier {
  final AuthFoundationState _initial;
  _TestAuthNotifier([this._initial = const AuthFoundationState()]);

  @override
  AuthFoundationState build() => _initial;

  @override
  Future<void> restoreSession() async {}

  void simulateLogout() {
    state = const AuthFoundationState(status: AuthStatus.unauthenticated);
  }
}

class _FakePaymentStore {
  String activeCustomerId = 'cust-A';
  int rzpOrderSeq = 1;
  int buildoraOrderSeq = 1001;
  int createOrderCalls = 0;
  int verifyCalls = 0;
  bool returnPendingVerificationOnVerify = false;
  bool throwTimeoutOnVerify = false;
  bool reconciledCapturedOnNextPoll = false;
  bool rejectSignatureOnVerify = false;
  bool gatewayConfigured = true;

  final List<PaymentAttemptEntity> attempts = [];
  String orderPaymentStatus = 'PENDING';
  String? paidPaymentId;
  String? currentBuildoraOrderId;
  String? currentOrderNumber;
  Map<String, dynamic>? lastOpenedSdkOptions;

  List<CartItemEntity> cartItems = [
    const CartItemEntity(
      productId: 'p-cem-1',
      name: 'UltraTech OPC 53 Bag',
      slug: 'ultratech-opc-53',
      brand: 'UltraTech',
      vendorId: 'vnd-a',
      vendorName: 'Supreme Materials BLR',
      unit: '50 kg Bag',
      price: 410,
      effectiveUnitPrice: 410,
      mrp: 450,
      quantity: 2,
      moq: 1,
      maxOrderQuantity: 50,
      maxStock: 40,
      totalPrice: 820,
      inStock: true,
      isAvailable: true,
      isAsap60: true,
    ),
    const CartItemEntity(
      productId: 'p-steel-1',
      name: 'JSW TMT Bar 12mm',
      slug: 'jsw-tmt-12mm',
      brand: 'JSW Steel',
      vendorId: 'vnd-b',
      vendorName: 'Deccan Steel Hub',
      unit: 'Bar',
      price: 620,
      effectiveUnitPrice: 620,
      mrp: 680,
      quantity: 1,
      moq: 1,
      maxOrderQuantity: 30,
      maxStock: 25,
      totalPrice: 620,
      inStock: true,
      isAvailable: true,
      isAsap60: true,
    ),
  ];

  final CustomerAddress selectedAddress = const CustomerAddress(
    id: 'addr-1',
    type: DeliveryAddressType.other,
    customLabel: 'Indiranagar Site A',
    recipientName: 'Moorthy Contractor',
    mobile: '9876543210',
    building: 'Plot 14, Sai Towers',
    street: '100 Feet Road',
    area: 'Indiranagar',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560038',
    isDefault: true,
  );
}

class _FakeRazorpayPaymentService implements RazorpayPaymentService {
  void Function(RazorpaySdkSuccess)? _onSuccess;
  void Function(RazorpaySdkFailure)? _onError;
  void Function(String)? _onExternalWallet;
  final _FakePaymentStore store;
  int openCalls = 0;

  _FakeRazorpayPaymentService(this.store);

  @override
  void attachListeners({
    required void Function(RazorpaySdkSuccess response) onSuccess,
    required void Function(RazorpaySdkFailure failure) onError,
    required void Function(String walletName) onExternalWallet,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;
    _onExternalWallet = onExternalWallet;
  }

  @override
  void openCheckout(Map<String, dynamic> options) {
    openCalls++;
    store.lastOpenedSdkOptions = options;
  }

  void triggerSuccess({
    String? paymentId,
    String? orderId,
    String signature = 'valid_hmac_sig_hex',
  }) {
    final oid = orderId ??
        (store.lastOpenedSdkOptions?['order_id']?.toString() ?? 'order_rzp_1');
    _onSuccess?.call(
      RazorpaySdkSuccess(
        razorpayOrderId: oid,
        razorpayPaymentId: paymentId ?? 'pay_test_${store.rzpOrderSeq}',
        razorpaySignature: signature,
      ),
    );
  }

  void triggerCancel({String message = 'Payment cancelled by customer.'}) {
    _onError?.call(
      RazorpaySdkFailure(code: 2, message: message, isCancelled: true),
    );
  }

  void triggerError(
      {String message = 'Bank server declined card transaction.'}) {
    _onError?.call(
      RazorpaySdkFailure(code: 0, message: message, isCancelled: false),
    );
  }

  void triggerExternalWallet(String wallet) {
    _onExternalWallet?.call(wallet);
  }

  @override
  void clearListeners() {
    _onSuccess = null;
    _onError = null;
    _onExternalWallet = null;
  }
}

class _FakePaymentRepository implements PaymentRepository {
  final _FakePaymentStore store;
  _FakePaymentRepository(this.store);

  @override
  Future<RazorpayGatewayConfig> fetchRazorpayConfig({
    CancelToken? cancelToken,
  }) async {
    if (!store.gatewayConfigured) {
      return const RazorpayGatewayConfig(
        configured: false,
        mode: PaymentGatewayMode.unconfigured,
        message: 'Razorpay credentials missing on backend.',
      );
    }
    return const RazorpayGatewayConfig(
      configured: true,
      mode: PaymentGatewayMode.test,
      keyId: 'rzp_test_TzArI3LbDYia7a',
      maskedKeyId: 'rzp_test_T••••ia7a',
      enabledMethods: RazorpayEnabledMethods(
        upi: false,
        upiIntent: true,
        card: true,
        netbanking: true,
        wallet: true,
        paylater: true,
      ),
      upiUnavailableReason: 'UPI collect disabled on merchant test key.',
      message: 'Razorpay Test Mode configured.',
    );
  }

  @override
  Future<RazorpayCreatedOrderSession> createRazorpayOrder(
    CreateRazorpayOrderInput input,
  ) async {
    store.createOrderCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 5));

    if (input.buildoraOrderId != null &&
        store.currentBuildoraOrderId == input.buildoraOrderId) {
      if (store.orderPaymentStatus == 'PAID') {
        throw const PaymentFailure('This order has already been paid.');
      }
    } else {
      store.currentBuildoraOrderId = 'ord-${store.buildoraOrderSeq}';
      store.currentOrderNumber = 'BLD-2026-${store.buildoraOrderSeq}';
      store.buildoraOrderSeq++;
    }

    final rzpId = 'order_rzp_${store.rzpOrderSeq++}';
    final attempt = PaymentAttemptEntity(
      id: 'pay_att_${store.attempts.length + 1}',
      orderId: store.currentBuildoraOrderId!,
      orderNumber: store.currentOrderNumber!,
      attemptNumber: store.attempts.length + 1,
      paymentMethod: input.preferredMethod ?? 'RAZORPAY',
      status: PaymentLifecycleStatus.created,
      amount: 1489,
      amountInPaise: 148900,
      razorpayOrderId: rzpId,
      createdAt: '2026-12-02T10:30:00Z',
    );
    store.attempts.insert(0, attempt);

    return RazorpayCreatedOrderSession(
      razorpayOrderId: rzpId,
      amountInPaise: 148900,
      currency: 'INR',
      receipt: 'rcpt_${store.currentOrderNumber}',
      keyId: 'rzp_test_TzArI3LbDYia7a',
      buildoraOrderId: store.currentBuildoraOrderId!,
      orderNumber: store.currentOrderNumber!,
    );
  }

  @override
  Future<PaymentVerificationOutcome> verifyPayment(
    VerifyRazorpayPaymentInput input,
  ) async {
    store.verifyCalls++;
    if (store.throwTimeoutOnVerify) {
      store.throwTimeoutOnVerify = false;
      throw const PaymentFailure(
        'Request timed out during verification.',
        code: 'TIMEOUT',
        isNetworkTimeout: true,
      );
    }
    if (store.rejectSignatureOnVerify) {
      throw const PaymentFailure('Payment signature verification failed.');
    }
    if (store.returnPendingVerificationOnVerify) {
      store.returnPendingVerificationOnVerify = false;
      return PaymentVerificationOutcome(
        verified: false,
        pendingVerification: true,
        paymentId: input.razorpayPaymentId,
        razorpayOrderId: input.razorpayOrderId,
        buildoraOrderId: store.currentBuildoraOrderId,
        orderNumber: store.currentOrderNumber,
        message: 'Payment is authorized and awaiting capture confirmation.',
      );
    }

    store.orderPaymentStatus = 'PAID';
    store.paidPaymentId = input.razorpayPaymentId;
    if (store.attempts.isNotEmpty) {
      final top = store.attempts.first;
      store.attempts[0] = PaymentAttemptEntity(
        id: top.id,
        orderId: top.orderId,
        orderNumber: top.orderNumber,
        attemptNumber: top.attemptNumber,
        paymentMethod: 'CARD',
        paymentChannelDetails: 'Visa Credit •••• 1111',
        status: PaymentLifecycleStatus.success,
        amount: top.amount,
        amountInPaise: top.amountInPaise,
        razorpayOrderId: input.razorpayOrderId,
        razorpayPaymentId: input.razorpayPaymentId,
        razorpaySignatureVerified: true,
        paidAt: '2026-12-02T10:31:00Z',
      );
    }

    return PaymentVerificationOutcome(
      verified: true,
      paymentId: input.razorpayPaymentId,
      razorpayOrderId: input.razorpayOrderId,
      buildoraOrderId: store.currentBuildoraOrderId,
      orderNumber: store.currentOrderNumber,
      paymentMethod: 'CARD',
      paymentChannelDetails: 'Visa Credit •••• 1111',
      amountPaid: 1489,
      timestamp: '2026-12-02T10:31:00Z',
      message: 'Payment Successful!',
    );
  }

  @override
  Future<void> recordPaymentFailure(FailRazorpayPaymentInput input) async {
    if (store.orderPaymentStatus == 'PAID') return;
    store.orderPaymentStatus = input.cancelled ? 'CANCELLED' : 'FAILED';
    if (store.attempts.isNotEmpty) {
      final top = store.attempts.first;
      store.attempts[0] = PaymentAttemptEntity(
        id: top.id,
        orderId: top.orderId,
        orderNumber: top.orderNumber,
        attemptNumber: top.attemptNumber,
        paymentMethod: top.paymentMethod,
        status: input.cancelled
            ? PaymentLifecycleStatus.cancelled
            : PaymentLifecycleStatus.failed,
        amount: top.amount,
        amountInPaise: top.amountInPaise,
        razorpayOrderId: top.razorpayOrderId,
        failureReason: input.reason,
        createdAt: top.createdAt,
      );
    }
  }

  @override
  Future<PaymentVerificationOutcome> reconcileOrderPayment(
    String orderIdOrNumber,
  ) async {
    if (store.reconciledCapturedOnNextPoll ||
        store.orderPaymentStatus == 'PAID') {
      store.orderPaymentStatus = 'PAID';
      final payId = store.paidPaymentId ?? 'pay_reconciled_99';
      return PaymentVerificationOutcome(
        verified: true,
        alreadyPaid: true,
        paymentId: payId,
        razorpayOrderId: store.attempts.firstOrNull?.razorpayOrderId,
        buildoraOrderId: store.currentBuildoraOrderId,
        orderNumber: store.currentOrderNumber,
        paymentMethod: 'UPI',
        paymentChannelDetails: 'UPI (ok••@okhdfcbank)',
        amountPaid: 1489,
        timestamp: '2026-12-02T10:32:00Z',
        message: 'Payment captured and reconciled.',
      );
    }
    return PaymentVerificationOutcome(
      verified: false,
      pendingVerification: true,
      buildoraOrderId: store.currentBuildoraOrderId,
      orderNumber: store.currentOrderNumber,
      message: 'Payment is still awaiting gateway confirmation.',
    );
  }

  @override
  Future<OrderPaymentHistorySnapshot> fetchOrderPaymentHistory(
    String orderIdOrNumber, {
    CancelToken? cancelToken,
  }) async {
    return OrderPaymentHistorySnapshot(
      orderId: store.currentBuildoraOrderId ?? orderIdOrNumber,
      orderNumber: store.currentOrderNumber ?? 'BLD-2026-1001',
      orderStatus: 'ORDER_PLACED',
      paymentMethod: 'RAZORPAY',
      paymentStatus:
          PaymentLifecycleStatus.fromBackend(store.orderPaymentStatus),
      payableAmount: 1489,
      canRetryPayment: store.orderPaymentStatus != 'PAID',
      attempts: List<PaymentAttemptEntity>.unmodifiable(store.attempts),
    );
  }
}

class _FakeAddressRepo implements AddressRepository {
  final _FakePaymentStore store;
  _FakeAddressRepo(this.store);

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) async =>
      store.selectedAddress;

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) async =>
      [store.selectedAddress];

  @override
  Future<List<CustomerAddress>> fetchAddresses(
          {CancelToken? cancelToken}) async =>
      [store.selectedAddress];

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async =>
      const PincodeServiceabilityInfo(
        pincode: '560038',
        city: 'Bengaluru',
        state: 'Karnataka',
        isServiceable: true,
        etaMinutes: 60,
        etaText: '60 mins express',
        expressAvailable: true,
      );

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async =>
      [store.selectedAddress];

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async =>
      store.selectedAddress;
}

class _FakeCartRepo implements CartRepository {
  final _FakePaymentStore store;
  _FakeCartRepo(this.store);

  CartSnapshot _snap() => CartSnapshot(
        items: List<CartItemEntity>.unmodifiable(store.cartItems),
        summary: CartSummaryModel.computeFallbackSummary(store.cartItems),
      );

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      _snap();

  @override
  Future<void> clearLocalGuestCart() async {}

  @override
  Future<CartSnapshot> clearServerCart() async {
    store.cartItems = [];
    return _snap();
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      _snap();

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      _snap();

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      _snap();

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      _snap();
}

class _FakeCheckoutRepo implements CheckoutRepository {
  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async => const [];

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async =>
      throw UnimplementedError();

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) async {
    return const CheckoutValidationSnapshot(
      isValid: true,
      payableAmount: 1489,
      vendorGroups: [
        CheckoutVendorGroup(
          vendorId: 'vnd-a',
          vendorName: 'Supreme Materials BLR',
          vendorSubtotal: 820,
          itemCount: 2,
          items: [],
        ),
        CheckoutVendorGroup(
          vendorId: 'vnd-b',
          vendorName: 'Deccan Steel Hub',
          vendorSubtotal: 620,
          itemCount: 1,
          items: [],
        ),
      ],
      summary: CheckoutSummaryBreakdown(
        subtotal: 1580,
        itemDiscount: 140,
        discountedSubtotal: 1440,
        deliveryFee: 49,
        gstTotal: 259.2,
        grandTotal: 1489,
        payableAmount: 1489,
        itemCount: 3,
      ),
      serviceability: PincodeServiceabilityInfo(
        pincode: '560038',
        city: 'Bengaluru',
        state: 'Karnataka',
        isServiceable: true,
        etaMinutes: 60,
        etaText: '60 mins express',
        expressAvailable: true,
      ),
    );
  }

  @override
  Future<({CheckoutCoupon? coupon, String message, bool success})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) async =>
          (success: false, message: 'None', coupon: null);
}

class _StubWishlistRepo implements WishlistRepository {
  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async =>
      const [];
  @override
  Future<List<WishlistProductItem>> fetchWishlist(
          {CancelToken? cancelToken}) async =>
      const [];
  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async =>
      throw UnimplementedError();
  @override
  Future<List<WishlistProductItem>> removeWishlistItem(
          String productId) async =>
      const [];
}

class _IdleHomeRepo implements HomeRepository {
  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners({
    CancelToken? cancelToken,
  }) async =>
      (banners: const <HomeBanner>[], storeCity: null);
  @override
  Future<({List<HomeCategory> exploreCategories, List<HomeCategory> quickCategories})>
      loadCategories({CancelToken? cancelToken}) async => (
            quickCategories: const <HomeCategory>[],
            exploreCategories: const <HomeCategory>[]
          );
  @override
  Future<({List<HomeProduct> dealProducts, List<HomeDealOffer> offers})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[]
          );
  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation(
          {CancelToken? cancelToken}) async =>
      null;
  @override
  Future<({List<HomeNewLaunchCollection> collections, List<HomeProduct> newLaunchProducts})>
      loadNewLaunches({CancelToken? cancelToken}) async => (
            collections: const <HomeNewLaunchCollection>[],
            newLaunchProducts: const <HomeProduct>[],
          );
  @override
  Future<List<HomeProduct>> loadProducts({
    int page = 1,
    int limit = 24,
    String? sortBy,
    CancelToken? cancelToken,
  }) async =>
      const [];
  @override
  Future<int> loadUnreadNotificationCount({CancelToken? cancelToken}) async =>
      0;

  @override
  Future<
      ({
        List<HomeProduct> items,
        int page,
        int total,
        int totalPages,
        bool hasMore,
      })> loadDiscoveryProductsPage({
    int page = 1,
    int limit = 10,
    required String seed,
    CancelToken? cancelToken,
  }) async =>
      (
        items: const <HomeProduct>[],
        page: page,
        total: 0,
        totalPages: 0,
        hasMore: false,
      );
}

class _StubProductRepo implements ProductRepository {
  @override
  void clearCache() {}
  @override
  Future<ProductDetail> loadProductDetail(String idOrSlug,
          {bool forceRefresh = false, CancelToken? cancelToken}) async =>
      throw UnimplementedError();
  @override
  Future<List<CatalogProductItem>> loadRelatedProducts(
          {required String categorySlug,
          required String excludeProductId,
          int limit = 8,
          CancelToken? cancelToken}) async =>
      const [];
}

class _StubSearchRepo implements SearchRepository {
  @override
  Future<void> clearRecentSearches() async {}
  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(String query,
          {CancelToken? cancelToken}) async =>
      SearchSuggestionsBundle(query: query);
  @override
  List<String> loadRecentSearches() => const [];
  @override
  Future<void> removeRecentSearch(String term) async {}
  @override
  Future<void> saveRecentSearch(String term) async {}
  @override
  Future<PaginatedProductsResult> searchAndFilterProducts(
          {required ActiveCatalogFilters filters,
          required int page,
          required int limit,
          CancelToken? cancelToken}) async =>
      const PaginatedProductsResult(
        items: [],
        total: 0,
        page: 1,
        limit: 20,
        totalPages: 1,
      );
}

class _StubFilterRepo implements FilterRepository {
  @override
  void clearCache() {}
  @override
  Future<FilterConfigurationResult> loadFilters(
          {required ActiveCatalogFilters contextFilters,
          bool forceRefresh = false,
          CancelToken? cancelToken}) async =>
      FilterConfigurationResult(
        dimensions: const [],
        hasFilterConfiguration: false,
        filterConfigVersion: 1,
        totalMatchingProducts: 0,
        fetchedAt: DateTime.now(),
      );
}

Future<ProviderContainer> _createPaymentContainer({
  required _FakePaymentStore store,
  required _TestAuthNotifier auth,
  required _FakeRazorpayPaymentService sdk,
}) async {
  SharedPreferences.setMockInitialValues({'onboarding_completed': true});
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authFoundationProvider.overrideWith(() => auth),
      razorpayPaymentServiceProvider.overrideWithValue(sdk),
      paymentRepositoryProvider
          .overrideWithValue(_FakePaymentRepository(store)),
      addressRepositoryProvider.overrideWithValue(_FakeAddressRepo(store)),
      cartRepositoryProvider.overrideWithValue(_FakeCartRepo(store)),
      checkoutRepositoryProvider.overrideWithValue(_FakeCheckoutRepo()),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 10: Payment Models & Security Audit Checks', () {
    test(
        'PaymentModels parses gateway config, created order, verification & history accurately',
        () {
      final cfg = PaymentModels.parseGatewayConfig(const {
        'configured': true,
        'mode': 'TEST',
        'keyId': 'rzp_test_TzArI3LbDYia7a',
        'maskedKeyId': 'rzp_test_T••••ia7a',
        'enabledMethods': {
          'upi': false,
          'upiIntent': true,
          'card': true,
          'netbanking': true,
          'wallet': true,
          'paylater': true,
        },
        'upiUnavailableReason': 'UPI disabled on key',
      });
      expect(cfg.configured, isTrue);
      expect(cfg.mode, PaymentGatewayMode.test);
      expect(cfg.enabledMethods.upi, isFalse);
      expect(cfg.enabledMethods.upiIntent, isTrue);

      final created = PaymentModels.parseCreatedOrder(const {
        'duplicatePrevented': true,
        'data': {
          'id': 'order_rzp_123',
          'amount': 148900,
          'currency': 'INR',
          'keyId': 'rzp_test_TzArI3LbDYia7a',
          'buildoraOrderId': 'ord-100',
          'orderNumber': 'BLD-2026-100',
        },
      });
      expect(created.razorpayOrderId, 'order_rzp_123');
      expect(created.amountInPaise, 148900);
      expect(created.amountInRupees, 1489.0);
      expect(created.duplicatePrevented, isTrue);

      final pending = PaymentModels.parseVerificationOutcome(const {
        'data': {
          'verified': false,
          'pendingVerification': true,
          'status': 'PENDING_VERIFICATION',
          'message': 'Awaiting capture',
        },
      });
      expect(pending.verified, isFalse);
      expect(pending.pendingVerification, isTrue);
    });

    test(
        'Security: No Razorpay Key Secret or Webhook Secret exists in Flutter lib/ source',
        () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(content.contains('RAZORPAY_KEY_SECRET'), isFalse,
            reason: 'Secret constant found in ${file.path}');
        expect(content.contains('RAZORPAY_WEBHOOK_SECRET'), isFalse,
            reason: 'Webhook secret found in ${file.path}');
        expect(content.contains('rzp_live_'), isFalse,
            reason: 'Live key literal found in ${file.path}');
      }
    });
  });

  group('Phase 10: State Management, Reconciliation & Safeguards', () {
    test(
        'Initiates Razorpay with backend amount, prevents duplicate clicks/callbacks, clears cart only after backend verify',
        () async {
      final store = _FakePaymentStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final sdk = _FakeRazorpayPaymentService(store);
      final container =
          await _createPaymentContainer(store: store, auth: auth, sdk: sdk);
      addTearDown(container.dispose);

      await container.read(addressListProvider.notifier).loadAddresses();
      await container.read(cartProvider.notifier).loadCart();
      await container.read(checkoutProvider.notifier).validateCurrentCheckout();
      await container.read(paymentProvider.notifier).initialize();

      expect(container.read(paymentStatusProvider), PaymentUiPhase.ready);

      // Simultaneous duplicate initiatePayment calls trigger only ONE order creation!
      await Future.wait([
        container.read(paymentProvider.notifier).initiatePayment(),
        container.read(paymentProvider.notifier).initiatePayment(),
      ]);

      expect(store.createOrderCalls, 1);
      expect(sdk.openCalls, 1);
      expect(store.lastOpenedSdkOptions?['amount'], 148900);
      expect(store.lastOpenedSdkOptions?['key'], 'rzp_test_TzArI3LbDYia7a');
      expect(container.read(paymentStatusProvider), PaymentUiPhase.gatewayOpen);
      // Cart must NOT be cleared before backend verification!
      expect(store.cartItems.length, 2);

      // Duplicate SDK success callbacks fire only ONE /verify call!
      sdk.triggerSuccess(paymentId: 'pay_live_test_777');
      sdk.triggerSuccess(paymentId: 'pay_live_test_777');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(store.verifyCalls, 1);
      expect(container.read(paymentStatusProvider), PaymentUiPhase.success);
      expect(
        container.read(paymentVerificationProvider)?.paymentId,
        'pay_live_test_777',
      );
      expect(store.cartItems, isEmpty);
    });

    test(
        'Pending verification & Retry flow reuse pending buildoraOrderId without duplicate order',
        () async {
      final store = _FakePaymentStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final sdk = _FakeRazorpayPaymentService(store);
      final container =
          await _createPaymentContainer(store: store, auth: auth, sdk: sdk);
      addTearDown(container.dispose);

      await container.read(addressListProvider.notifier).loadAddresses();
      await container.read(cartProvider.notifier).loadCart();
      await container.read(checkoutProvider.notifier).validateCurrentCheckout();
      await container.read(paymentProvider.notifier).initialize();

      // Attempt 1: Customer cancels checkout
      await container.read(paymentProvider.notifier).initiatePayment();
      final firstOrderId = store.currentBuildoraOrderId;
      sdk.triggerCancel();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(container.read(paymentStatusProvider), PaymentUiPhase.cancelled);
      expect(container.read(paymentRetryProvider).canRetry, isTrue);
      expect(container.read(paymentRetryProvider).orderId, firstOrderId);
      // Cart preserved on cancellation!
      expect(store.cartItems.length, 2);

      // Attempt 2: Retry -> Backend returns pendingVerification (authorized not captured)
      store.returnPendingVerificationOnVerify = true;
      await container.read(paymentProvider.notifier).retryPayment();
      expect(store.createOrderCalls, 2);
      // Same Buildora order reused (buildoraOrderSeq did NOT increment beyond 1002)!
      expect(store.currentBuildoraOrderId, firstOrderId);

      sdk.triggerSuccess(paymentId: 'pay_auth_pending_1');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(
        container.read(paymentStatusProvider),
        PaymentUiPhase.pendingVerification,
      );
      expect(store.cartItems.length, 2);

      // Polling reconciliation once webhook captures payment confirms success
      store.reconciledCapturedOnNextPoll = true;
      await container.read(paymentProvider.notifier).reconcileActivePayment();
      expect(container.read(paymentStatusProvider), PaymentUiPhase.success);
      expect(store.cartItems, isEmpty);
    });

    test('Logout clears payment state cleanly', () async {
      final store = _FakePaymentStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final sdk = _FakeRazorpayPaymentService(store);
      final container =
          await _createPaymentContainer(store: store, auth: auth, sdk: sdk);
      addTearDown(container.dispose);

      await container.read(paymentProvider.notifier).initialize();
      expect(container.read(paymentStatusProvider), PaymentUiPhase.ready);

      auth.simulateLogout();
      await container.pump();
      expect(
        container.read(paymentStatusProvider),
        PaymentUiPhase.loadingConfig,
      );
      expect(container.read(paymentProvider).pendingOrderId, isNull);
    });
  });

  group('Phase 10: UI Flows & Responsive Overflow Checks', () {
    testWidgets(
        'Checkout -> Pay Online -> Selection -> Failure & Retry -> Verified Payment Success',
        (tester) async {
      final store = _FakePaymentStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final sdk = _FakeRazorpayPaymentService(store);

      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            initialLocationProvider.overrideWithValue(RouteNames.checkout),
            authFoundationProvider.overrideWith(() => auth),
            razorpayPaymentServiceProvider.overrideWithValue(sdk),
            paymentRepositoryProvider
                .overrideWithValue(_FakePaymentRepository(store)),
            addressRepositoryProvider
                .overrideWithValue(_FakeAddressRepo(store)),
            cartRepositoryProvider.overrideWithValue(_FakeCartRepo(store)),
            checkoutRepositoryProvider.overrideWithValue(_FakeCheckoutRepo()),
            wishlistRepositoryProvider.overrideWithValue(_StubWishlistRepo()),
            homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
            productRepositoryProvider.overrideWithValue(_StubProductRepo()),
            searchRepositoryProvider.overrideWithValue(_StubSearchRepo()),
            filterRepositoryProvider.overrideWithValue(_StubFilterRepo()),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // From Checkout navigate to Payment Screen
      final onlineBtn = find.byKey(const Key('checkout_online_payment_button'));
      await tester.scrollUntilVisible(
        onlineBtn,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(onlineBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('payment_selection_view')), findsOneWidget);
      expect(find.textContaining('TEST MODE'), findsOneWidget);
      expect(
          find.byKey(const Key('payment_method_upi_intent')), findsOneWidget);
      // UPI collect disabled on merchant key -> not listed as selectable collect tile
      expect(find.byKey(const Key('payment_method_upi')), findsNothing);
      expect(find.byKey(const Key('payment_method_card')), findsOneWidget);

      // Select Credit/Debit Card and tap Pay Now
      await tester.tap(find.byKey(const Key('payment_method_card')));
      await tester.pumpAndSettle();

      final payNowBtn = find.byKey(const Key('payment_pay_now_button'));
      await tester.ensureVisible(payNowBtn);
      await tester.tap(payNowBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('payment_processing_card')), findsOneWidget);

      // Simulate Gateway Error -> Payment Failed screen
      sdk.triggerError(message: 'Issuer bank declined payment.');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('payment_failed_card')), findsOneWidget);
      expect(find.text('Payment Failed'), findsWidgets);
      expect(find.textContaining('Attempt #1'), findsOneWidget);

      // Retry Payment -> SDK opens -> Success callback verified by backend
      final retryBtn = find.byKey(const Key('payment_retry_button'));
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      sdk.triggerSuccess(paymentId: 'pay_verified_888');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('payment_success_card')), findsOneWidget);
      expect(find.text('Payment Successful'), findsOneWidget);
      expect(find.text('pay_verified_888'), findsOneWidget);
      expect(find.text('Visa Credit •••• 1111'), findsOneWidget);
      expect(
        find.byKey(const Key('payment_view_order_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'PaymentScreen renders cleanly with zero overflow at 320x640 and 800x1100',
        (tester) async {
      final store = _FakePaymentStore();
      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();

      for (final size in const [Size(320, 640), Size(800, 1100)]) {
        await tester.binding.setSurfaceSize(size);
        final sdk = _FakeRazorpayPaymentService(store);
        final auth = _TestAuthNotifier(
          const AuthFoundationState(
            status: AuthStatus.authenticated,
            customerId: 'cust-A',
            displayName: 'Moorthy',
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('payment_resp_${size.width}'),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authFoundationProvider.overrideWith(() => auth),
              razorpayPaymentServiceProvider.overrideWithValue(sdk),
              paymentRepositoryProvider
                  .overrideWithValue(_FakePaymentRepository(store)),
              addressRepositoryProvider
                  .overrideWithValue(_FakeAddressRepo(store)),
              cartRepositoryProvider.overrideWithValue(_FakeCartRepo(store)),
              checkoutRepositoryProvider.overrideWithValue(_FakeCheckoutRepo()),
            ],
            child: const MaterialApp(
              home: _PaymentTestHost(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('payment_selection_view')), findsOneWidget);
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}

class _PaymentTestHost extends ConsumerStatefulWidget {
  const _PaymentTestHost();

  @override
  ConsumerState<_PaymentTestHost> createState() => _PaymentTestHostState();
}

class _PaymentTestHostState extends ConsumerState<_PaymentTestHost> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(addressListProvider.notifier).loadAddresses();
      await ref.read(cartProvider.notifier).loadCart();
      await ref.read(checkoutProvider.notifier).validateCurrentCheckout();
    });
  }

  @override
  Widget build(BuildContext context) {
    return const PaymentScreen();
  }
}
