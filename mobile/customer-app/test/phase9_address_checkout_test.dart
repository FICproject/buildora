import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:customer_app/app.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/features/addresses/data/models/address_models.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/addresses/domain/repositories/address_repository.dart';
import 'package:customer_app/features/addresses/presentation/providers/address_providers.dart';
import 'package:customer_app/features/addresses/presentation/screens/address_form_screen.dart';
import 'package:customer_app/features/addresses/presentation/screens/addresses_screen.dart';
import 'package:customer_app/features/cart/data/models/cart_models.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/checkout/data/models/checkout_models.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:customer_app/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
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

  void simulateLogin({required String customerId, required String name}) {
    state = AuthFoundationState(
      status: AuthStatus.authenticated,
      customerId: customerId,
      displayName: name,
    );
  }

  void simulateLogout() {
    state = const AuthFoundationState(status: AuthStatus.unauthenticated);
  }
}

class _Phase9FakeStore {
  String activeCustomerId = 'cust-A';
  int addressSeq = 10;
  int orderSeq = 100;
  int placeOrderAttempts = 0;
  bool failNextSaveAddress = false;
  bool failNextPlaceOrderWithTimeoutAfterCreate = false;
  final Map<String, CheckoutSubmittedOrder> idempotencyOrders = {};

  final Map<String, List<CustomerAddress>> customerAddresses = {
    'cust-A': [
      const CustomerAddress(
        id: 'addr-1',
        type: DeliveryAddressType.other,
        customLabel: 'Indiranagar Site A',
        recipientName: 'Moorthy Contractor',
        mobile: '9876543210',
        building: 'Plot 14, Sai Towers',
        street: '100 Feet Road',
        area: 'Indiranagar',
        landmark: 'Near Metro Station',
        city: 'Bengaluru',
        district: 'Bengaluru Urban',
        state: 'Karnataka',
        pincode: '560038',
        country: 'India',
        deliveryInstructions: 'Call supervisor before unloading',
        isDefault: true,
        isConstructionSite: true,
      ),
      const CustomerAddress(
        id: 'addr-2',
        type: DeliveryAddressType.work,
        recipientName: 'Moorthy Office',
        mobile: '9876543210',
        building: 'Suite 302',
        street: 'MG Road',
        area: 'Ashok Nagar',
        city: 'Bengaluru',
        district: 'Bengaluru Urban',
        state: 'Karnataka',
        pincode: '560001',
        country: 'India',
        isDefault: false,
      ),
    ],
    'cust-B': [
      const CustomerAddress(
        id: 'addr-b1',
        type: DeliveryAddressType.home,
        recipientName: 'Customer B',
        mobile: '9988776655',
        building: 'Villa 9',
        street: 'Main Road',
        area: 'Whitefield',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
        isDefault: true,
      ),
    ],
  };

  final Map<String, List<CartItemEntity>> customerCarts = {
    'cust-A': [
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
    ],
  };

  final Map<String, List<CheckoutSubmittedOrder>> customerOrders = {};
  final List<String> placedIdempotencyKeys = [];
}

class _FakeAddressRepository implements AddressRepository {
  final _Phase9FakeStore store;
  _FakeAddressRepository(this.store);

  List<CustomerAddress> _list() =>
      store.customerAddresses.putIfAbsent(store.activeCustomerId, () => []);

  @override
  Future<List<CustomerAddress>> fetchAddresses(
      {CancelToken? cancelToken}) async {
    return List<CustomerAddress>.unmodifiable(_list());
  }

  @override
  Future<CustomerAddress> createAddress(AddressInputPayload payload) async {
    if (store.failNextSaveAddress) {
      store.failNextSaveAddress = false;
      throw const AddressFailure(
          'Pincode service validation failed on server.');
    }
    final list = _list();
    final shouldDefault = payload.isDefault || list.isEmpty;
    if (shouldDefault) {
      for (int i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isDefault: false);
      }
    }
    final created = CustomerAddress(
      id: 'addr-${++store.addressSeq}',
      type: payload.type,
      customLabel: payload.customLabel,
      recipientName: payload.recipientName,
      mobile: payload.mobile,
      alternatePhone: payload.alternatePhone,
      building: payload.building,
      street: payload.street,
      area: payload.area,
      landmark: payload.landmark,
      city: payload.city,
      district: payload.district,
      state: payload.state,
      pincode: payload.pincode,
      country: payload.country,
      deliveryInstructions: payload.deliveryInstructions,
      isDefault: shouldDefault,
      isConstructionSite: payload.type == DeliveryAddressType.other,
    );
    list.add(created);
    return created;
  }

  @override
  Future<CustomerAddress> updateAddress(
    String addressId,
    AddressInputPayload payload,
  ) async {
    if (store.failNextSaveAddress) {
      store.failNextSaveAddress = false;
      throw const AddressFailure('Unable to update address cleanly.');
    }
    final list = _list();
    final idx = list.indexWhere((a) => a.id == addressId);
    if (idx < 0) throw const AddressFailure('Address not found');
    final shouldDefault = payload.isDefault;
    if (shouldDefault) {
      for (int i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isDefault: false);
      }
    }
    final updated = list[idx].copyWith(
      type: payload.type,
      customLabel: payload.customLabel,
      recipientName: payload.recipientName,
      mobile: payload.mobile,
      building: payload.building,
      street: payload.street,
      area: payload.area,
      landmark: payload.landmark,
      city: payload.city,
      district: payload.district,
      state: payload.state,
      pincode: payload.pincode,
      country: payload.country,
      deliveryInstructions: payload.deliveryInstructions,
      isDefault: shouldDefault ? true : list[idx].isDefault,
      isConstructionSite: payload.type == DeliveryAddressType.other,
    );
    list[idx] = updated;
    return updated;
  }

  @override
  Future<List<CustomerAddress>> deleteAddress(String addressId) async {
    final list = _list();
    final idx = list.indexWhere((a) => a.id == addressId);
    if (idx < 0) return List<CustomerAddress>.unmodifiable(list);
    final wasDefault = list[idx].isDefault;
    list.removeAt(idx);
    if (wasDefault && list.isNotEmpty) {
      list[0] = list[0].copyWith(isDefault: true);
    }
    return List<CustomerAddress>.unmodifiable(list);
  }

  @override
  Future<List<CustomerAddress>> setDefaultAddress(String addressId) async {
    final list = _list();
    for (int i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(isDefault: list[i].id == addressId);
    }
    return List<CustomerAddress>.unmodifiable(list);
  }

  @override
  Future<PincodeServiceabilityInfo> lookupAndCheckPincode(
    String pincode, {
    CancelToken? cancelToken,
  }) async {
    if (pincode == '999999') {
      return const PincodeServiceabilityInfo(
        pincode: '999999',
        country: 'India',
        state: 'Karnataka',
        city: 'Outskirt Zone',
        district: 'Rural',
        localities: ['Remote Hub'],
        isServiceable: false,
        etaMinutes: 0,
        etaText: '',
        expressAvailable: false,
        message: 'Delivery is currently unavailable for pincode 999999.',
      );
    }
    return PincodeServiceabilityInfo(
      pincode: pincode,
      country: 'India',
      state: 'Karnataka',
      city: 'Bengaluru',
      district: 'Bengaluru Urban',
      localities: const ['Indiranagar', 'HAL 2nd Stage'],
      isServiceable: true,
      etaMinutes: 60,
      etaText: '60 mins express',
      expressAvailable: true,
      deliveryCharge: 0,
      freeDeliveryThreshold: 1000,
      message: 'Express 60-min construction material delivery active.',
    );
  }
}

class _FakeCheckoutRepository implements CheckoutRepository {
  final _Phase9FakeStore store;
  _FakeCheckoutRepository(this.store);

  @override
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) async {
    if (request.deliveryAddress.pincode == '999999') {
      return CheckoutValidationSnapshot(
        isValid: false,
        errors: const ['Delivery unavailable for pincode 999999.'],
        deliverySpeed: request.deliverySpeed,
        serviceability: const PincodeServiceabilityInfo(
          pincode: '999999',
          isServiceable: false,
          message: 'Delivery unavailable for pincode 999999.',
        ),
      );
    }

    final grouped = <String, List<CartItemEntity>>{};
    for (final item in request.items) {
      grouped.putIfAbsent(item.vendorId, () => []).add(item);
    }

    final vendorGroups = <CheckoutVendorGroup>[];
    final validatedItems = <CheckoutLineItem>[];
    double mrpSubtotal = 0;
    double discountedSubtotal = 0;
    double gstTotal = 0;
    int itemCount = 0;

    grouped.forEach((vendorId, items) {
      double vendorSubtotal = 0;
      int vendorQty = 0;
      final groupLines = <CheckoutLineItem>[];
      for (final it in items) {
        final lineTotal = it.effectiveUnitPrice * it.quantity;
        final mrpLine =
            (it.mrp > it.effectiveUnitPrice ? it.mrp : it.effectiveUnitPrice) *
                it.quantity;
        final gstLine = lineTotal * 0.18;
        mrpSubtotal += mrpLine;
        discountedSubtotal += lineTotal;
        gstTotal += gstLine;
        vendorSubtotal += lineTotal;
        vendorQty += it.quantity;
        itemCount += it.quantity;

        final cli = CheckoutLineItem(
          productId: it.productId,
          variantId: it.variantId,
          name: it.name,
          brand: it.brand,
          imageUrl: it.imageUrl,
          unit: it.unit,
          quantity: it.quantity,
          unitPrice: it.effectiveUnitPrice,
          mrp: it.mrp,
          gstRate: 18,
          gstAmount: gstLine,
          totalAmount: lineTotal,
          vendorId: vendorId,
          vendorName: it.vendorName,
        );
        groupLines.add(cli);
        validatedItems.add(cli);
      }

      vendorGroups.add(
        CheckoutVendorGroup(
          vendorId: vendorId,
          vendorName: items.first.vendorName,
          vendorCity: 'Bengaluru',
          vendorVerified: true,
          pickupWarehouseId: 'vwh-$vendorId',
          pickupLocationLabel: vendorId == 'vnd-a'
              ? 'Supreme Hub • Whitefield Industrial Area, Bengaluru'
              : 'Deccan Steel Hub • Peenya Phase 2, Bengaluru',
          pickupCity: 'Bengaluru',
          vendorSubtotal: vendorSubtotal,
          itemCount: vendorQty,
          estimatedDeliveryTime:
              request.deliverySpeed == CheckoutDeliverySpeed.asap60
                  ? '50-60 mins'
                  : 'Next Day Slot',
          items: groupLines,
        ),
      );
    });

    final couponDiscount = request.couponCode == 'BUILD100' ? 100.0 : 0.0;
    final deliveryFee =
        request.deliverySpeed == CheckoutDeliverySpeed.asap60 ? 49.0 : 0.0;
    final unloadingFee = request.unloadingRequired ? 150.0 : 0.0;
    final payable =
        discountedSubtotal - couponDiscount + deliveryFee + unloadingFee;

    return CheckoutValidationSnapshot(
      isValid: true,
      summary: CheckoutSummaryBreakdown(
        subtotal: mrpSubtotal,
        itemDiscount: mrpSubtotal - discountedSubtotal,
        discountedSubtotal: discountedSubtotal,
        couponDiscount: couponDiscount,
        deliveryFee: deliveryFee,
        handlingFee: 0,
        unloadingFee: unloadingFee,
        gstTotal: gstTotal,
        walletUsed: 0,
        grandTotal: payable,
        payableAmount: payable,
        itemCount: itemCount,
      ),
      vendorGroups: vendorGroups,
      validatedItems: validatedItems,
      serviceability: PincodeServiceabilityInfo(
        pincode: request.deliveryAddress.pincode,
        city: request.deliveryAddress.city,
        state: request.deliveryAddress.state,
        isServiceable: true,
        etaMinutes: 60,
        etaText: '50-60 mins express',
        expressAvailable: true,
        message: 'Express 60-min construction material delivery active.',
      ),
      codConfig: const CheckoutCodConfig(
        codEnabled: true,
        codMaxOrderValue: 50000,
      ),
      coupon: request.couponCode == 'BUILD100'
          ? const CheckoutCoupon(
              code: 'BUILD100',
              description: 'Flat ₹100 off construction order',
              discountType: 'FIXED',
              discountValue: 100,
              minOrderValue: 500,
            )
          : null,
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
    if (code.toUpperCase() == 'BUILD100') {
      return (
        success: true,
        message: 'Coupon BUILD100 applied (₹100 saved).',
        coupon: const CheckoutCoupon(
          code: 'BUILD100',
          description: 'Flat ₹100 off',
          discountType: 'FIXED',
          discountValue: 100,
        ),
      );
    }
    return (
      success: false,
      message: 'Coupon code is invalid or expired.',
      coupon: null,
    );
  }

  @override
  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async {
    store.placeOrderAttempts++;
    store.placedIdempotencyKeys.add(idempotencyKey);

    if (store.idempotencyOrders.containsKey(idempotencyKey)) {
      final existing = store.idempotencyOrders[idempotencyKey]!;
      return CheckoutSubmittedOrder(
        id: existing.id,
        orderNumber: existing.orderNumber,
        status: existing.status,
        paymentMethod: existing.paymentMethod,
        paymentStatus: existing.paymentStatus,
        payableAmount: existing.payableAmount,
        estimatedDeliveryTime: existing.estimatedDeliveryTime,
        vendorGroupCount: existing.vendorGroupCount,
        duplicatePrevented: true,
      );
    }

    final created = CheckoutSubmittedOrder(
      id: 'ord-${++store.orderSeq}',
      orderNumber: 'ORD-${store.orderSeq}',
      status: 'ORDER_PLACED',
      paymentMethod: 'COD',
      paymentStatus: 'PENDING',
      payableAmount: validatedSnapshot.payableAmount,
      estimatedDeliveryTime: '50-60 mins',
      vendorGroupCount: validatedSnapshot.vendorGroups.length,
    );
    store.idempotencyOrders[idempotencyKey] = created;
    store.customerOrders
        .putIfAbsent(store.activeCustomerId, () => [])
        .insert(0, created);

    if (store.failNextPlaceOrderWithTimeoutAfterCreate) {
      store.failNextPlaceOrderWithTimeoutAfterCreate = false;
      throw const CheckoutFailure(
        'Request timed out.',
        code: 'TIMEOUT',
        isTimeout: true,
      );
    }
    return created;
  }

  @override
  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async {
    return List<CheckoutSubmittedOrder>.unmodifiable(
      store.customerOrders[store.activeCustomerId] ?? const [],
    );
  }
}

class _FakeCartRepository implements CartRepository {
  final _Phase9FakeStore store;
  final LocalCacheService localCache;
  _FakeCartRepository(this.store, this.localCache);

  CartSnapshot _snap() {
    final items = store.customerCarts[store.activeCustomerId] ?? const [];
    final summary = CartSummaryModel.computeFallbackSummary(items);
    return CartSnapshot(
      items: List<CartItemEntity>.unmodifiable(items),
      summary: summary,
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
    store.customerCarts[store.activeCustomerId] = [];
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
  Future<void> clearLocalGuestCart() => localCache.clearGuestCart();

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}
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
      WishlistMoveToCartResult(
        wishlist: const [],
        cart: CartSnapshot(
          items: const [],
          summary: CartSummaryModel.computeFallbackSummary(const []),
        ),
      );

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
            exploreCategories: const <HomeCategory>[],
          );

  @override
  Future<({List<HomeProduct> dealProducts, List<HomeDealOffer> offers})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[],
          );

  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation({
    CancelToken? cancelToken,
  }) async =>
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
      const <HomeProduct>[];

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
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async =>
      const [];
}

class _StubSearchRepo implements SearchRepository {
  final LocalCacheService _cache;
  _StubSearchRepo(this._cache);

  @override
  Future<void> clearRecentSearches() => _cache.clearSearchHistory();

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      SearchSuggestionsBundle(query: query);

  @override
  List<String> loadRecentSearches() => _cache.getSearchHistory();

  @override
  Future<void> removeRecentSearch(String term) => _cache.removeSearchTerm(term);

  @override
  Future<void> saveRecentSearch(String term) => _cache.addSearchTerm(term);

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async =>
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
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      FilterConfigurationResult(
        dimensions: const [],
        hasFilterConfiguration: false,
        filterConfigVersion: 1,
        totalMatchingProducts: 0,
        fetchedAt: DateTime.now(),
      );
}

Future<ProviderContainer> _createTestContainer({
  required _Phase9FakeStore store,
  required _TestAuthNotifier auth,
}) async {
  SharedPreferences.setMockInitialValues({'onboarding_completed': true});
  final prefs = await SharedPreferences.getInstance();
  final cache = LocalCacheService(prefs);
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authFoundationProvider.overrideWith(() => auth),
      addressRepositoryProvider
          .overrideWithValue(_FakeAddressRepository(store)),
      checkoutRepositoryProvider
          .overrideWithValue(_FakeCheckoutRepository(store)),
      cartRepositoryProvider
          .overrideWithValue(_FakeCartRepository(store, cache)),
      wishlistRepositoryProvider.overrideWithValue(_StubWishlistRepo()),
      homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
      productRepositoryProvider.overrideWithValue(_StubProductRepo()),
      searchRepositoryProvider.overrideWithValue(_StubSearchRepo(cache)),
      filterRepositoryProvider.overrideWithValue(_StubFilterRepo()),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 9: Models & Serialization', () {
    test('CustomerAddressModel parses CONSTRUCTION_SITE and serializes cleanly',
        () {
      final addr = CustomerAddressModel.tryFromJson(const {
        'id': 'addr-101',
        'type': 'CONSTRUCTION_SITE',
        'customLabel': 'HSR Phase 2 Site',
        'recipientName': 'Ramesh Kumar',
        'mobile': '9845098450',
        'building': 'Plot 88',
        'street': '27th Main',
        'area': 'HSR Layout',
        'landmark': 'Near BDA Complex',
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'pincode': '560102',
        'isDefault': true,
      });

      expect(addr, isNotNull);
      expect(addr!.type, DeliveryAddressType.other);
      expect(addr.typeDisplayLabel, 'HSR Phase 2 Site');
      expect(addr.isConstructionSite, isTrue);

      final payload = AddressInputPayload(
        type: addr.type,
        customLabel: addr.customLabel,
        recipientName: addr.recipientName,
        mobile: addr.mobile,
        building: addr.building,
        street: addr.street,
        area: addr.area,
        city: addr.city,
        state: addr.state,
        pincode: addr.pincode,
        isDefault: true,
      );
      final req = CustomerAddressModel.toRequestJson(payload);
      expect(req['type'], 'CONSTRUCTION_SITE');
      expect(req['isConstructionSite'], isTrue);
      expect(req['isDefault'], isTrue);
    });

    test(
        'PincodeServiceabilityModel parses serviceable & non-serviceable payloads',
        () {
      final serviceable = PincodeServiceabilityModel.fromJson(const {
        'pincode': '560038',
        'state': 'Karnataka',
        'city': 'Bengaluru',
        'district': 'Bengaluru Urban',
        'localities': ['Indiranagar'],
        'isServiceable': true,
        'etaMinutes': 60,
        'etaText': '60 mins',
        'expressAvailable': true,
        'message': 'Delivering fast.',
      });
      expect(serviceable.isServiceable, isTrue);
      expect(serviceable.expressAvailable, isTrue);
      expect(serviceable.localities, contains('Indiranagar'));

      final unserviceable = PincodeServiceabilityModel.fromJson(const {
        'pincode': '999999',
        'isServiceable': false,
        'message': 'Area not covered yet.',
      });
      expect(unserviceable.isServiceable, isFalse);
      expect(unserviceable.message, 'Area not covered yet.');
    });

    test('CheckoutModels parses vendor pickup hub groups & COD config', () {
      final snap = CheckoutModels.fromValidateEnvelope(
        const {
          'success': true,
          'data': {
            'summary': {
              'subtotal': 1580,
              'itemDiscount': 140,
              'discountedSubtotal': 1440,
              'couponDiscount': 100,
              'deliveryFee': 49,
              'handlingFee': 0,
              'unloadingFee': 0,
              'gstTotal': 259.2,
              'grandTotal': 1389,
              'payableAmount': 1389,
              'itemCount': 3,
            },
            'vendorGroups': [
              {
                'vendorId': 'vnd-a',
                'vendorName': 'Supreme Materials BLR',
                'vendorCity': 'Bengaluru',
                'vendorVerified': true,
                'pickupWarehouseId': 'vwh-1',
                'pickupLocationLabel': 'Whitefield Supplier Depot',
                'pickupCity': 'Bengaluru',
                'vendorSubtotal': 820,
                'itemCount': 2,
                'estimatedDeliveryTime': '50-60 mins',
                'items': [
                  {
                    'productId': 'p-cem-1',
                    'name': 'UltraTech OPC 53 Bag',
                    'quantity': 2,
                    'effectiveUnitPrice': 410,
                    'totalAmount': 820,
                    'vendorId': 'vnd-a',
                  },
                ],
              },
            ],
            'codConfig': {'codEnabled': true, 'codMaxOrderValue': 25000},
          },
        },
        CheckoutDeliverySpeed.asap60,
      );

      expect(snap.isValid, isTrue);
      expect(snap.vendorGroups.length, 1);
      expect(snap.vendorGroups.first.pickupLocationLabel,
          'Whitefield Supplier Depot');
      expect(snap.codConfig.canUseCod(1389), isTrue);
      expect(snap.codConfig.canUseCod(30000), isFalse);
    });
  });

  group('Phase 9: State Management & Safeguards', () {
    test(
        'Address CRUD, default promotion on delete, and customer session switch isolation',
        () async {
      final store = _Phase9FakeStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final container = await _createTestContainer(store: store, auth: auth);
      addTearDown(container.dispose);

      await container.read(addressListProvider.notifier).loadAddresses();
      expect(container.read(addressListProvider).addresses.length, 2);
      expect(container.read(defaultAddressProvider)?.id, 'addr-1');

      // Delete default addr-1 -> addr-2 promoted to default.
      final delRes = await container
          .read(addressListProvider.notifier)
          .deleteAddress('addr-1');
      expect(delRes.success, isTrue);
      expect(container.read(addressListProvider).addresses.length, 1);
      expect(container.read(defaultAddressProvider)?.id, 'addr-2');

      // Logout clears customer addresses cleanly; Customer B sees only B's address.
      auth.simulateLogout();
      await container.pump();
      expect(container.read(addressListProvider).addresses, isEmpty);

      store.activeCustomerId = 'cust-B';
      auth.simulateLogin(customerId: 'cust-B', name: 'Customer B');
      await container.pump();
      await container.read(addressListProvider.notifier).loadAddresses();
      expect(container.read(addressListProvider).addresses.length, 1);
      expect(container.read(addressListProvider).addresses.first.id, 'addr-b1');
    });

    test(
        'Checkout validation, coupon/unloading recalculation, and COD idempotent timeout reconciliation',
        () async {
      final store = _Phase9FakeStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );
      final container = await _createTestContainer(store: store, auth: auth);
      addTearDown(container.dispose);

      await container.read(addressListProvider.notifier).loadAddresses();
      await container.read(cartProvider.notifier).loadCart();
      await container.read(checkoutProvider.notifier).validateCurrentCheckout();

      final initialVal = container.read(checkoutProvider).validation;
      expect(initialVal, isNotNull);
      expect(initialVal!.isValid, isTrue);
      expect(initialVal.vendorGroups.length, 2);
      // 820 + 620 + 49 asap60 delivery = 1489
      expect(initialVal.payableAmount, 1489);

      // Apply coupon & toggle unloading
      final couponOk = await container
          .read(checkoutProvider.notifier)
          .applyCoupon('BUILD100');
      expect(couponOk, isTrue);
      await container.read(checkoutProvider.notifier).toggleUnloading(true);
      // 1440 - 100 + 49 + 150 = 1539
      expect(container.read(checkoutProvider).validation!.payableAmount, 1539);

      // Simulate network timeout AFTER backend created COD order -> single reconciliation without duplicate order!
      store.failNextPlaceOrderWithTimeoutAfterCreate = true;
      final order =
          await container.read(checkoutProvider.notifier).submitCodOrder();
      expect(order, isNotNull);
      expect(order!.paymentMethod, 'COD');
      expect(order.paymentStatus, 'PENDING');
      expect(order.vendorGroupCount, 2);
      expect(store.placeOrderAttempts, 1);

      // Subsequent submit returns already-submitted order without firing a second order API call.
      final secondSubmit =
          await container.read(checkoutProvider.notifier).submitCodOrder();
      expect(secondSubmit?.id, order.id);
      expect(store.placeOrderAttempts, 1);
    });
  });

  group('Phase 9: UI, Navigation & Responsive Overflow Checks', () {
    testWidgets(
        'Cart -> Checkout multi-vendor summary -> Apply coupon -> COD Confirmation (PENDING)',
        (tester) async {
      final store = _Phase9FakeStore();
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );

      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            initialLocationProvider.overrideWithValue(RouteNames.cart),
            authFoundationProvider.overrideWith(() => auth),
            addressRepositoryProvider
                .overrideWithValue(_FakeAddressRepository(store)),
            checkoutRepositoryProvider
                .overrideWithValue(_FakeCheckoutRepository(store)),
            cartRepositoryProvider
                .overrideWithValue(_FakeCartRepository(store, cache)),
            wishlistRepositoryProvider.overrideWithValue(_StubWishlistRepo()),
            homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
            productRepositoryProvider.overrideWithValue(_StubProductRepo()),
            searchRepositoryProvider.overrideWithValue(_StubSearchRepo(cache)),
            filterRepositoryProvider.overrideWithValue(_StubFilterRepo()),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Proceed from Cart to Checkout
      final checkoutBtn = find.byKey(const Key('cart_checkout_hook_button'));
      await tester.ensureVisible(checkoutBtn);
      await tester.tap(checkoutBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('checkout_address_card')), findsOneWidget);
      expect(find.byKey(const Key('checkout_vendor_groups')), findsOneWidget);
      expect(find.textContaining('Supreme Materials BLR'), findsWidgets);
      expect(find.textContaining('Deccan Steel Hub'), findsWidgets);
      expect(find.textContaining('Whitefield Industrial Area'), findsOneWidget);

      // Apply promo coupon BUILD100
      final scrollableFinder = find.byType(Scrollable).last;
      final couponField = find.byKey(const Key('checkout_coupon_input'));
      final applyCouponBtn = find.byKey(const Key('checkout_apply_coupon_btn'));
      await tester.scrollUntilVisible(
        couponField,
        150,
        scrollable: scrollableFinder,
      );
      await tester.pumpAndSettle();
      await tester.enterText(couponField, 'BUILD100');
      await tester.ensureVisible(applyCouponBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyCouponBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('Applied: BUILD100'), findsOneWidget);

      // Place Order (Pay on Delivery)
      final codBtn = find.byKey(const Key('checkout_cod_button'));
      await tester.scrollUntilVisible(
        codBtn,
        150,
        scrollable: scrollableFinder,
      );
      await tester.pumpAndSettle();
      await tester.tap(codBtn);
      await tester.pumpAndSettle();

      // Confirm modal
      expect(find.text('Confirm Pay on Delivery Order?'), findsOneWidget);
      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('checkout_order_confirmed_card')),
        findsOneWidget,
      );
      expect(find.text('Order Placed Successfully!'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'AddressFormScreen keeps form values on server error and validates non-serviceable pincode',
        (tester) async {
      final store = _Phase9FakeStore()..failNextSaveAddress = true;
      final auth = _TestAuthNotifier(
        const AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: 'cust-A',
          displayName: 'Moorthy',
        ),
      );

      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();

      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            addressRepositoryProvider
                .overrideWithValue(_FakeAddressRepository(store)),
          ],
          child: const MaterialApp(
            home: AddressFormScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter non-serviceable pincode 999999 -> error shown cleanly
      await tester.enterText(
        find.byKey(const Key('address_field_pincode')),
        '999999',
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
            'Delivery is currently unavailable for pincode 999999'),
        findsOneWidget,
      );

      // Enter serviceable pincode & form inputs, fail backend save -> inputs preserved
      await tester.enterText(
        find.byKey(const Key('address_field_pincode')),
        '560038',
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('address_field_name')),
        'Suresh Builder',
      );
      await tester.enterText(
        find.byKey(const Key('address_field_mobile')),
        '9876543211',
      );
      await tester.enterText(
        find.byKey(const Key('address_field_building')),
        'Plot 77',
      );
      await tester.enterText(
        find.byKey(const Key('address_field_street')),
        '6th Main',
      );
      await tester.enterText(
        find.byKey(const Key('address_field_area')),
        'Indiranagar',
      );

      final saveBtn = find.byKey(const Key('address_save_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Form input must be preserved after recoverable backend error
      expect(find.text('Suresh Builder'), findsOneWidget);
      expect(find.text('Plot 77'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'AddressesScreen and CheckoutScreen render with zero overflow at 320x640 and 800x1100',
        (tester) async {
      final store = _Phase9FakeStore();

      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      for (final size in const [Size(320, 640), Size(800, 1100)]) {
        await tester.binding.setSurfaceSize(size);
        final checkoutAuth = _TestAuthNotifier(
          const AuthFoundationState(
            status: AuthStatus.authenticated,
            customerId: 'cust-A',
            displayName: 'Moorthy',
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('scope_checkout_${size.width}'),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authFoundationProvider.overrideWith(() => checkoutAuth),
              addressRepositoryProvider
                  .overrideWithValue(_FakeAddressRepository(store)),
              checkoutRepositoryProvider
                  .overrideWithValue(_FakeCheckoutRepository(store)),
              cartRepositoryProvider
                  .overrideWithValue(_FakeCartRepository(store, cache)),
            ],
            child: const MaterialApp(
              home: CheckoutScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('checkout_price_summary')), findsOneWidget);

        final addressesAuth = _TestAuthNotifier(
          const AuthFoundationState(
            status: AuthStatus.authenticated,
            customerId: 'cust-A',
            displayName: 'Moorthy',
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('scope_addresses_${size.width}'),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authFoundationProvider.overrideWith(() => addressesAuth),
              addressRepositoryProvider
                  .overrideWithValue(_FakeAddressRepository(store)),
            ],
            child: const MaterialApp(
              home: AddressesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('INDIRANAGAR SITE A'), findsOneWidget);
        expect(find.textContaining('Moorthy Contractor'), findsOneWidget);
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}
