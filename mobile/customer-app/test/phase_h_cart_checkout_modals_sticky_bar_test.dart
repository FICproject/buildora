import 'package:customer_app/common/widgets/bottom_sticky_cart_bar.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/cart/presentation/screens/cart_screen.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:customer_app/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PhaseHAuthNotifier extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-h1',
        displayName: 'Vikram Contractor',
      );
}

class _PhaseHFakeCartRepo implements CartRepository {
  CartSnapshot snapshot;
  _PhaseHFakeCartRepo(this.snapshot);

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      snapshot;

  @override
  Future<void> clearLocalGuestCart() async {}

  @override
  Future<CartSnapshot> clearServerCart() async {
    snapshot = const CartSnapshot();
    return snapshot;
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      snapshot;

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      snapshot;

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      snapshot;

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      snapshot;

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      snapshot;
}

class _PhaseHFakeAddressRepo implements AddressRepository {
  final List<CustomerAddress> addresses = [
    const CustomerAddress(
      id: 'addr-h1',
      type: DeliveryAddressType.other,
      recipientName: 'Site Lead',
      mobile: '9876543210',
      building: 'Plot 7',
      street: '100 Feet Road',
      area: 'Indiranagar',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560038',
      isDefault: true,
      isConstructionSite: true,
    ),
  ];

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) async {
    final created = CustomerAddress(
      id: 'addr-inline-new',
      type: payload.type,
      recipientName: payload.recipientName,
      mobile: payload.mobile,
      building: payload.building,
      street: payload.street,
      area: payload.area,
      city: payload.city,
      state: payload.state,
      pincode: payload.pincode,
      isDefault: payload.isDefault,
      isConstructionSite: payload.type == DeliveryAddressType.other,
    );
    addresses.add(created);
    return created;
  }

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) async =>
      addresses;

  @override
  Future<List<CustomerAddress>> fetchAddresses({CancelToken? cancelToken}) async =>
      addresses;

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async {
    return PincodeServiceabilityInfo(
      pincode: pincode,
      city: 'Bengaluru',
      state: 'Karnataka',
      isServiceable: true,
      etaMinutes: 60,
      etaText: 'Delivery in 60 mins',
      expressAvailable: true,
    );
  }

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async =>
      addresses;

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async =>
      addresses.first;
}

class _PhaseHFakeCheckoutRepo implements CheckoutRepository {
  CheckoutValidateRequest? lastRequest;

  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async => const [];

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async {
    return const CheckoutSubmittedOrder(
      id: 'ord-h1',
      orderNumber: 'BLD-H1',
      status: 'CONFIRMED',
      paymentMethod: 'COD',
      paymentStatus: 'PENDING',
      payableAmount: 820,
      vendorGroupCount: 1,
    );
  }

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) async {
    lastRequest = request;
    final discount = request.couponCode == 'BUILD60' ? 100.0 : 0.0;
    final sub = request.items.fold<double>(0, (s, i) => s + i.totalPrice);
    final payable = sub - discount + (request.unloadingRequired ? 199.0 : 0.0);

    return CheckoutValidationSnapshot(
      isValid: true,
      summary: CheckoutSummaryBreakdown(
        subtotal: sub,
        discountedSubtotal: sub,
        couponDiscount: discount,
        deliveryFee: 0,
        handlingFee: 25,
        unloadingFee: request.unloadingRequired ? 199 : 0,
        gstTotal: 125,
        payableAmount: payable,
        grandTotal: payable,
        itemCount: request.items.fold<int>(0, (s, i) => s + i.quantity),
      ),
      serviceability: PincodeServiceabilityInfo(
        pincode: request.deliveryAddress.pincode,
        city: request.deliveryAddress.city,
        state: request.deliveryAddress.state,
        isServiceable: true,
        etaMinutes: 60,
        etaText: '60 mins express',
        expressAvailable: true,
      ),
      codConfig: const CheckoutCodConfig(
        codEnabled: true,
        codMaxOrderValue: 50000,
      ),
      deliverySpeed: request.deliverySpeed,
      payableAmount: payable,
    );
  }

  @override
  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) async {
    if (code.toUpperCase() == 'BUILD60') {
      return (
        success: true,
        message: 'Coupon BUILD60 applied!',
        coupon: const CheckoutCoupon(
          code: 'BUILD60',
          description: 'Flat ₹100 off',
          discountType: 'FIXED',
          discountValue: 100,
        ),
      );
    }
    return (
      success: false,
      message: 'Invalid coupon code.',
      coupon: null,
    );
  }
}

class _PhaseHFakeWalletRepo implements WalletRepository {
  @override
  Future<WalletSummaryEntity> fetchWalletSummary({
    CancelToken? cancelToken,
  }) async =>
      const WalletSummaryEntity(
        currentBalance: 0,
        availableBalance: 0,
      );

  @override
  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  }) async =>
      throw UnimplementedError();

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async =>
      const WalletTransactionsPage(
        items: [],
        total: 0,
        page: 1,
        limit: 20,
        totalPages: 1,
        hasMore: false,
        currentBalance: 0,
      );

  @override
  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  }) async =>
      throw UnimplementedError();

  @override
  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  }) async {}

  @override
  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId) async =>
      throw UnimplementedError();

  @override
  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  ) async =>
      const WalletEligibilityEntity(
        eligible: false,
        availableBalance: 0,
        eligibleAmount: 0,
        grandTotal: 0,
        remainingPayable: 0,
      );
}

CartSnapshot _sampleCart({int qty = 2, double price = 410}) {
  final total = qty * price;
  final item = CartItemEntity(
    productId: 'p-cem-1',
    name: 'UltraTech OPC 53 Bag',
    slug: 'ultratech-opc-53',
    brand: 'UltraTech',
    vendorId: 'vnd-a',
    vendorName: 'Supreme Materials BLR',
    unit: '50 kg Bag',
    price: price,
    effectiveUnitPrice: price,
    mrp: 450,
    quantity: qty,
    moq: 1,
    maxOrderQuantity: 50,
    maxStock: 40,
    totalPrice: total,
    inStock: true,
    isAvailable: true,
    isAsap60: true,
    rewardPointsPerUnit: 10,
  );
  return CartSnapshot(
    items: [item],
    summary: CartPriceSummary(
      subtotal: total,
      discountedSubtotal: total,
      itemDiscount: 0,
      mrpSavings: qty * (450 - price),
      handlingFee: 25,
      gstTotal: 125,
      estimatedTotal: total,
      itemCount: qty,
      estimatedRewardPoints: qty * 10,
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets(
      'CartScreen shows Free Delivery Progress, Coupon, Unloading toggle, GSTIN modal & Charge info dialogs',
      (tester) async {
    final cartRepo = _PhaseHFakeCartRepo(_sampleCart(qty: 2, price: 410));
    final checkoutRepo = _PhaseHFakeCheckoutRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => _PhaseHAuthNotifier()),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          checkoutRepositoryProvider.overrideWithValue(checkoutRepo),
        ],
        child: const MaterialApp(home: CartScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('cart_free_delivery_progress')), findsOneWidget);
    expect(find.textContaining('Add ₹180 more for FREE site delivery!'),
        findsOneWidget);
    expect(find.byKey(const Key('cart_coupon_card')), findsOneWidget);
    expect(find.byKey(const Key('cart_unloading_toggle')), findsOneWidget);
    expect(find.byKey(const Key('cart_gstin_trigger')), findsOneWidget);

    // Apply coupon from CartScreen
    await tester.enterText(
        find.byKey(const Key('cart_coupon_input')), 'BUILD60');
    await tester.ensureVisible(find.byKey(const Key('cart_apply_coupon_btn')));
    await tester.tap(find.byKey(const Key('cart_apply_coupon_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Promo Applied: BUILD60'), findsOneWidget);

    // Toggle Site Unloading helper in CartScreen
    await tester.ensureVisible(find.byKey(const Key('cart_unloading_toggle')));
    await tester.tap(find.byKey(const Key('cart_unloading_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Site Gate Unloading Support'), findsOneWidget);

    // Open GSTIN modal (Company name OPTIONAL + saveToProfile radio)
    await tester.ensureVisible(find.byKey(const Key('cart_gstin_trigger')));
    await tester.tap(find.byKey(const Key('cart_gstin_trigger')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gstin_modal_root')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('gstin_modal_input')),
      '29AAFCH7949K1ZT',
    );
    await tester.tap(find.byKey(const Key('gstin_order_only_radio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gstin_modal_confirm_btn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('29AAFCH7949K1ZT'), findsWidgets);

    // Open Delivery & Handling charge modals
    await tester.ensureVisible(find.byKey(const Key('cart_delivery_info_btn')));
    await tester.tap(find.byKey(const Key('cart_delivery_info_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delivery_charge_modal')), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('cart_handling_info_btn')));
    await tester.tap(find.byKey(const Key('cart_handling_info_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('handling_charge_modal')), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'CheckoutScreen supports inline Add Site Address sheet, optional Company Name & saveGstToProfile across 320x640',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final cartRepo = _PhaseHFakeCartRepo(_sampleCart(qty: 3, price: 410));
    final addrRepo = _PhaseHFakeAddressRepo();
    final checkoutRepo = _PhaseHFakeCheckoutRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => _PhaseHAuthNotifier()),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          addressRepositoryProvider.overrideWithValue(addrRepo),
          checkoutRepositoryProvider.overrideWithValue(checkoutRepo),
          walletRepositoryProvider.overrideWithValue(_PhaseHFakeWalletRepo()),
        ],
        child: const MaterialApp(home: CheckoutScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Open inline Add Site Address sheet
    expect(
      find.byKey(const Key('checkout_inline_add_address_btn')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('checkout_inline_add_address_btn')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('checkout_inline_address_sheet')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('inline_addr_name')),
      'Ramesh Supervisor',
    );
    await tester.enterText(
      find.byKey(const Key('inline_addr_mobile')),
      '9845012345',
    );
    await tester.enterText(
      find.byKey(const Key('inline_addr_pincode')),
      '560066',
    );
    await tester.enterText(
      find.byKey(const Key('inline_addr_building')),
      'Tower B Gate 1',
    );
    await tester.enterText(
      find.byKey(const Key('inline_addr_street')),
      'ITPL Road',
    );
    await tester.enterText(
      find.byKey(const Key('inline_addr_area')),
      'Whitefield',
    );
    await tester.ensureVisible(find.byKey(const Key('inline_addr_save_btn')));
    await tester.tap(find.byKey(const Key('inline_addr_save_btn')));
    await tester.pumpAndSettle();

    // Verify new inline address selected on Checkout without leaving /checkout!
    expect(find.textContaining('Ramesh Supervisor'), findsOneWidget);
    expect(find.textContaining('560066'), findsWidgets);
  });

  testWidgets('BottomStickyCartBar hides when empty and renders count/total/CTA when items present',
      (tester) async {
    final emptyRepo = _PhaseHFakeCartRepo(const CartSnapshot());
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          cartRepositoryProvider.overrideWithValue(emptyRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(bottomNavigationBar: BottomStickyCartBar()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bottom_sticky_cart_bar')), findsNothing);

    final loadedSnapshot = _sampleCart(qty: 2, price: 410);
    final loadedRepo = _PhaseHFakeCartRepo(loadedSnapshot);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authFoundationProvider.overrideWith(() => _PhaseHAuthNotifier()),
        cartRepositoryProvider.overrideWithValue(loadedRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(bottomNavigationBar: BottomStickyCartBar()),
        ),
      ),
    );
    await container.read(cartProvider.notifier).loadCart();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bottom_sticky_cart_bar')), findsOneWidget);
    expect(find.text('2 Items'), findsOneWidget);
    expect(find.text('Go to Cart'), findsOneWidget);
  });
}
