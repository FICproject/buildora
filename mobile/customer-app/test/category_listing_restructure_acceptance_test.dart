import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/category_detail_screen.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/products/domain/entities/product_entities.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemCartRepo implements CartRepository {
  CartSnapshot _snap = const CartSnapshot();
  final List<CartAddRequest> adds = [];

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    final qty = quantity ?? 1;
    final price = expectedUnitPrice ?? 950;
    final item = CartItemEntity(
      productId: productId,
      variantId: variantId,
      name: 'Product $productId',
      slug: productId,
      price: price,
      effectiveUnitPrice: price,
      quantity: qty,
      totalPrice: price * qty,
    );
    _snap = CartSnapshot(
      items: [item],
      summary: CartPriceSummary(subtotal: price * qty, estimatedTotal: price * qty),
    );
    return _snap;
  }

  @override
  Future<void> clearLocalGuestCart() async => _snap = const CartSnapshot();

  @override
  Future<CartSnapshot> clearServerCart() async => const CartSnapshot();

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      _snap;

  @override
  List<CartItemEntity> loadLocalGuestCart() => _snap.items;

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      _snap;

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      _snap;

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {
    double subtotal = 0;
    for (final item in items) {
      subtotal += item.effectiveUnitPrice * item.quantity;
    }
    _snap = CartSnapshot(
      items: items,
      summary: CartPriceSummary(subtotal: subtotal, estimatedTotal: subtotal),
    );
  }

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      _snap;

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async {
    await saveLocalGuestCart(guestItems);
    return _snap;
  }
}

class _MemWishlistRepo implements WishlistRepository {
  final Set<String> ids = {};

  List<WishlistProductItem> _items() => ids
      .map(
        (id) => WishlistProductItem(
          id: id,
          name: 'Product $id',
          slug: id,
          price: 100,
        ),
      )
      .toList();

  @override
  Future<List<WishlistProductItem>> fetchWishlist({
    CancelToken? cancelToken,
  }) async =>
      _items();

  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async {
    ids.add(productId);
    return _items();
  }

  @override
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async {
    ids.remove(productId);
    return _items();
  }

  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async {
    ids.remove(productId);
    return WishlistMoveToCartResult(
      wishlist: _items(),
      cart: const CartSnapshot(),
    );
  }
}

TaxonomyHierarchySnapshot _buildElectricalAndMultiMainTaxonomy() {
  const wiresChild = ChildCategoryNode(
    id: 'cat-wires',
    name: 'Wires, MCB & Distribution Boards',
    slug: 'wires-mcb-distribution',
    description: 'FRLS wires, MCBs & distribution boards.',
    sortOrder: 1,
    productCount: 4,
    mainCategoryId: 'mc-elec',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
    productTypes: [
      ProductTypeNode(
        id: 'pt-wires',
        name: 'House Wires',
        slug: 'house-wires',
        childCategoryId: 'cat-wires',
        categorySlug: 'wires-mcb-distribution',
        sortOrder: 1,
        productCount: 2,
        isActive: true,
      ),
    ],
  );
  const switchesChild = ChildCategoryNode(
    id: 'cat-switches',
    name: 'Switches & Sockets',
    slug: 'switches-sockets',
    sortOrder: 2,
    productCount: 2,
    mainCategoryId: 'mc-elec',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );
  const conduitsChild = ChildCategoryNode(
    id: 'cat-conduits',
    name: 'Electrical Conduits',
    slug: 'electrical-conduits',
    sortOrder: 3,
    productCount: 1,
    mainCategoryId: 'mc-elec',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );
  const lightingChild = ChildCategoryNode(
    id: 'cat-lighting',
    name: 'Lighting',
    slug: 'lighting',
    sortOrder: 4,
    productCount: 2,
    mainCategoryId: 'mc-elec',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );

  const cementChild = ChildCategoryNode(
    id: 'cat-cem',
    name: 'Cement & Concrete',
    slug: 'cement-concrete',
    description: 'OPC, PPC and White architectural cement.',
    sortOrder: 1,
    productCount: 2,
    mainCategoryId: 'mc-civil',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
  );
  const tilesChild = ChildCategoryNode(
    id: 'cat-tiles',
    name: 'Tiles & Adhesives',
    slug: 'tiles-adhesives',
    sortOrder: 2,
    productCount: 1,
    mainCategoryId: 'mc-civil',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
  );

  const pipesChild = ChildCategoryNode(
    id: 'cat-pipes',
    name: 'Pipes & Fittings',
    slug: 'pipes-fittings',
    sortOrder: 1,
    productCount: 1,
    mainCategoryId: 'mc-plumbing',
    mainCategorySlug: 'plumbing-sanitary',
    mainCategoryName: 'Plumbing, Sanitary & Bath',
    isActive: true,
  );

  const elecMain = MainCategoryNode(
    id: 'mc-elec',
    name: 'Electrical',
    slug: 'electrical',
    description:
        'Wires, MCB & distribution boards, switches & sockets, electrical conduits and architectural lighting.',
    sortOrder: 1,
    productCount: 9,
    showInNavigation: true,
    isActive: true,
    childCategories: [
      wiresChild,
      switchesChild,
      conduitsChild,
      lightingChild,
    ],
  );
  const civilMain = MainCategoryNode(
    id: 'mc-civil',
    name: 'Civil & Interiors',
    slug: 'civil-interiors',
    description: 'Structural cement, tiles and adhesives.',
    sortOrder: 2,
    productCount: 3,
    showInNavigation: true,
    isActive: true,
    childCategories: [cementChild, tilesChild],
  );
  const plumbingMain = MainCategoryNode(
    id: 'mc-plumbing',
    name: 'Plumbing, Sanitary & Bath',
    slug: 'plumbing-sanitary',
    description: 'CPVC, UPVC pipes and bathware fittings.',
    sortOrder: 3,
    productCount: 1,
    showInNavigation: true,
    isActive: true,
    childCategories: [pipesChild],
  );

  return TaxonomyHierarchySnapshot(
    mainCategories: const [elecMain, civilMain, plumbingMain],
    childCategories: const [
      wiresChild,
      switchesChild,
      conduitsChild,
      lightingChild,
      cementChild,
      tilesChild,
      pipesChild,
    ],
    productTypes: wiresChild.productTypes,
    fetchedAt: DateTime(2026, 12, 8),
  );
}

class _AcceptanceCategoriesRepo implements CategoriesRepository {
  final TaxonomyHierarchySnapshot snapshot =
      _buildElectricalAndMultiMainTaxonomy();

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      snapshot;

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final norm = slugOrId.trim().toLowerCase();
    final main = snapshot.findMainByIdOrSlug(norm);
    if (main != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: main,
        childCategories: main.childCategories,
        fetchedAt: DateTime(2026, 12, 8),
      );
    }
    final child = snapshot.findChildByIdOrSlug(norm);
    if (child != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.child,
        mainCategory: snapshot.findMainByIdOrSlug(child.mainCategorySlug),
        childCategory: child,
        productTypes: child.productTypes,
        fetchedAt: DateTime(2026, 12, 8),
      );
    }
    throw CategoryUnavailableException(slugOrId: slugOrId);
  }

  @override
  void clearCache() {}
}

class _ProductRow {
  final String mainSlug;
  final String childSlug;
  final CatalogProductItem item;
  const _ProductRow({
    required this.mainSlug,
    required this.childSlug,
    required this.item,
  });
}

class _AcceptanceSearchRepo implements SearchRepository {
  final List<ActiveCatalogFilters> capturedRequests = [];

  static final List<_ProductRow> _rows = [
    const _ProductRow(
      mainSlug: 'electrical',
      childSlug: 'wires-mcb-distribution',
      item: CatalogProductItem(
        id: 'el-1',
        name: 'electrical wires and cables Heavy Duty FRLS Copper',
        slug: 'electrical-wires-and-cables',
        sku: 'EL-90M-01',
        brand: 'fiber',
        imageUrls: ['https://example.com/wire1.png', 'https://example.com/wire2.png'],
        price: 950,
        mrp: 1200,
        discount: 21,
        unit: '90m Coil',
        availableStock: 40,
        inStock: true,
        isAsap60: true,
        rating: 4.8,
        reviewCount: 54,
        specSubtitle: 'IS 694 Flame Retardant',
        bulkPricing: [
          BulkPricingTier(minQuantity: 10, discountPercentage: 11, unitPrice: 846),
        ],
        childCategorySlug: 'wires-mcb-distribution',
        childCategoryName: 'Wires, MCB & Distribution Boards',
      ),
    ),
    const _ProductRow(
      mainSlug: 'electrical',
      childSlug: 'wires-mcb-distribution',
      item: CatalogProductItem(
        id: 'el-2',
        name: 'Finolex RG-6 CCS Axial Cable Coil',
        slug: 'finolex-rg6-coil',
        sku: 'EL-RG6-02',
        brand: 'Finolex',
        imageUrls: ['https://example.com/finolex1.png', 'https://example.com/finolex2.png'],
        price: 1355,
        mrp: 2077,
        discount: 35,
        unit: '100m',
        availableStock: 25,
        inStock: true,
        isAsap60: true,
        specSubtitle: 'IS 694 Coaxial',
        bulkPricing: [
          BulkPricingTier(minQuantity: 5, discountPercentage: 8, unitPrice: 1247),
        ],
        childCategorySlug: 'wires-mcb-distribution',
        childCategoryName: 'Wires, MCB & Distribution Boards',
      ),
    ),
    const _ProductRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      item: CatalogProductItem(
        id: 'el-3',
        name: 'Legrand Modular 6A One-Way Switch',
        slug: 'legrand-6a-switch',
        sku: 'SW-LEG-06',
        brand: 'Legrand',
        price: 145,
        mrp: 145,
        discount: 0,
        unit: 'Piece',
        availableStock: 100,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    const _ProductRow(
      mainSlug: 'electrical',
      childSlug: 'lighting',
      item: CatalogProductItem(
        id: 'el-4',
        name: 'Philips 20W LED Architectural Batten Light',
        slug: 'philips-led-batten',
        sku: 'LT-PH-20W',
        brand: 'Philips',
        price: 380,
        mrp: 450,
        discount: 16,
        unit: 'Unit',
        availableStock: 60,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'lighting',
        childCategoryName: 'Lighting',
      ),
    ),
    const _ProductRow(
      mainSlug: 'civil-interiors',
      childSlug: 'cement-concrete',
      item: CatalogProductItem(
        id: 'cv-1',
        name: 'UltraTech Super Cement PPC Grade High Strength',
        slug: 'ultratech-super-cement',
        sku: 'CEM-ULT-50',
        brand: 'UltraTech',
        price: 395,
        mrp: 440,
        discount: 10,
        unit: '50 Kg Bag',
        availableStock: 250,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'cement-concrete',
        childCategoryName: 'Cement & Concrete',
      ),
    ),
    const _ProductRow(
      mainSlug: 'plumbing-sanitary',
      childSlug: 'pipes-fittings',
      item: CatalogProductItem(
        id: 'pl-1',
        name: 'Astral CPVC Pro SDR-11 Pipe',
        slug: 'astral-cpvc-pipe',
        sku: 'PL-AST-11',
        brand: 'Astral',
        price: 320,
        mrp: 320,
        discount: 0,
        unit: '3 Metre Length',
        availableStock: 80,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'pipes-fittings',
        childCategoryName: 'Pipes & Fittings',
      ),
    ),
  ];

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    capturedRequests.add(filters);
    var matches = List<_ProductRow>.from(_rows);
    if (filters.mainCategorySlug != null &&
        filters.mainCategorySlug!.isNotEmpty) {
      matches = matches
          .where((r) => r.mainSlug == filters.mainCategorySlug)
          .toList();
    }
    if (filters.categorySlug != null && filters.categorySlug!.isNotEmpty) {
      matches = matches
          .where((r) => r.childSlug == filters.categorySlug)
          .toList();
    }
    if (filters.selectedBrands.isNotEmpty) {
      matches = matches
          .where((r) => filters.selectedBrands.contains(r.item.brand))
          .toList();
    }
    if (filters.asapOnly) {
      matches = matches.where((r) => r.item.isAsap60).toList();
    }
    final items = matches.map((e) => e.item).toList();
    if (filters.sortBy == CatalogSortOption.priceLowToHigh) {
      items.sort((a, b) => a.price.compareTo(b.price));
    } else if (filters.sortBy == CatalogSortOption.priceHighToLow) {
      items.sort((a, b) => b.price.compareTo(a.price));
    }
    return PaginatedProductsResult(
      items: items,
      total: items.length,
      page: page,
      limit: limit,
      totalPages: 1,
    );
  }

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      SearchSuggestionsBundle(query: query);

  @override
  List<String> loadRecentSearches() => const [];

  @override
  Future<void> saveRecentSearch(String term) async {}

  @override
  Future<void> removeRecentSearch(String term) async {}

  @override
  Future<void> clearRecentSearches() async {}
}

class _AcceptanceFilterRepo implements FilterRepository {
  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    return FilterConfigurationResult(
      hasFilterConfiguration: true,
      filterConfigVersion: 1,
      totalMatchingProducts: 2,
      fetchedAt: DateTime(2026, 12, 8),
      dimensions: const [
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          selectionMode: FilterSelectionMode.multi,
          sortOrder: 1,
          options: [
            FilterOptionItem(value: 'Finolex', label: 'Finolex', count: 1),
            FilterOptionItem(value: 'fiber', label: 'fiber', count: 1),
          ],
        ),
      ],
    );
  }

  @override
  void clearCache() {}
}

Widget _buildHost({
  required SharedPreferences prefs,
  required _AcceptanceCategoriesRepo catRepo,
  required _AcceptanceSearchRepo searchRepo,
  required _AcceptanceFilterRepo filterRepo,
  required _MemCartRepo cartRepo,
  required _MemWishlistRepo wishlistRepo,
  String initialLocation = '/categories/electrical',
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/categories/:slug',
        builder: (_, state) => CategoryDetailScreen(
          slugOrId: state.pathParameters['slug'] ?? 'electrical',
        ),
      ),
      GoRoute(
        path: '/categories/:slug/:childSlug',
        builder: (_, state) => CategoryDetailScreen(
          slugOrId: state.pathParameters['slug'] ?? 'electrical',
          initialChildSlugOrId: state.pathParameters['childSlug'],
        ),
      ),
      GoRoute(
        path: '/products/:slug',
        builder: (context, state) => Scaffold(
          key: Key('mock_pdp_${state.pathParameters['slug']}'),
          appBar: AppBar(title: Text(state.pathParameters['slug'] ?? 'PDP')),
          body: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back to Listing'),
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.cart,
        builder: (_, __) => const Scaffold(body: Text('Cart Screen')),
      ),
      GoRoute(
        path: RouteNames.search,
        builder: (_, __) => const Scaffold(body: Text('Search Screen')),
      ),
      GoRoute(
        path: RouteNames.categories,
        builder: (_, __) => const Scaffold(body: Text('Categories Root')),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      categoriesRepositoryProvider.overrideWithValue(catRepo),
      searchRepositoryProvider.overrideWithValue(searchRepo),
      filterRepositoryProvider.overrideWithValue(filterRepo),
      cartRepositoryProvider.overrideWithValue(cartRepo),
      wishlistRepositoryProvider.overrideWithValue(wishlistRepo),
      authFoundationProvider.overrideWith(_TestAuthNotifier.new),
      appShellProvider.overrideWith(
        () => _TestShellNotifier(
          const AppShellState(
            initialized: true,
            pincode: '560072',
            city: 'Bengaluru',
            freeDeliveryThreshold: 1000,
          ),
        ),
      ),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
    ),
  );
}

class _TestShellNotifier extends AppShellNotifier {
  final AppShellState _initial;
  _TestShellNotifier(this._initial);
  @override
  AppShellState build() => _initial;
}

class _TestAuthNotifier extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-1',
        displayName: 'Buildora Tester',
      );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  late SharedPreferences prefs;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('Part 1-6 Category Listing UI/UX Acceptance', () {
    testWidgets(
      '1-6, 7-12: Product card cleanup, prominent image, zero empty space, two-level Category navigation, switching mains, Add to Cart & Wishlist, Filter & Sort, and PDP back preservation',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final catRepo = _AcceptanceCategoriesRepo();
        final searchRepo = _AcceptanceSearchRepo();
        final filterRepo = _AcceptanceFilterRepo();
        final cartRepo = _MemCartRepo();
        final wishlistRepo = _MemWishlistRepo();

        await tester.pumpWidget(
          _buildHost(
            prefs: prefs,
            catRepo: catRepo,
            searchRepo: searchRepo,
            filterRepo: filterRepo,
            cartRepo: cartRepo,
            wishlistRepo: wishlistRepo,
          ),
        );
        await settle(tester);

        // PART 2 Initial State: "Category" heading + Main Categories ONLY (no child categories shown simultaneously)
        expect(find.byKey(const Key('split_left_category_heading')), findsOneWidget);
        expect(find.text('Category'), findsOneWidget);
        expect(find.byKey(const Key('split_main_cat_electrical')), findsOneWidget);
        expect(find.byKey(const Key('split_main_cat_civil-interiors')), findsOneWidget);
        expect(find.byKey(const Key('split_main_cat_plumbing-sanitary')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_wires-mcb-distribution')), findsNothing);

        // PART 1 & PART 3 Product Card Cleanup Verification
        expect(find.textContaining('Per 90m Coil'), findsNothing);
        expect(find.textContaining('Per 100m'), findsNothing);
        expect(find.textContaining('IS 694'), findsNothing);
        expect(find.textContaining('Bulk price'), findsNothing);
        expect(find.textContaining('Free Delivery on'), findsNothing);
        expect(find.text('(Incl GST)'), findsNothing);
        expect(find.byIcon(Icons.star_rounded), findsNothing);
        expect(find.byIcon(Icons.star), findsNothing);

        // Compact 60 MIN badge & multi-image pager & prominent image size
        final asapBadgeSize = tester.getSize(
          find.byKey(const Key('cat_card_asap_badge_electrical wires and cables Heavy Duty FRLS Copper')),
        );
        expect(asapBadgeSize.height, lessThanOrEqualTo(20));
        expect(asapBadgeSize.width, lessThanOrEqualTo(76));

        final imageStageBox = tester.getSize(
          find.byKey(const Key('cat_card_image_stage_electrical wires and cables Heavy Duty FRLS Copper')),
        );
        expect(imageStageBox.height, greaterThan(imageStageBox.width));
        expect(imageStageBox.height, greaterThanOrEqualTo(135));

        expect(
          find.byKey(const Key('card_image_pager_electrical wires and cables Heavy Duty FRLS Copper')),
          findsOneWidget,
        );

        // Discounted & non-discounted products coexist cleanly with aligned bottom Add-to-Cart row
        expect(find.text('21% OFF'), findsOneWidget);
        expect(find.text('35% OFF'), findsOneWidget);
        expect(find.text('₹1,200'), findsOneWidget);
        expect(find.text('₹145'), findsOneWidget);

        // PART 2 Step 2: Select Electrical -> hides other main categories, shows Electrical heading + ONLY Electrical child categories
        await tester.tap(find.byKey(const Key('split_main_cat_electrical')));
        await settle(tester);
        expect(find.byKey(const Key('split_main_cat_civil-interiors')), findsNothing);
        expect(find.byKey(const Key('split_main_cat_plumbing-sanitary')), findsNothing);
        expect(find.byKey(const Key('split_active_main_header_electrical')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_wires-mcb-distribution')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_switches-sockets')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_electrical-conduits')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_lighting')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_cement-concrete')), findsNothing);

        // PART 2 Step 3: Select "Wires, MCB & Distribution Boards" -> matching products + updated count
        await tester.tap(find.byKey(const Key('cat_nav_child_wires-mcb-distribution')));
        await settle(tester);
        expect(find.text('2 items'), findsOneWidget);
        expect(find.text('electrical wires and cables Heavy Duty FRLS Copper'), findsOneWidget);
        expect(find.text('Finolex RG-6 CCS Axial Cable Coil'), findsOneWidget);
        expect(find.text('Legrand Modular 6A One-Way Switch'), findsNothing);

        // Add to Cart & Wishlist interaction
        final firstCard = find.byKey(const Key('category_product_card_el-1'));
        await tester.tap(find.descendant(of: firstCard, matching: find.text('ADD TO CART')));
        await settle(tester);
        expect(cartRepo.loadLocalGuestCart().length, 1);
        expect(find.descendant(of: firstCard, matching: find.text('1')), findsOneWidget);

        await tester.tap(find.descendant(of: firstCard, matching: find.byIcon(Icons.favorite_border_rounded)));
        await settle(tester);
        expect(wishlistRepo.ids, contains('el-1'));

        // Toolbar cleaned up: only Filter button remains; Sort & 60-Min live inside split-pane Filter sheet
        expect(find.byKey(const Key('cat_sort_btn')), findsNothing);
        expect(find.byKey(const Key('cat_asap_btn')), findsNothing);
        expect(find.byKey(const Key('cat_filter_btn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await settle(tester);
        await tester.tap(find.byKey(const Key('filter_group_sort')));
        await settle(tester);
        await tester.tap(find.text('Price – High to Low'));
        await settle(tester);
        await tester.tap(find.byKey(const Key('filter_group_brand')));
        await settle(tester);
        await tester.tap(find.text('Finolex (1)'));
        await settle(tester);
        await tester.tap(find.text('Show Products'));
        await settle(tester);
        expect(searchRepo.capturedRequests.last.categorySlug, 'wires-mcb-distribution');
        expect(searchRepo.capturedRequests.last.sortBy, CatalogSortOption.priceHighToLow);
        expect(find.text('Finolex RG-6 CCS Axial Cable Coil'), findsOneWidget);
        expect(find.text('electrical wires and cables Heavy Duty FRLS Copper'), findsNothing);

        // Open product card & return -> category selection preserved
        await tester.tap(find.text('Finolex RG-6 CCS Axial Cable Coil'));
        await settle(tester);
        expect(find.byKey(const Key('mock_pdp_finolex-rg6-coil')), findsOneWidget);
        await tester.tap(find.text('Back to Listing'));
        await settle(tester);
        expect(find.byKey(const Key('cat_nav_child_wires-mcb-distribution')), findsOneWidget);

        // PART 2 Step 4: Tap Category -> switch to Civil & Interiors -> hides Electrical & Plumbing
        await tester.tap(find.byKey(const Key('split_left_category_heading')));
        await settle(tester);
        expect(find.byKey(const Key('split_main_cat_civil-interiors')), findsOneWidget);
        expect(find.byKey(const Key('split_main_cat_plumbing-sanitary')), findsOneWidget);

        await tester.tap(find.byKey(const Key('split_main_cat_civil-interiors')));
        await settle(tester);
        expect(find.byKey(const Key('split_main_cat_electrical')), findsNothing);
        expect(find.byKey(const Key('split_active_main_header_civil-interiors')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_cement-concrete')), findsOneWidget);
        expect(find.byKey(const Key('cat_nav_child_tiles-adhesives')), findsOneWidget);
        expect(find.text('UltraTech Super Cement PPC Grade High Strength'), findsOneWidget);

        // Switch across to Plumbing, Sanitary & Bath
        await tester.tap(find.byKey(const Key('split_left_category_heading')));
        await settle(tester);
        await tester.tap(find.byKey(const Key('split_main_cat_plumbing-sanitary')));
        await settle(tester);
        expect(find.byKey(const Key('cat_nav_child_pipes-fittings')), findsOneWidget);
        expect(find.text('Astral CPVC Pro SDR-11 Pipe'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '13. Responsive layout renders cleanly across 320x640, 360x780, 390x844, and 800x1100 without overflow',
      (tester) async {
        final catRepo = _AcceptanceCategoriesRepo();
        final searchRepo = _AcceptanceSearchRepo();
        final filterRepo = _AcceptanceFilterRepo();
        final cartRepo = _MemCartRepo();
        final wishlistRepo = _MemWishlistRepo();

        for (final size in [
          const Size(320, 640),
          const Size(360, 780),
          const Size(390, 844),
          const Size(800, 1100),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _buildHost(
              prefs: prefs,
              catRepo: catRepo,
              searchRepo: searchRepo,
              filterRepo: filterRepo,
              cartRepo: cartRepo,
              wishlistRepo: wishlistRepo,
              initialLocation: '/categories/electrical/wires-mcb-distribution',
            ),
          );
          await settle(tester);
          expect(find.byKey(const Key('category_split_left_rail')), findsOneWidget);
          expect(
            find.text('electrical wires and cables Heavy Duty FRLS Copper'),
            findsOneWidget,
          );
          if (find
              .text('Finolex RG-6 CCS Axial Cable Coil')
              .evaluate()
              .isEmpty) {
            await tester.drag(
              find.byKey(const Key('category_right_products_scroll')),
              const Offset(0, -280),
            );
            await settle(tester);
          }
          expect(find.text('Finolex RG-6 CCS Axial Cable Coil'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
