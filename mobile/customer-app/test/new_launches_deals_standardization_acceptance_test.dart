import 'package:customer_app/common/widgets/product_card.dart';
import 'package:customer_app/features/wishlist/presentation/widgets/animated_wishlist_button.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/category_detail_screen.dart';
import 'package:customer_app/features/deals/presentation/screens/deals_screen.dart';
import 'package:customer_app/features/filters/data/models/filter_models.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/widgets/home_category_sections.dart';
import 'package:customer_app/features/new_launches/presentation/screens/new_launches_screen.dart';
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

class _TestAuth extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-1',
        displayName: 'Arjun',
      );
}

class _AcceptanceCartRepo implements CartRepository {
  final List<CartItemEntity> _items = [];
  int addCalls = 0;

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    addCalls++;
    final unitPrice = expectedUnitPrice ?? 100;
    final qty = quantity ?? 1;
    _items.add(
      CartItemEntity(
        productId: productId,
        variantId: variantId,
        name: 'Added $productId',
        slug: productId,
        price: unitPrice,
        effectiveUnitPrice: unitPrice,
        quantity: qty,
        totalPrice: unitPrice * qty,
        unit: 'Piece',
      ),
    );
    return CartSnapshot(items: List.of(_items));
  }

  @override
  Future<void> clearLocalGuestCart() async => _items.clear();
  @override
  Future<CartSnapshot> clearServerCart() async {
    _items.clear();
    return const CartSnapshot();
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      CartSnapshot(items: List.of(_items));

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
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      const CartSnapshot();
  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      const CartSnapshot();
}

class _AcceptanceWishRepo implements WishlistRepository {
  final Set<String> _ids = {};

  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async {
    _ids.add(productId);
    return _ids
        .map(
          (id) => WishlistProductItem(
            id: id,
            name: id,
            slug: id,
            price: 100,
            unit: 'Piece',
            inStock: true,
          ),
        )
        .toList();
  }

  @override
  Future<List<WishlistProductItem>> fetchWishlist({
    CancelToken? cancelToken,
  }) async =>
      const [];
  @override
  Future<WishlistMoveToCartResult> moveWishlistItemToCart({
    required String productId,
    String? variantId,
    int? quantity,
  }) async =>
      const WishlistMoveToCartResult(wishlist: [], cart: CartSnapshot());
  @override
  Future<List<WishlistProductItem>> removeWishlistItem(
    String productId,
  ) async {
    _ids.remove(productId);
    return const [];
  }
}

class _AcceptanceCatRepo implements CategoriesRepository {
  static const switchesChild = ChildCategoryNode(
    id: 'cat-sw',
    name: 'Switches & Sockets',
    slug: 'switches-sockets',
    sortOrder: 1,
    productCount: 4,
    mainCategoryId: 'mc-ele',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );
  static const hingesChild = ChildCategoryNode(
    id: 'cat-hi',
    name: 'Hinges & Channels',
    slug: 'hinges-channels',
    sortOrder: 1,
    productCount: 4,
    mainCategoryId: 'mc-fur',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );
  static const electricalMain = MainCategoryNode(
    id: 'mc-ele',
    name: 'Electrical',
    slug: 'electrical',
    sortOrder: 1,
    productCount: 4,
    showInNavigation: true,
    isActive: true,
    childCategories: [switchesChild],
  );
  static const furnitureMain = MainCategoryNode(
    id: 'mc-fur',
    name: 'Furniture & Architectural Hardware',
    slug: 'furniture-hardware',
    sortOrder: 2,
    productCount: 4,
    showInNavigation: true,
    isActive: true,
    childCategories: [hingesChild],
  );

  final snapshot = TaxonomyHierarchySnapshot(
    mainCategories: const [electricalMain, furnitureMain],
    childCategories: const [switchesChild, hingesChild],
    productTypes: const [],
    fetchedAt: DateTime(2026, 12, 8),
  );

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
        fetchedAt: DateTime(2026, 12, 8),
      );
    }
    throw CategoryUnavailableException(slugOrId: slugOrId);
  }

  @override
  void clearCache() {}
}

class _AcceptanceRow {
  final String mainSlug;
  final String childSlug;
  final bool isNewLaunch;
  final bool isActiveDeal;
  final bool isPublished;
  final bool isExpiredPromo;
  final CatalogProductItem item;

  const _AcceptanceRow({
    required this.mainSlug,
    required this.childSlug,
    required this.isNewLaunch,
    required this.isActiveDeal,
    this.isPublished = true,
    this.isExpiredPromo = false,
    required this.item,
  });
}

class _AcceptanceSearchRepo implements SearchRepository {
  final List<ActiveCatalogFilters> requests = [];

  static const _rows = <_AcceptanceRow>[
    // Eligible New Launch + non-deal? Wait: mrp > price also discounted OR zero discount
    _AcceptanceRow(
      mainSlug: 'furniture-hardware',
      childSlug: 'hinges-channels',
      isNewLaunch: true,
      isActiveDeal: false,
      item: CatalogProductItem(
        id: 'nl-1',
        name: 'Hettich Sensys Soft-Close Hinge Set',
        slug: 'hettich-sensys-hinge',
        brand: 'Hettich',
        price: 540,
        mrp: 540,
        discount: 0,
        unit: 'Pair',
        availableStock: 40,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'hinges-channels',
        childCategoryName: 'Hinges & Channels',
      ),
    ),
    _AcceptanceRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      isNewLaunch: true,
      isActiveDeal: false,
      item: CatalogProductItem(
        id: 'nl-2',
        name: 'Legrand Arteor Smart Dimmer Module',
        slug: 'legrand-arteor-dimmer',
        brand: 'Legrand',
        price: 890,
        mrp: 890,
        discount: 0,
        unit: 'Piece',
        availableStock: 18,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    // Eligible Active Deals ONLY (not New Launch)
    _AcceptanceRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      isNewLaunch: false,
      isActiveDeal: true,
      item: CatalogProductItem(
        id: 'deal-1',
        name: 'Anchor Tresa Plate with Frame, White',
        slug: 'anchor-tresa-plate',
        brand: 'Anchor',
        price: 92,
        mrp: 191,
        discount: 52,
        unit: 'Piece',
        availableStock: 80,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    _AcceptanceRow(
      mainSlug: 'furniture-hardware',
      childSlug: 'hinges-channels',
      isNewLaunch: false,
      isActiveDeal: true,
      item: CatalogProductItem(
        id: 'deal-2',
        name: 'Ebco Heavy Duty Ball Bearing Channel',
        slug: 'ebco-ball-channel',
        brand: 'Ebco',
        price: 340,
        mrp: 450,
        discount: 24,
        unit: 'Pair',
        availableStock: 35,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'hinges-channels',
        childCategoryName: 'Hinges & Channels',
      ),
    ),
    // Regular catalog product (NEITHER New Launch NOR active deal)
    _AcceptanceRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      isNewLaunch: false,
      isActiveDeal: false,
      item: CatalogProductItem(
        id: 'reg-1',
        name: 'Standard GI Mounting Box 4M',
        slug: 'standard-gi-box',
        brand: 'Hi-Fi',
        price: 65,
        mrp: 65,
        discount: 0,
        unit: 'Piece',
        availableStock: 100,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
      ),
    ),
    // Expired promo / unpublished item -> NEVER shown on Deals or New Launches
    _AcceptanceRow(
      mainSlug: 'electrical',
      childSlug: 'switches-sockets',
      isNewLaunch: false,
      isActiveDeal: false,
      isPublished: false,
      isExpiredPromo: true,
      item: CatalogProductItem(
        id: 'exp-1',
        name: 'Expired Offer Hidden Switchgear',
        slug: 'expired-hidden',
        brand: 'Legacy',
        price: 499,
        mrp: 999,
        discount: 50,
        unit: 'Piece',
        availableStock: 5,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'switches-sockets',
        childCategoryName: 'Switches & Sockets',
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
    requests.add(filters);
    var rows = _rows.where((r) => r.isPublished && !r.isExpiredPromo);

    if (filters.newLaunchOnly) {
      rows = rows.where((r) => r.isNewLaunch);
    }
    if (filters.dealsOnly) {
      rows = rows.where((r) => r.isActiveDeal);
    }
    if (filters.mainCategorySlug != null &&
        filters.mainCategorySlug!.isNotEmpty) {
      rows = rows.where((r) => r.mainSlug == filters.mainCategorySlug);
    }
    if (filters.categorySlug != null && filters.categorySlug!.isNotEmpty) {
      rows = rows.where((r) => r.childSlug == filters.categorySlug);
    }
    if (filters.selectedBrands.isNotEmpty) {
      rows = rows.where((r) => filters.selectedBrands.contains(r.item.brand));
    }
    if (filters.asapOnly) {
      rows = rows.where((r) => r.item.isAsap60);
    }
    final q = (filters.searchQuery ?? '').trim().toLowerCase();
    if (q.isNotEmpty) {
      rows = rows.where((r) => r.item.name.toLowerCase().contains(q));
    }

    final items = rows.map((r) => r.item).toList();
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
  final List<ActiveCatalogFilters> requests = [];

  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    requests.add(contextFilters);
    if (contextFilters.newLaunchOnly) {
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 2,
        'availableFilters': [
          {
            'id': 'brand',
            'name': 'Brand',
            'type': 'checkbox',
            'options': [
              {'value': 'Hettich', 'label': 'Hettich', 'count': 1},
              {'value': 'Legrand', 'label': 'Legrand', 'count': 1},
            ],
          },
          {
            'id': 'price',
            'name': 'Price',
            'type': 'range',
            'minPrice': 500,
            'maxPrice': 950,
          },
        ],
      });
    }
    if (contextFilters.dealsOnly) {
      return FilterConfigurationModel.fromJson({
        'hasFilterConfiguration': true,
        'filterConfigVersion': 1,
        'totalMatchingProducts': 2,
        'availableFilters': [
          {
            'id': 'brand',
            'name': 'Brand',
            'type': 'checkbox',
            'options': [
              {'value': 'Anchor', 'label': 'Anchor', 'count': 1},
              {'value': 'Ebco', 'label': 'Ebco', 'count': 1},
            ],
          },
          {
            'id': 'price',
            'name': 'Price',
            'type': 'range',
            'minPrice': 90,
            'maxPrice': 450,
          },
        ],
      });
    }
    return FilterConfigurationModel.fromJson({
      'hasFilterConfiguration': true,
      'filterConfigVersion': 1,
      'totalMatchingProducts': 2,
      'availableFilters': [
        {
          'id': 'brand',
          'name': 'Brand',
          'type': 'checkbox',
          'options': [
            {'value': 'Anchor', 'label': 'Anchor', 'count': 1},
            {'value': 'Hi-Fi', 'label': 'Hi-Fi', 'count': 1},
            {'value': 'Legrand', 'label': 'Legrand', 'count': 1},
          ],
        },
      ],
    });
  }

  @override
  void clearCache() {}
}

Widget _buildStandardizationHost({
  required SharedPreferences prefs,
  required _AcceptanceCatRepo catRepo,
  required _AcceptanceSearchRepo searchRepo,
  required _AcceptanceFilterRepo filterRepo,
  required _AcceptanceCartRepo cartRepo,
  required _AcceptanceWishRepo wishRepo,
  ValueChanged<String>? onOpenedProductSlug,
}) {
  final router = GoRouter(
    initialLocation: RouteNames.home,
    routes: [
      GoRoute(
        path: RouteNames.home,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('Home')),
          body: const QuickCategoryStrip(
            slice: HomeSectionSlice(
              data: [
                HomeCategory(
                  id: 'mc-ele',
                  name: 'Electrical',
                  slug: 'electrical',
                ),
                HomeCategory(
                  id: 'mc-fur',
                  name: 'Furniture & Architectural Hardware',
                  slug: 'furniture-hardware',
                ),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '${RouteNames.categories}/:slug',
        builder: (_, state) => CategoryDetailScreen(
          slugOrId: state.pathParameters['slug'] ?? '',
        ),
      ),
      GoRoute(
        path: RouteNames.newLaunches,
        builder: (_, __) => const NewLaunchesScreen(),
      ),
      GoRoute(
        path: RouteNames.deals,
        builder: (_, __) => const DealsScreen(),
      ),
      GoRoute(
        path: '/products/:slug',
        builder: (_, state) {
          final slug = state.pathParameters['slug'] ?? '';
          onOpenedProductSlug?.call(slug);
          return Scaffold(
            key: const Key('pdp_stub_screen'),
            appBar: AppBar(title: Text('Product: $slug')),
            body: Center(child: Text('PDP:$slug')),
          );
        },
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authFoundationProvider.overrideWith(_TestAuth.new),
      categoriesRepositoryProvider.overrideWithValue(catRepo),
      searchRepositoryProvider.overrideWithValue(searchRepo),
      filterRepositoryProvider.overrideWithValue(filterRepo),
      cartRepositoryProvider.overrideWithValue(cartRepo),
      wishlistRepositoryProvider.overrideWithValue(wishRepo),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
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

  group('New Launches & Deals Listing Standardization Acceptance', () {
    testWidgets(
      'Home -> New Launches, Deals & Normal Categories share common split UI, isolate state, enforce eligibility rules, support Cart/Wishlist/Filter/Sort/Search/PDP/Back',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final catRepo = _AcceptanceCatRepo();
        final searchRepo = _AcceptanceSearchRepo();
        final filterRepo = _AcceptanceFilterRepo();
        final cartRepo = _AcceptanceCartRepo();
        final wishRepo = _AcceptanceWishRepo();
        String? lastOpenedPdp;

        await tester.pumpWidget(
          _buildStandardizationHost(
            prefs: prefs,
            catRepo: catRepo,
            searchRepo: searchRepo,
            filterRepo: filterRepo,
            cartRepo: cartRepo,
            wishRepo: wishRepo,
            onOpenedProductSlug: (s) => lastOpenedPdp = s,
          ),
        );
        await tester.pumpAndSettle();

        // 1-4. Tap New Launches from Home -> standard Screenshot 2 layout, only eligible launch items, zero campaign cards
        await tester.tap(find.byKey(const Key('quick_cat_new_launches')));
        await tester.pumpAndSettle();
        expect(find.byType(CategoryDetailScreen), findsOneWidget);
        expect(find.text('New Launches'), findsOneWidget);
        expect(find.text('Promotional Launch Campaigns'), findsNothing);
        expect(find.byKey(const Key('category_split_left_rail')), findsOneWidget);
        expect(find.byKey(const Key('cat_filter_btn')), findsOneWidget);

        // Eligible New Launches only (regular catalog & expired/deals excluded)
        expect(find.text('Hettich Sensys Soft-Close Hinge Set'), findsOneWidget);
        expect(find.text('Legrand Arteor Smart Dimmer Module'), findsOneWidget);
        expect(find.text('Anchor Tresa Plate with Frame, White'), findsNothing);
        expect(find.text('Standard GI Mounting Box 4M'), findsNothing);
        expect(find.text('Expired Offer Hidden Switchgear'), findsNothing);

        // Filter New Launches by Brand = Hettich + 60-Min Delivery -> stays scoped & hides Legrand
        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('filter_bottom_sheet_root')), findsOneWidget);
        await tester.tap(find.byKey(const Key('filter_opt_brand_Hettich')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_group_availability')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_toggle_asap60')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_sheet_apply')));
        await tester.pumpAndSettle();
        expect(find.text('Hettich Sensys Soft-Close Hinge Set'), findsOneWidget);
        expect(find.text('Legrand Arteor Smart Dimmer Module'), findsNothing);

        // Add to Cart & Wishlist inside New Launches
        await tester.tap(find.text('ADD TO CART').first);
        await tester.pumpAndSettle();
        expect(cartRepo.addCalls, 1);

        await tester.tap(find.byType(AnimatedWishlistButton).first);
        await tester.pumpAndSettle();
        expect(wishRepo._ids, isNotEmpty);

        // Android Back returns to Home
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);

        // 5-16. Tap Deals from Home -> standard split layout, ONLY active deals, ZERO leaked filters from New Launches
        await tester.tap(find.byKey(const Key('quick_cat_deals')));
        await tester.pumpAndSettle();
        expect(find.byType(CategoryDetailScreen), findsOneWidget);
        expect(find.text('Deals'), findsOneWidget);
        expect(find.text('Active Promotional Campaigns'), findsNothing);
        expect(find.text('Promo & Membership Coupons'), findsNothing);
        expect(searchRepo.requests.last.selectedBrands, isEmpty);
        expect(searchRepo.requests.last.asapOnly, isFalse);

        // Active deal products + accurate discounts & prices visible; normal & expired excluded
        expect(find.text('Anchor Tresa Plate with Frame, White'), findsOneWidget);
        expect(find.text('Ebco Heavy Duty Ball Bearing Channel'), findsOneWidget);
        expect(find.text('52% OFF'), findsOneWidget);
        expect(find.text('₹92'), findsOneWidget);
        expect(find.text('₹191'), findsOneWidget);
        expect(find.text('Standard GI Mounting Box 4M'), findsNothing);
        expect(find.text('Expired Offer Hidden Switchgear'), findsNothing);
        expect(find.text('Hettich Sensys Soft-Close Hinge Set'), findsNothing);

        // Category navigation on Left rail: tap Electrical -> scopes to Electrical Deals
        await tester.tap(find.byKey(const Key('split_main_cat_electrical')));
        await tester.pumpAndSettle();
        expect(find.text('Anchor Tresa Plate with Frame, White'), findsOneWidget);
        expect(find.text('Ebco Heavy Duty Ball Bearing Channel'), findsNothing);

        // Tap < Category then All -> restores All Deals
        await tester.tap(find.byKey(const Key('split_left_category_heading')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('split_left_all_root')));
        await tester.pumpAndSettle();
        expect(find.text('Ebco Heavy Duty Ball Bearing Channel'), findsOneWidget);

        // Sort inside FilterBottomSheet works independently
        await tester.tap(find.byKey(const Key('cat_filter_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_group_sort')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_sort_price_desc')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_sheet_apply')));
        await tester.pumpAndSettle();
        expect(searchRepo.requests.last.sortBy, CatalogSortOption.priceHighToLow);

        // Wishlist & Product Details navigation
        await tester.tap(find.byType(BuildoraProductCard).first);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pdp_stub_screen')), findsOneWidget);
        expect(lastOpenedPdp, isNotNull);

        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        expect(find.text('Deals'), findsOneWidget);
      },
    );

    testWidgets(
      'NewLaunchesScreen and DealsScreen render with zero overflow across 320x640, 360x780, 390x844 & 800x1100',
      (tester) async {
        final catRepo = _AcceptanceCatRepo();
        final searchRepo = _AcceptanceSearchRepo();
        final filterRepo = _AcceptanceFilterRepo();
        final cartRepo = _AcceptanceCartRepo();
        final wishRepo = _AcceptanceWishRepo();

        for (final size in [
          const Size(320, 640),
          const Size(360, 780),
          const Size(390, 844),
          const Size(800, 1100),
        ]) {
          await tester.binding.setSurfaceSize(size);
          for (final screen in const <Widget>[
            NewLaunchesScreen(),
            DealsScreen(),
          ]) {
            await tester.pumpWidget(
              ProviderScope(
                key: UniqueKey(),
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  authFoundationProvider.overrideWith(_TestAuth.new),
                  categoriesRepositoryProvider.overrideWithValue(catRepo),
                  searchRepositoryProvider.overrideWithValue(searchRepo),
                  filterRepositoryProvider.overrideWithValue(filterRepo),
                  cartRepositoryProvider.overrideWithValue(cartRepo),
                  wishlistRepositoryProvider.overrideWithValue(wishRepo),
                ],
                child: MaterialApp(
                  key: ValueKey('${screen.runtimeType}_$size'),
                  theme: AppTheme.lightTheme,
                  home: screen,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(CategoryDetailScreen), findsOneWidget);
            expect(tester.takeException(), isNull,
                reason: '${screen.runtimeType} overflowed at $size');
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
