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
import 'package:customer_app/features/cart/data/models/cart_models.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/cart/presentation/widgets/cart_quantity_selector.dart';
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
import 'package:customer_app/features/wishlist/data/models/wishlist_models.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';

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

class _FakeBackendStore {
  final Map<String, Map<String, CartItemEntity>> customerCarts = {};
  final Map<String, List<String>> customerWishlists = {};
  String activeCustomerId = 'cust-A';

  final Map<String, CatalogProductItem> catalog = {
    'p-cem-1': const CatalogProductItem(
      id: 'p-cem-1',
      name: 'UltraTech OPC 53 Bag',
      slug: 'ultratech-opc-53',
      brand: 'UltraTech',
      price: 410,
      mrp: 450,
      discount: 9,
      unit: '50 kg Bag',
      availableStock: 10,
      inStock: true,
      isAsap60: true,
      moq: 1,
      maxOrderQuantity: 8,
      vendorId: 'vnd-a',
      vendorName: 'Supreme Materials BLR',
    ),
    'p-steel-1': const CatalogProductItem(
      id: 'p-steel-1',
      name: 'JSW TMT Bar 12mm',
      slug: 'jsw-tmt-12mm',
      brand: 'JSW Steel',
      price: 620,
      mrp: 680,
      discount: 9,
      unit: 'Piece',
      availableStock: 25,
      inStock: true,
      isAsap60: false,
      moq: 2,
      vendorId: 'vnd-b',
      vendorName: 'Metro Steel Hub',
    ),
    'p-paint-1': const CatalogProductItem(
      id: 'p-paint-1',
      name: 'Birla Opus Exterior Primer',
      slug: 'birla-opus-primer',
      brand: 'Birla Opus',
      price: 395,
      mrp: 480,
      discount: 18,
      unit: 'Litre',
      availableStock: 12,
      inStock: true,
      isAsap60: true,
      moq: 1,
      hasMultipleVariants: false,
      vendorId: 'vnd-a',
      vendorName: 'Supreme Materials BLR',
    ),
  };

  bool failNextCartMutation = false;
  bool failNextMerge = false;
  bool failNextWishlistMutation = false;
  bool simulatePriceChangeOnValidate = false;
  bool simulateUnavailableSteel = false;
  Duration artificialDelay = Duration.zero;
  int addCalls = 0;
  int mergeCalls = 0;
  int wishlistToggleCalls = 0;
  final Set<String> seenMergeKeys = {};
}

class _StatefulCartRepo implements CartRepository {
  final _FakeBackendStore store;
  final LocalCacheService localCache;

  _StatefulCartRepo(this.store, this.localCache);

  CartSnapshot _buildSnapshot(
    String customerId, {
    List<CartValidationIssue> issues = const [],
    List<String> adjustments = const [],
    bool isGuest = false,
  }) {
    final map = store.customerCarts[customerId] ?? const {};
    final active = map.values.where((e) => e.isAvailable && e.inStock).toList();
    final unavailable =
        map.values.where((e) => !e.isAvailable || !e.inStock).toList();
    final summary = CartSummaryModel.computeFallbackSummary(active);
    return CartSnapshot(
      items: active,
      unavailableItems: unavailable,
      issues: issues,
      adjustments: adjustments,
      summary: summary,
      isGuest: isGuest,
    );
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async {
    if (store.artificialDelay > Duration.zero) {
      await Future<void>.delayed(store.artificialDelay);
    }
    return _buildSnapshot(store.activeCustomerId);
  }

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    store.addCalls++;
    if (store.artificialDelay > Duration.zero) {
      await Future<void>.delayed(store.artificialDelay);
    }
    if (store.failNextCartMutation) {
      store.failNextCartMutation = false;
      throw const CartFailure(
        'Selected material is temporarily out of stock.',
        code: 'OUT_OF_STOCK',
        availableStock: 0,
      );
    }

    final cat = store.catalog[productId];
    if (cat == null) {
      throw const CartFailure('Product unavailable',
          code: 'PRODUCT_UNAVAILABLE');
    }

    final map =
        store.customerCarts.putIfAbsent(store.activeCustomerId, () => {});
    final key = '$productId::${variantId ?? ''}';
    final existing = map[key];
    final cap = cat.maxOrderQuantity != null
        ? (cat.availableStock < cat.maxOrderQuantity!
            ? cat.availableStock
            : cat.maxOrderQuantity!)
        : cat.availableStock;
    final addQty = quantity ?? (existing != null ? 1 : cat.moq);
    final nextQty = existing != null ? existing.quantity + addQty : addQty;
    if (nextQty > cap) {
      throw CartFailure(
        'Maximum allowed quantity ($cap) reached.',
        code: 'INSUFFICIENT_STOCK',
        availableStock: cap,
      );
    }

    map[key] = CartItemEntity(
      productId: cat.id,
      variantId: variantId,
      name: cat.name,
      slug: cat.slug,
      brand: cat.brand,
      vendorId: cat.vendorId,
      vendorName: cat.vendorName,
      unit: cat.unit,
      price: cat.price,
      effectiveUnitPrice: cat.price,
      mrp: cat.mrp,
      quantity: nextQty,
      moq: cat.moq,
      maxOrderQuantity: cat.maxOrderQuantity,
      maxStock: cat.availableStock,
      totalPrice: cat.price * nextQty,
      inStock: cat.inStock,
      isAvailable: true,
      isAsap60: cat.isAsap60,
    );
    return _buildSnapshot(store.activeCustomerId);
  }

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async {
    if (store.failNextCartMutation) {
      store.failNextCartMutation = false;
      throw const CartFailure('Server failed updating quantity.');
    }
    final map =
        store.customerCarts.putIfAbsent(store.activeCustomerId, () => {});
    final key = '$productId::${variantId ?? ''}';
    if (quantity <= 0) {
      map.remove(key);
    } else {
      final line = map[key];
      if (line == null) {
        throw const CartFailure('Item not found', code: 'CART_ITEM_NOT_FOUND');
      }
      if (line.effectiveMaxCap > 0 && quantity > line.effectiveMaxCap) {
        throw CartFailure(
          'Only ${line.effectiveMaxCap} units available.',
          code: 'INSUFFICIENT_STOCK',
          availableStock: line.effectiveMaxCap,
        );
      }
      map[key] = line.copyWith(quantity: quantity);
    }
    return _buildSnapshot(store.activeCustomerId);
  }

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async {
    final map =
        store.customerCarts.putIfAbsent(store.activeCustomerId, () => {});
    map.remove('$productId::${variantId ?? ''}');
    return _buildSnapshot(store.activeCustomerId);
  }

  @override
  Future<CartSnapshot> clearServerCart() async {
    store.customerCarts[store.activeCustomerId] = {};
    return _buildSnapshot(store.activeCustomerId);
  }

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async {
    store.mergeCalls++;
    if (store.failNextMerge) {
      store.failNextMerge = false;
      throw const CartFailure('Network failed during guest cart merge.');
    }
    if (store.seenMergeKeys.contains(idempotencyKey)) {
      return _buildSnapshot(store.activeCustomerId);
    }
    store.seenMergeKeys.add(idempotencyKey);

    final map =
        store.customerCarts.putIfAbsent(store.activeCustomerId, () => {});
    final adjustments = <String>[];
    for (final g in guestItems) {
      final cat = store.catalog[g.productId];
      if (cat == null) continue;
      final existing = map[g.lineKey];
      final combined = (existing?.quantity ?? 0) + g.quantity;
      final cap = cat.maxOrderQuantity != null &&
              cat.maxOrderQuantity! < cat.availableStock
          ? cat.maxOrderQuantity!
          : cat.availableStock;
      final clamped = combined > cap ? cap : combined;
      if (clamped < combined) {
        adjustments.add('${cat.name} quantity adjusted to limit ($cap).');
      }
      map[g.lineKey] = CartItemEntity(
        productId: cat.id,
        variantId: g.variantId,
        name: cat.name,
        slug: cat.slug,
        brand: cat.brand,
        vendorId: cat.vendorId,
        vendorName: cat.vendorName,
        unit: cat.unit,
        price: cat.price,
        effectiveUnitPrice: cat.price,
        mrp: cat.mrp,
        quantity: clamped,
        moq: cat.moq,
        maxOrderQuantity: cat.maxOrderQuantity,
        maxStock: cat.availableStock,
        totalPrice: cat.price * clamped,
        inStock: true,
        isAvailable: true,
        isAsap60: cat.isAsap60,
      );
    }
    return _buildSnapshot(store.activeCustomerId, adjustments: adjustments);
  }

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async {
    final active = <CartItemEntity>[];
    final unavailable = <CartItemEntity>[];
    final issues = <CartValidationIssue>[];
    final adjustments = <String>[];

    for (final g in guestItems) {
      if (store.simulateUnavailableSteel && g.productId == 'p-steel-1') {
        const msg = 'JSW TMT Bar 12mm is currently unavailable.';
        unavailable.add(
          g.copyWith(
            isAvailable: false,
            inStock: false,
            maxStock: 0,
            issueCode: CartValidationIssueCode.productUnavailable,
            issueMessage: msg,
          ),
        );
        issues.add(
          CartValidationIssue(
            productId: g.productId,
            variantId: g.variantId,
            code: CartValidationIssueCode.productUnavailable,
            message: msg,
          ),
        );
        adjustments.add(msg);
        continue;
      }

      final cat = store.catalog[g.productId];
      if (cat == null) continue;
      final currentPrice =
          store.simulatePriceChangeOnValidate && g.productId == 'p-cem-1'
              ? 435.0
              : cat.price;
      final priceChanged = (currentPrice - g.effectiveUnitPrice).abs() >= 1;
      if (priceChanged) {
        adjustments.add(
            'UltraTech OPC 53 Bag price updated to ₹${currentPrice.round()}.');
      }

      active.add(
        CartItemEntity(
          productId: cat.id,
          variantId: g.variantId,
          name: cat.name,
          slug: cat.slug,
          brand: cat.brand,
          vendorId: cat.vendorId,
          vendorName: cat.vendorName,
          unit: cat.unit,
          price: currentPrice,
          effectiveUnitPrice: currentPrice,
          mrp: cat.mrp,
          quantity: g.quantity,
          moq: cat.moq,
          maxOrderQuantity: cat.maxOrderQuantity,
          maxStock: cat.availableStock,
          totalPrice: currentPrice * g.quantity,
          inStock: true,
          isAvailable: true,
          isAsap60: cat.isAsap60,
          previousUnitPrice:
              priceChanged ? g.effectiveUnitPrice : g.previousUnitPrice,
          issueCode: priceChanged ? CartValidationIssueCode.priceChanged : null,
          issueMessage: priceChanged ? 'Price updated' : null,
        ),
      );
    }

    return CartSnapshot(
      items: active,
      unavailableItems: unavailable,
      issues: issues,
      adjustments: adjustments,
      summary: CartSummaryModel.computeFallbackSummary(active),
      isGuest: true,
    );
  }

  @override
  List<CartItemEntity> loadLocalGuestCart() {
    final raw = localCache.getGuestCartItems();
    return raw
        .map((e) => CartItemModel.tryFromJson(e))
        .whereType<CartItemEntity>()
        .toList();
  }

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) {
    return localCache.saveGuestCartItems(
      items.map(CartItemModel.toGuestCacheJson).toList(growable: false),
    );
  }

  @override
  Future<void> clearLocalGuestCart() => localCache.clearGuestCart();
}

class _StatefulWishlistRepo implements WishlistRepository {
  final _FakeBackendStore store;
  final _StatefulCartRepo cartRepo;

  _StatefulWishlistRepo(this.store, this.cartRepo);

  List<WishlistProductItem> _resolveForCustomer(String customerId) {
    final ids = store.customerWishlists[customerId] ?? const [];
    return ids.map((id) {
      final p = store.catalog[id]!;
      return WishlistProductItem(
        id: p.id,
        name: p.name,
        slug: p.slug,
        brand: p.brand,
        price: p.price,
        mrp: p.mrp,
        discountPercent: p.discount,
        unit: p.unit,
        availableStock: p.availableStock,
        inStock: p.inStock,
        isAsap60: p.isAsap60,
        moq: p.moq,
        maxOrderQuantity: p.maxOrderQuantity,
        hasMultipleVariants: p.hasMultipleVariants,
        defaultVariantId: p.defaultVariantId,
        vendorId: p.vendorId,
        vendorName: p.vendorName,
      );
    }).toList();
  }

  @override
  Future<List<WishlistProductItem>> fetchWishlist(
      {CancelToken? cancelToken}) async {
    return _resolveForCustomer(store.activeCustomerId);
  }

  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async {
    store.wishlistToggleCalls++;
    if (store.artificialDelay > Duration.zero) {
      await Future<void>.delayed(store.artificialDelay);
    }
    if (store.failNextWishlistMutation) {
      store.failNextWishlistMutation = false;
      throw const WishlistFailure('Could not save item to server wishlist.');
    }
    final list =
        store.customerWishlists.putIfAbsent(store.activeCustomerId, () => []);
    if (!list.contains(productId)) {
      list.insert(0, productId);
    }
    return _resolveForCustomer(store.activeCustomerId);
  }

  @override
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async {
    store.wishlistToggleCalls++;
    if (store.failNextWishlistMutation) {
      store.failNextWishlistMutation = false;
      throw const WishlistFailure('Failed removing wishlist item.');
    }
    final list =
        store.customerWishlists.putIfAbsent(store.activeCustomerId, () => []);
    list.remove(productId);
    return _resolveForCustomer(store.activeCustomerId);
  }

  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async {
    final cartSnap = await cartRepo.addServerCartItem(
      productId: productId,
      variantId: variantId,
      quantity: quantity,
    );
    final list =
        store.customerWishlists.putIfAbsent(store.activeCustomerId, () => []);
    list.remove(productId);
    return WishlistMoveToCartResult(
      wishlist: _resolveForCustomer(store.activeCustomerId),
      cart: cartSnap,
    );
  }
}

class _StubProductRepo implements ProductRepository {
  final _FakeBackendStore store;
  _StubProductRepo(this.store);

  @override
  void clearCache() {}

  @override
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final cat = store.catalog.values.firstWhere(
      (e) => e.slug == idOrSlug || e.id == idOrSlug,
      orElse: () => store.catalog['p-cem-1']!,
    );
    return ProductDetail(
      id: cat.id,
      slug: cat.slug,
      sku: cat.id,
      name: cat.name,
      brand: cat.brand,
      brandSlug: 'brand',
      mainCategoryId: 'm1',
      mainCategorySlug: 'civil',
      mainCategoryName: 'Civil',
      childCategoryId: 'c1',
      childCategorySlug: 'cement',
      childCategoryName: 'Cement',
      productTypeId: 'pt1',
      productTypeSlug: 'opc',
      productTypeName: 'OPC',
      imageUrls: const [],
      price: cat.price,
      mrp: cat.mrp,
      discount: cat.discount,
      gstRate: 18,
      moq: cat.moq,
      unit: cat.unit,
      packSize: cat.unit,
      availableStock: cat.availableStock,
      inStock: cat.inStock,
      rating: 4.7,
      reviewCount: 12,
      deliverySpeedAvailable: cat.isAsap60 ? const ['ASAP_60'] : const [],
      shortDescription: '',
      description: 'Certified product description.',
      descriptionHtml: '',
      highlights: const [],
      applications: const [],
      installationTips: const [],
      safetyInstructions: const [],
      specifications: const [],
      faqs: const [],
      returnPolicyText: '',
      vendorId: cat.vendorId,
      vendorName: cat.vendorName,
      vendorCity: 'Bengaluru',
      vendorVerified: true,
      attributes: const [],
      variants: const [],
      bulkPricing: const [],
      fetchedAt: DateTime(2026),
    );
  }

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async =>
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

class _StubSearchRepo implements SearchRepository {
  final LocalCacheService _cache;
  final _FakeBackendStore _store;
  _StubSearchRepo(this._cache, this._store);

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      SearchSuggestionsBundle(query: query);

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    return PaginatedProductsResult(
      items: _store.catalog.values.toList(),
      total: _store.catalog.length,
      page: 1,
      limit: limit,
      totalPages: 1,
    );
  }

  @override
  List<String> loadRecentSearches() => _cache.getSearchHistory();

  @override
  Future<void> saveRecentSearch(String term) => _cache.addSearchTerm(term);

  @override
  Future<void> removeRecentSearch(String term) => _cache.removeSearchTerm(term);

  @override
  Future<void> clearRecentSearches() => _cache.clearSearchHistory();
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
        totalMatchingProducts: 3,
        fetchedAt: DateTime.now(),
      );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test(
      'CartSnapshotModel groups multi-vendor items, preserves variants & marks checkout delivery',
      () {
    final snapshot = CartSnapshotModel.fromServerPayload({
      'items': [
        {
          'productId': 'p1',
          'variantId': 'v1',
          'variantName': 'White 1kg',
          'name': 'Birla White (White 1kg)',
          'slug': 'birla-white',
          'vendorId': 'vnd-a',
          'vendorName': 'Supreme Materials BLR',
          'price': 55,
          'effectiveUnitPrice': 55,
          'mrp': 65,
          'quantity': 2,
          'maxStock': 10,
          'totalPrice': 110,
        },
        {
          'productId': 'p1',
          'variantId': 'v2',
          'variantName': 'White 5kg',
          'name': 'Birla White (White 5kg)',
          'slug': 'birla-white',
          'vendorId': 'vnd-a',
          'vendorName': 'Supreme Materials BLR',
          'price': 240,
          'effectiveUnitPrice': 240,
          'mrp': 270,
          'quantity': 1,
          'maxStock': 5,
          'totalPrice': 240,
        },
        {
          'productId': 'p2',
          'name': 'JSW Steel TMT',
          'slug': 'jsw-steel',
          'vendorId': 'vnd-b',
          'vendorName': 'Metro Steel Hub',
          'price': 600,
          'effectiveUnitPrice': 600,
          'mrp': 640,
          'quantity': 1,
          'maxStock': 4,
          'totalPrice': 600,
        },
      ],
      'summary': {
        'subtotal': 950,
        'itemDiscount': 0,
        'discountedSubtotal': 950,
        'deliveryFee': null,
        'gstTotal': 145,
        'estimatedTotal': 950,
        'itemCount': 4,
        'deliveryFeeStatus': 'CALCULATED_AT_CHECKOUT',
      },
    });

    expect(snapshot.items.length, 3);
    expect(snapshot.vendorGroups.length, 2);
    expect(snapshot.vendorGroups[0].vendorName, 'Supreme Materials BLR');
    expect(snapshot.vendorGroups[0].vendorSubtotal, 350);
    expect(snapshot.vendorGroups[1].vendorName, 'Metro Steel Hub');
    expect(snapshot.vendorGroups[1].vendorSubtotal, 600);
    expect(snapshot.summary.isDeliveryCalculatedAtCheckout, isTrue);
    expect(snapshot.summary.deliveryFee, isNull);

    // Suspended / unapproved products are rejected defensively in WishlistProductModel
    final parsed = WishlistProductModel.parseList([
      {
        'id': 'w1',
        'name': 'Visible Item',
        'slug': 'vis',
        'price': 100,
        'approvalStatus': 'APPROVED'
      },
      {
        'id': 'w2',
        'name': 'Suspended',
        'slug': 'susp',
        'price': 100,
        'isSuspended': true
      },
      {
        'id': 'w3',
        'name': 'Pending',
        'slug': 'pend',
        'price': 100,
        'approvalStatus': 'PENDING'
      },
    ]);
    expect(parsed.length, 1);
    expect(parsed.first.id, 'w1');
  });

  test(
      'CartNotifier & WishlistNotifier enforce no-false-optimism, concurrency lock, merge & isolation',
      () async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final store = _FakeBackendStore();
    store.customerCarts['cust-A'] = {
      'p-paint-1::': const CartItemEntity(
        productId: 'p-paint-1',
        name: 'Birla Opus Exterior Primer',
        slug: 'birla-opus-primer',
        vendorId: 'vnd-a',
        vendorName: 'Supreme Materials BLR',
        price: 395,
        effectiveUnitPrice: 395,
        mrp: 480,
        quantity: 1,
        maxStock: 12,
        totalPrice: 395,
      ),
    };
    store.customerWishlists['cust-B'] = ['p-steel-1'];

    final cartRepo = _StatefulCartRepo(store, cache);
    final wlRepo = _StatefulWishlistRepo(store, cartRepo);
    final authNotifier = _TestAuthNotifier(
      const AuthFoundationState(status: AuthStatus.unauthenticated),
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authFoundationProvider.overrideWith(() => authNotifier),
        cartRepositoryProvider.overrideWithValue(cartRepo),
        wishlistRepositoryProvider.overrideWithValue(wlRepo),
      ],
    );
    addTearDown(container.dispose);

    // Start as guest & add item
    await container.read(cartProvider.notifier).loadCart();
    final guestRes = await container.read(cartProvider.notifier).addItem(
          const CartAddRequest(
            productId: 'p-cem-1',
            quantity: 2,
            name: 'UltraTech OPC 53 Bag',
            slug: 'ultratech-opc-53',
            price: 410,
            mrp: 450,
            maxStock: 10,
            maxOrderQuantity: 8,
            vendorId: 'vnd-a',
            vendorName: 'Supreme Materials BLR',
          ),
        );
    expect(guestRes.success, isTrue);
    expect(container.read(cartBadgeProvider), 2);
    expect(cache.getGuestCartItems().length, 1);

    // Failed merge keeps guest cart intact, retry succeeds & merges with server cart without overwrite
    store.failNextMerge = true;
    authNotifier.simulateLogin(customerId: 'cust-A', name: 'Customer A');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(cache.getGuestCartItems().length, 1);

    await container.read(cartProvider.notifier).retryGuestMerge();
    expect(cache.getGuestCartItems(), isEmpty);
    expect(container.read(cartProvider).items.length, 2);
    expect(container.read(cartBadgeProvider), 3);

    // API failure rollback: no false increment when backend rejects
    store.failNextCartMutation = true;
    final failInc = await container.read(cartProvider.notifier).updateQuantity(
          productId: 'p-cem-1',
          quantity: 4,
        );
    expect(failInc.success, isFalse);
    expect(container.read(cartProvider).quantityFor('p-cem-1'), 2);

    // Concurrent duplicate taps lock cleanly
    store.artificialDelay = const Duration(milliseconds: 40);
    store.addCalls = 0;
    final f1 = container.read(cartProvider.notifier).addItem(
          const CartAddRequest(
            productId: 'p-cem-1',
            quantity: 1,
            name: 'UltraTech OPC 53 Bag',
            slug: 'ultratech-opc-53',
            price: 410,
            maxStock: 10,
            maxOrderQuantity: 8,
          ),
        );
    final f2 = container.read(cartProvider.notifier).addItem(
          const CartAddRequest(
            productId: 'p-cem-1',
            quantity: 1,
            name: 'UltraTech OPC 53 Bag',
            slug: 'ultratech-opc-53',
            price: 410,
            maxStock: 10,
            maxOrderQuantity: 8,
          ),
        );
    final results = await Future.wait([f1, f2]);
    store.artificialDelay = Duration.zero;
    expect(store.addCalls, 1);
    expect(results.where((r) => r.success).length, 1);

    // Wishlist move-to-cart keeps item if cart fails, then moves atomically on success
    await container.read(wishlistProvider.notifier).toggleWishlist('p-steel-1');
    expect(container.read(wishlistProvider).contains('p-steel-1'), isTrue);

    store.failNextCartMutation = true;
    final moveFail = await container
        .read(wishlistProvider.notifier)
        .moveToCart(productId: 'p-steel-1');
    expect(moveFail.success, isFalse);
    expect(container.read(wishlistProvider).contains('p-steel-1'), isTrue);

    final moveOk = await container
        .read(wishlistProvider.notifier)
        .moveToCart(productId: 'p-steel-1');
    expect(moveOk.success, isTrue);
    expect(container.read(wishlistProvider).contains('p-steel-1'), isFalse);
    expect(container.read(cartProvider).quantityFor('p-steel-1'), 2);

    // Switching account to Customer B isolates Cart & Wishlist cleanly
    store.activeCustomerId = 'cust-B';
    authNotifier.simulateLogin(customerId: 'cust-B', name: 'Customer B');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(cartBadgeProvider), 0);
    expect(container.read(wishlistCountProvider), 1);
    expect(container.read(wishlistProvider).contains('p-steel-1'), isTrue);

    // Logout clears state completely
    authNotifier.simulateLogout();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(cartBadgeProvider), 0);
    expect(container.read(wishlistCountProvider), 0);
  });

  testWidgets(
      'Full UI Flow: Listing -> Card Stepper -> PDP Sync -> Cart Screen (Vendor Groups & 320px/800px) -> Wishlist Move-to-Cart',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final store = _FakeBackendStore();
    store.customerWishlists['cust-A'] = ['p-paint-1'];
    final cartRepo = _StatefulCartRepo(store, cache);
    final wlRepo = _StatefulWishlistRepo(store, cartRepo);
    final authNotifier = _TestAuthNotifier(
      const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-A',
        displayName: 'Arjun',
      ),
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => authNotifier),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          wishlistRepositoryProvider.overrideWithValue(wlRepo),
          homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
          searchRepositoryProvider
              .overrideWithValue(_StubSearchRepo(cache, store)),
          filterRepositoryProvider.overrideWithValue(_StubFilterRepo()),
          productRepositoryProvider.overrideWithValue(_StubProductRepo(store)),
          initialLocationProvider.overrideWithValue('/products'),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Add Cement from SearchResultsScreen card -> switches to Quantity Selector & updates Cart Badge
    final cementCard = find.byKey(const Key('catalog_product_card_p-cem-1'));
    expect(cementCard, findsOneWidget);
    await tester.tap(
      find.descendant(of: cementCard, matching: find.text('ADD TO CART')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
          of: cementCard, matching: find.byType(CartQuantitySelector)),
      findsOneWidget,
    );
    expect(find.text('1'), findsWidgets);

    // Increment on listing card -> quantity 2
    await tester.tap(
      find.descendant(of: cementCard, matching: find.byIcon(Icons.add_rounded)),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsWidgets);

    // Open PDP for Cement -> sticky bottom bar shares live quantity 2
    await tester.tap(find.text('UltraTech OPC 53 Bag'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pdp_quantity_selector')), findsOneWidget);
    expect(find.byKey(const Key('pdp_view_cart_button')), findsOneWidget);

    // Navigate back & add JSW Steel (second vendor) then open CartScreen
    await tester.tap(find.byKey(const Key('pdp_back_button')));
    await tester.pumpAndSettle();

    final steelCard = find.byKey(const Key('catalog_product_card_p-steel-1'));
    await tester.tap(
      find.descendant(of: steelCard, matching: find.text('ADD TO CART')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('results_cart_shortcut_button')));
    await tester.pumpAndSettle();

    // Verify CartScreen multi-vendor grouping & checkout delivery wording
    expect(find.byKey(const Key('cart_screen_root')), findsOneWidget);
    expect(find.text('My Cart'), findsOneWidget);
    expect(find.byKey(const Key('cart_vendor_group_vnd-a')), findsOneWidget);
    expect(find.byKey(const Key('cart_vendor_group_vnd-b')), findsOneWidget);
    expect(find.text('Supreme Materials BLR'), findsOneWidget);
    expect(find.text('Metro Steel Hub'), findsOneWidget);
    expect(find.text('Calculated at checkout'), findsOneWidget);

    // Check narrow small-screen 320px responsiveness on CartScreen
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Check tablet 800px two-column layout
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cart_price_summary_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Clear Cart confirmation dialog
    await tester.tap(find.byKey(const Key('cart_clear_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear Cart'));
    await tester.pumpAndSettle();
    expect(find.text('Your Cart is Empty'), findsOneWidget);

    // Open Wishlist tab & Move saved item to Cart
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('cart_screen_root'))),
    );
    container.read(appRouterProvider).go('/wishlist');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('wishlist_screen_root')), findsOneWidget);
    expect(find.text('My Wishlist'), findsOneWidget);
    expect(find.text('Birla Opus Exterior Primer'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wishlist_move_to_cart_p-paint-1')));
    await tester.pumpAndSettle();
    expect(find.text('Your Wishlist is Empty'), findsOneWidget);
    expect(container.read(cartBadgeProvider), 1);

    await tester.binding.setSurfaceSize(null);
  });
}
