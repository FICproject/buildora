import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/cart/data/models/cart_models.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/products/data/datasources/product_remote_datasource.dart';
import 'package:customer_app/features/products/data/models/product_models.dart';
import 'package:customer_app/features/products/data/repositories/product_repository_impl.dart';
import 'package:customer_app/features/products/domain/entities/product_entities.dart';
import 'package:customer_app/features/products/domain/repositories/product_repository.dart';
import 'package:customer_app/features/products/presentation/providers/product_providers.dart';
import 'package:customer_app/features/products/presentation/screens/product_details_screen.dart';
import 'package:customer_app/features/products/presentation/widgets/product_image_gallery.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubCartRepo implements CartRepository {
  final LocalCacheService cache;
  _StubCartRepo(this.cache);

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    final qty = quantity ?? 1;
    final unitPrice = expectedUnitPrice ?? 1240;
    final item = CartItemEntity(
      productId: productId,
      variantId: variantId,
      name: 'Birla White Cement',
      slug: 'birla-white-cement',
      unit: '50 Kg',
      quantity: qty,
      price: unitPrice,
      effectiveUnitPrice: unitPrice,
      totalPrice: unitPrice * qty,
      mrp: 1350,
      inStock: true,
      isAvailable: true,
    );
    return CartSnapshot(
      items: [item],
      summary: CartSummaryModel.computeFallbackSummary([item]),
    );
  }

  @override
  Future<CartSnapshot> clearServerCart() async => const CartSnapshot();

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      const CartSnapshot();

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      const CartSnapshot();

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      const CartSnapshot();

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}

  @override
  Future<void> clearLocalGuestCart() async {}

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      const CartSnapshot();

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async {
    return CartSnapshot(
      items: guestItems,
      summary: CartSummaryModel.computeFallbackSummary(guestItems),
      isGuest: true,
    );
  }
}

class _Phase7AuthedNotifier extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-pdp-1',
        displayName: 'Builder User',
      );
}

class _MemStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => null;
  @override
  Future<String?> getRefreshToken() async => null;
  @override
  Future<String?> getUserJson() async => null;
  @override
  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {}
  @override
  Future<void> saveAccessToken(String token) async {}
  @override
  Future<void> clearSession() async {}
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

class _StubFilterRepo implements FilterRepository {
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
        totalMatchingProducts: 2,
        fetchedAt: DateTime.now(),
      );
  @override
  void clearCache() {}
}

class _StubSearchRepo implements SearchRepository {
  final LocalCacheService cache;
  _StubSearchRepo(this.cache);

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
  }) async =>
      const PaginatedProductsResult(
        items: [
          CatalogProductItem(
            id: 'prod-cem-3',
            name: 'Birla White Cement',
            slug: 'birla-white-cement',
            brand: 'Birla White',
            price: 1240,
            mrp: 1350,
            discount: 8,
            rating: 4.9,
            unit: 'Bag',
            availableStock: 500,
            inStock: true,
            isAsap60: true,
            childCategorySlug: 'cement',
            childCategoryName: 'Cement',
          ),
        ],
        total: 1,
        page: 1,
        limit: 12,
        totalPages: 1,
      );

  @override
  List<String> loadRecentSearches() => cache.getSearchHistory();
  @override
  Future<void> saveRecentSearch(String term) => cache.addSearchTerm(term);
  @override
  Future<void> removeRecentSearch(String term) => cache.removeSearchTerm(term);
  @override
  Future<void> clearRecentSearches() => cache.clearSearchHistory();
}

Map<String, dynamic> _sampleFullProductJson({
  bool includeFaqs = true,
  bool includeHighlights = true,
  bool outOfStockVariant = false,
  String imageScheme = 'https',
}) {
  return <String, dynamic>{
    'id': 'prod-cem-3',
    'name': 'Birla White Cement Architectural Portland Finish',
    'slug': 'birla-white-cement',
    'sku': 'CEM-BIR-WHT-50KG',
    'brand': 'Birla White',
    'brandSlug': 'birla-white',
    'childCategoryId': 'cat-1',
    'childCategorySlug': 'cement',
    'childCategoryName': 'Cement',
    'productTypeName': 'Cement & Civil Works',
    'primaryImageId': 'img-2',
    'imageItems': [
      {
        'id': 'img-1',
        'url': '$imageScheme://example.com/1.jpg',
        'isPrimary': false
      },
      {
        'id': 'img-2',
        'url': '$imageScheme://example.com/2.jpg',
        'isPrimary': true
      },
      {
        'id': 'img-3',
        'url': '$imageScheme://example.com/3.jpg',
        'isPrimary': false
      },
    ],
    'price': 1240,
    'mrp': 1350,
    'gstRate': 28,
    'unit': '50 Kg Bag',
    'packSize': '50 Kg',
    'rating': 4.9,
    'reviewCount': 312,
    'inStock': true,
    'availableStock': 500,
    'deliverySpeedAvailable': ['ASAP_60', 'STANDARD'],
    'shortDescription':
        'High whiteness portland cement for terrazzo & plaster.',
    'descriptionHtml':
        '<script>alert("xss")</script><h2>Key Engineering Notes</h2><p>Exceeds <strong>IS 8042</strong> whiteness standards.</p><ul><li>Superior finish</li><li>Low alkali formula</li></ul>',
    'highlights': includeHighlights
        ? ['Ultra-bright >89% Hunter whiteness', 'Crack-free smooth curing']
        : [],
    'applications': ['Terrazzo Flooring', 'Tile Grouting'],
    'specifications': {
      'Grade': 'White 53 Grade',
      'Whiteness': '> 89%',
      'EmptyAttr': '',
    },
    'categoryAttributes': {
      'packSize': ['50 Kg', '5 Kg'],
    },
    'faqs': includeFaqs
        ? [
            {
              'id': 'f1',
              'question': 'Can this be used for exterior waterproof putty?',
              'answer': 'Yes, suitable for both interior and exterior priming.',
            },
          ]
        : [],
    'returnExchangePolicy': {
      'policyType': 'RETURN_AND_EXCHANGE',
      'returnWindowDays': 7,
      'exchangeWindowDays': 7,
      'returnEligibilityConditions': 'Unopened bags with intact batch seal.',
      'acceptedReasons': ['Damaged Packaging', 'Wrong Item Delivered'],
      'productConditionRequirements': 'Moisture-free original condition',
      'packagingRequirements': 'Original manufacturer stitched bag',
    },
    'vendorId': 'vnd-apex-01',
    'vendorName': 'Supreme Materials BLR',
    'vendorCity': 'Bengaluru',
    'vendorVerified': true,
    'attributes': [
      {
        'id': 'attr-pack',
        'name': 'Pack Size',
        'uiType': 'cards',
        'options': ['50 Kg', '5 Kg', '1 Kg'],
      },
    ],
    'variants': [
      {
        'id': 'v-50kg',
        'sku': 'CEM-50',
        'name': '50 Kg',
        'attributes': {'Pack Size': '50 Kg'},
        'price': 1240,
        'mrp': 1350,
        'stock': 500,
        'inStock': true,
        'image': '$imageScheme://example.com/2.jpg',
      },
      {
        'id': 'v-5kg',
        'sku': 'CEM-5',
        'name': '5 Kg',
        'attributes': {'Pack Size': '5 Kg'},
        'price': 140,
        'mrp': 160,
        'stock': outOfStockVariant ? 0 : 120,
        'inStock': !outOfStockVariant,
        'image': '$imageScheme://example.com/3.jpg',
      },
      {
        'id': 'v-1kg',
        'sku': 'CEM-1',
        'name': '1 Kg',
        'attributes': {'Pack Size': '1 Kg'},
        'price': 40,
        'mrp': 40,
        'stock': 0,
        'inStock': true,
        'isAvailable': false,
      },
    ],
    'isActive': true,
    'approvalStatus': 'APPROVED',
  };
}

class _FakeProductRepo implements ProductRepository {
  bool failRelated = false;
  bool omitOptionalSections = false;
  bool failDetail = false;
  int detailLoads = 0;

  @override
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    detailLoads++;
    if (failDetail) {
      failDetail = false;
      throw Exception('Network error');
    }
    if (idOrSlug == 'unpublished-item') {
      throw const ProductUnavailableException(slugOrId: 'unpublished-item');
    }
    if (idOrSlug == 'ultratech-opc-53') {
      return ProductDetailModel.tryFromJson({
        'id': 'prod-ut-1',
        'slug': 'ultratech-opc-53',
        'name': 'UltraTech OPC 53 Bag',
        'price': 410,
        'mrp': 450,
        'inStock': true,
        'availableStock': 80,
      })!;
    }
    return ProductDetailModel.tryFromJson(
      _sampleFullProductJson(
        includeFaqs: !omitOptionalSections,
        includeHighlights: !omitOptionalSections,
        imageScheme: 'mock',
      ),
    )!;
  }

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async {
    if (failRelated) throw Exception('Related API unavailable');
    return const [
      CatalogProductItem(
        id: 'prod-ut-1',
        name: 'UltraTech OPC 53 Bag',
        slug: 'ultratech-opc-53',
        brand: 'UltraTech Cement',
        price: 410,
        mrp: 450,
        discount: 9,
        rating: 4.8,
        unit: '50 Kg Bag',
        availableStock: 80,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
      ),
    ];
  }

  @override
  void clearCache() {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test(
      'ProductDetailModel enforces visibility, primary image order, HTML sanitization & deduplicated specs',
      () {
    expect(
      ProductDetailModel.tryFromJson(
          {'id': '1', 'name': 'X', 'isActive': false}),
      isNull,
    );
    expect(
      ProductDetailModel.tryFromJson(
          {'id': '2', 'name': 'Y', 'approvalStatus': 'REJECTED'}),
      isNull,
    );

    final prod = ProductDetailModel.tryFromJson(_sampleFullProductJson())!;
    // Primary image img-2 comes first cleanly
    expect(prod.imageUrls, [
      'https://example.com/2.jpg',
      'https://example.com/1.jpg',
      'https://example.com/3.jpg',
    ]);
    // Script tag stripped by sanitizer while safe semantic HTML retained
    expect(prod.descriptionHtml.contains('<script>'), isFalse);
    expect(prod.descriptionHtml.contains('<strong>IS 8042</strong>'), isTrue);
    // Empty attributes skipped & duplicates omitted
    expect(prod.specifications.any((s) => s.label == 'EmptyAttr'), isFalse);
    expect(
      prod.specifications.where((s) => s.label == 'Grade').first.value,
      'White 53 Grade',
    );
    expect(prod.returnExchangePolicy?.returnWindowDays, 7);
    expect(
      prod.returnExchangePolicy?.platformMandatoryNote,
      contains('Mandatory BUILDORA Platform Protection'),
    );
  });

  test(
      'ProductRepositoryImpl caches product details, coalesces concurrent reads & maps 404 cleanly',
      () async {
    final api = BuildoraApiClient(
      config: AppConfig.fromEnvironment(),
      secureStorage: _MemStorage(),
    );
    final adapter = DioAdapter(dio: api.dio);
    var calls = 0;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          if (o.path.startsWith('/products/')) calls++;
          h.next(o);
        },
      ),
    );
    adapter.onGet(
      '/products/birla-white-cement',
      (s) => s.reply(200, {'success': true, 'data': _sampleFullProductJson()}),
    );
    adapter.onGet(
      '/products/missing-sku',
      (s) => s.reply(404, {'message': 'Product not found'}),
    );

    final repo = ProductRepositoryImpl(
      remoteDataSource: ProductRemoteDataSource(apiClient: api),
    );

    final both = await Future.wait([
      repo.loadProductDetail('birla-white-cement'),
      repo.loadProductDetail('birla-white-cement'),
    ]);
    expect(calls, 1);
    expect(both[0].variants.length, 3);

    await repo.loadProductDetail('birla-white-cement', forceRefresh: true);
    expect(calls, 2);

    expect(
      () => repo.loadProductDetail('missing-sku'),
      throwsA(isA<ProductUnavailableException>()),
    );
  });

  testWidgets(
      'ProductDetailsScreen renders gallery lightbox, variant price switching, specs, FAQs, policy & sticky bar',
      (tester) async {
    final repo = _FakeProductRepo();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(_Phase7AuthedNotifier.new),
          productRepositoryProvider.overrideWithValue(repo),
          cartRepositoryProvider
              .overrideWithValue(_StubCartRepo(LocalCacheService(prefs))),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProductDetailsScreen(idOrSlug: 'birla-white-cement'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header, pricing, vendor privacy-safe details & GST (ratings, guarantee badges, breadcrumbs, thumbnails removed)
    expect(find.byKey(const Key('pdp_product_name')), findsOneWidget);
    expect(find.byKey(const Key('pdp_thumbnails_list')), findsNothing);
    expect(find.byKey(const Key('pdp_gallery_guarantee_badges')), findsNothing);
    expect(find.text('Brand Certified Fresh Stock'), findsNothing);
    expect(find.text('Instant B2B GST ITC Invoicing'), findsNothing);
    expect(find.text('1/3'), findsNothing);
    expect(find.byKey(const Key('pdp_image_counter')), findsNothing);
    expect(find.byKey(const Key('pdp_zoom_preview_button')), findsNothing);
    expect(find.byKey(const Key('pdp_gallery_dots')), findsOneWidget);
    expect(find.text('₹1,240'), findsWidgets);
    expect(find.text('₹1,350'), findsWidgets);
    expect(find.text('Incl. of 28% GST • Per 50 Kg Bag'), findsOneWidget);
    expect(find.text('4.9'), findsNothing);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    // Duplicate corner Pack Size label is removed (Part 3)
    expect(
      find.descendant(
        of: find.byKey(const Key('pdp_variant_attributes_section')),
        matching: find.text('50 Kg'),
      ),
      findsOneWidget,
    );

    // Swipe horizontally across main gallery image updates dots (1->2->1); NO counter overlay, NO fullscreen zoom viewer
    expect(find.byKey(const Key('pdp_zoom_preview_button')), findsNothing);
    expect(find.byKey(const Key('pdp_image_counter')), findsNothing);
    expect(find.byKey(const Key('pdp_gallery_dots')), findsOneWidget);

    // Wishlist button sits at top-right of product image gallery, NOT inside sticky bottom bar
    expect(
      find.descendant(
        of: find.byKey(const Key('pdp_image_gallery')),
        matching: find.byKey(const Key('pdp_wishlist_hook_button')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pdp_sticky_bottom_bar')),
        matching: find.byKey(const Key('pdp_wishlist_hook_button')),
      ),
      findsNothing,
    );

    await tester.fling(
      find.byKey(const Key('pdp_gallery_pageview')),
      const Offset(-350, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pdp_gallery_dots')), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('pdp_gallery_pageview')),
      const Offset(350, 0),
      800,
    );
    await tester.pumpAndSettle();

    // Tapping gallery image must NOT open a separate fullscreen viewer
    await tester.tap(find.byKey(const Key('pdp_gallery_pageview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pdp_lightbox_close')), findsNothing);

    // Selecting 5 Kg variant updates price dynamically from 1,240 to 140
    await tester.scrollUntilVisible(
      find.byKey(const Key('pdp_card_attr-pack_5 Kg')).hitTestable(),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('pdp_card_attr-pack_5 Kg')));
    await tester.pumpAndSettle();
    expect(find.text('₹140'), findsWidgets);

    // Unavailable 1 Kg option is disabled cleanly
    await tester.scrollUntilVisible(
      find.byKey(const Key('pdp_card_attr-pack_1 Kg')).hitTestable(),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('pdp_card_attr-pack_1 Kg')));
    await tester.pumpAndSettle();
    expect(find.text('₹140'), findsWidgets);

    // Delivery & Availability section sits below selectable attributes (Part 4)
    await tester.scrollUntilVisible(
      find.text('Sold & dispatched by Supreme Materials BLR (Bengaluru)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sold & dispatched by Supreme Materials BLR (Bengaluru)'),
        findsOneWidget);

    // Go to My Orders shortcut is removed from Return & Exchange Policy (Part 1)
    expect(find.byKey(const Key('pdp_policy_orders_link')), findsNothing);
    expect(find.textContaining('Go to My Orders'), findsNothing);

    // Scroll through Highlights -> Description -> Specifications -> FAQs
    await tester.scrollUntilVisible(
      find.text('Ultra-bright >89% Hunter whiteness'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ultra-bright >89% Hunter whiteness'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Key Engineering Notes'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Key Engineering Notes'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('White 53 Grade'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('White 53 Grade'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('pdp_faqs_section')),
      180,
      scrollable: find.byType(Scrollable).first,
    );

    // Expand FAQ accordion
    await tester.tap(find.byKey(const Key('pdp_faq_f1')));
    await tester.pumpAndSettle();
    expect(
      find.text('Yes, suitable for both interior and exterior priming.'),
      findsOneWidget,
    );

    // Scroll to return policy & related products
    await tester.scrollUntilVisible(
      find.byKey(const Key('pdp_related_products_section')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Return Window: 7 Days'), findsOneWidget);
    expect(find.text('UltraTech OPC 53 Bag'), findsOneWidget);

    // Sticky bottom bar displays active price + adds selected variant to Cart
    await tester.tap(find.byKey(const Key('pdp_add_to_cart_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('added to cart'), findsOneWidget);
    expect(find.byKey(const Key('pdp_quantity_selector')), findsOneWidget);
    expect(find.byKey(const Key('pdp_view_cart_button')), findsOneWidget);
  });

  testWidgets(
      'Full Navigation Flow: /products -> PDP -> Related Product -> Back preserves SearchResults & handles unavailable/missing sections',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final productRepo = _FakeProductRepo()..failRelated = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
          searchRepositoryProvider
              .overrideWithValue(_StubSearchRepo(LocalCacheService(prefs))),
          filterRepositoryProvider.overrideWithValue(_StubFilterRepo()),
          productRepositoryProvider.overrideWithValue(productRepo),
          initialLocationProvider
              .overrideWithValue('/products?category=cement&name=Cement'),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap product card in listing -> opens live PDP
    await tester.tap(find.byKey(const Key('catalog_product_card_prod-cem-3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product_details_screen_birla-white-cement')),
        findsOneWidget);

    // Scroll to related card and clear the sticky bottom bar before tapping
    await tester.scrollUntilVisible(
      find.byKey(const Key('pdp_related_card_prod-ut-1')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pdp_related_card_prod-ut-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product_details_screen_ultratech-opc-53')),
        findsOneWidget);

    // Pop back -> returns to Birla PDP -> pop back -> returns to Cement listing intact
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product_details_screen_birla-white-cement')),
        findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search_results_screen_root')), findsOneWidget);

    // Responsive check on ProductDetailsScreen at 320x640 & 800x1200 + empty FAQs/Highlights hidden
    productRepo.omitOptionalSections = true;
    for (final size in [const Size(320, 640), const Size(800, 1200)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            productRepositoryProvider.overrideWithValue(productRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductDetailsScreen(idOrSlug: 'birla-white-cement'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pdp_highlights_section')), findsNothing);
      expect(find.byKey(const Key('pdp_faqs_section')), findsNothing);
      expect(tester.takeException(), isNull);
    }

    // Unpublished / 404 product shows friendly unavailable state + Browse Catalogue CTA
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
          productRepositoryProvider.overrideWithValue(productRepo),
          initialLocationProvider
              .overrideWithValue('/products/unpublished-item'),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Product Unavailable'), findsOneWidget);
    expect(find.text('Browse Catalogue'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  test(
      'ProductDetailModel reconciles packSize vs conflicting Packaging/Size while preserving dimensional sizes',
      () {
    final normalized = ProductDetailModel.tryFromJson(<String, dynamic>{
      'id': 'prod-cement-25',
      'name': 'UltraTech Weather Plus 25kg',
      'price': 360,
      'mrp': 400,
      'packSize': '25 Kg',
      'unit': '50 Kg Bag',
      'specifications': <String, dynamic>{
        'Pack Size': '25 Kg',
        'Packaging': '50 Kg Bag',
        'Size': '50 Kg Bag',
      },
      'categoryAttributes': <String, dynamic>{
        'packSize': '25 Kg',
      },
    });
    expect(normalized, isNotNull);
    expect(normalized!.packSize, '25 Kg');
    expect(normalized.unit, '25 Kg');
    expect(
      normalized.specifications
          .firstWhere((s) => s.label == 'Size / Pack Size')
          .value,
      '25 Kg',
    );
    expect(
      normalized.specifications
          .firstWhere((s) => s.label == 'Packaging')
          .value,
      '25 Kg',
    );
    expect(
      normalized.specifications.firstWhere((s) => s.label == 'Size').value,
      '25 Kg',
    );

    final tileProduct = ProductDetailModel.tryFromJson(<String, dynamic>{
      'id': 'prod-tile-box',
      'name': 'Kajaria Double Charge GVT',
      'price': 65,
      'packSize': '4 Tiles / Box',
      'unit': '4 Tiles / Box',
      'specifications': <String, dynamic>{
        'Size': '600 mm x 600 mm',
      },
      'categoryAttributes': <String, dynamic>{
        'size': '600 mm x 600 mm',
      },
    });
    expect(tileProduct, isNotNull);
    expect(
      tileProduct!.specifications.firstWhere((s) => s.label == 'Size').value,
      '600 mm x 600 mm',
    );
  });

  testWidgets(
      'ProductImageGallery hides dots for 1 image, supports multi-image swipe without fullscreen icon/counter & graceful empty fallback',
      (tester) async {
    var active = 0;

    // 1. Single-image product: no thumbnail strip, no counter, no fullscreen button, no dots
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProductImageGallery(
            imageUrls: const ['https://example.com/only.jpg'],
            activeIndex: 0,
            discountPercent: 0,
            productName: 'Single Image SKU',
            showWishlistButton: true,
            onIndexChanged: (i) => active = i,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('pdp_gallery_dots')), findsNothing);
    expect(find.byKey(const Key('pdp_image_counter')), findsNothing);
    expect(find.byKey(const Key('pdp_thumbnails_list')), findsNothing);
    expect(find.byKey(const Key('pdp_zoom_preview_button')), findsNothing);
    expect(find.byKey(const Key('pdp_wishlist_hook_button')), findsOneWidget);

    // 2. Multi-image product: dots below image, NO 1/2 counter, NO fullscreen icon, swipe changes index cleanly
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (ctx, setState) => ProductImageGallery(
              imageUrls: const [
                'https://example.com/one.jpg',
                'not-a-valid-url',
              ],
              activeIndex: active,
              discountPercent: 15,
              productName: 'Two Image SKU',
              onIndexChanged: (i) => setState(() => active = i),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('pdp_gallery_dots')), findsOneWidget);
    expect(find.byKey(const Key('pdp_image_counter')), findsNothing);
    expect(find.text('1/2'), findsNothing);
    expect(find.text('15% OFF'), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('pdp_gallery_pageview')),
      const Offset(-350, 0),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(active, 1);
    expect(find.text('2/2'), findsNothing);
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);

    // 3. Empty image list: graceful empty fallback
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProductImageGallery(
            imageUrls: const [],
            activeIndex: 0,
            discountPercent: 0,
            productName: 'No Image SKU',
            onIndexChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('No product image available'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
