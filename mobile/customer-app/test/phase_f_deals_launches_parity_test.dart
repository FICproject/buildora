import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/category_detail_screen.dart';
import 'package:customer_app/features/deals/domain/entities/deal_entities.dart';
import 'package:customer_app/features/deals/domain/repositories/deals_repository.dart';
import 'package:customer_app/features/deals/presentation/providers/deals_providers.dart';
import 'package:customer_app/features/deals/presentation/screens/deals_screen.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/new_launches/data/models/new_launch_models.dart';
import 'package:customer_app/features/new_launches/domain/entities/new_launch_entities.dart';
import 'package:customer_app/features/new_launches/domain/repositories/new_launches_repository.dart';
import 'package:customer_app/features/new_launches/presentation/providers/new_launches_providers.dart';
import 'package:customer_app/features/new_launches/presentation/screens/new_launch_collection_screen.dart';
import 'package:customer_app/features/new_launches/presentation/screens/new_launches_screen.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/wishlist/domain/entities/wishlist_entities.dart';
import 'package:customer_app/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PhaseFFakeNewLaunchesRepo implements NewLaunchesRepository {
  String? lastChildSlug;
  String? lastSort;

  final List<HomeProduct> _catalog = const [
    HomeProduct(
      id: 'nl-1',
      name: 'Hettich Soft-Close Hinge Set',
      slug: 'hettich-soft-close-hinge',
      brand: 'Hettich',
      price: 540,
      mrp: 680,
      discountPercent: 21,
      rating: 4.9,
      reviewCount: 44,
      unit: 'per Pair',
      availableStock: 25,
      inStock: true,
      isAsap60: true,
      isNewLaunch: true,
      categoryName: 'Cabinet Hardware',
      categorySlug: 'hinges',
      specSubtitle: 'Nickel Plated • 110 deg',
    ),
    HomeProduct(
      id: 'nl-2',
      name: 'Ebco Sleek Drawer Slide',
      slug: 'ebco-sleek-drawer-slide',
      brand: 'Ebco',
      price: 380,
      mrp: 400,
      discountPercent: 5,
      rating: 4.5,
      reviewCount: 18,
      unit: 'per Pair',
      availableStock: 0,
      inStock: false,
      isAsap60: false,
      isNewLaunch: true,
      categoryName: 'Cabinet Hardware',
      categorySlug: 'channels',
      specSubtitle: 'Zinc Alloy • 450 mm',
    ),
  ];

  @override
  Future<NewLaunchesOverviewData> fetchNewLaunches() async {
    return NewLaunchesOverviewData(
      collections: const [
        NewLaunchCollection(
          id: 'col-1',
          title: 'Cabinet Hardware',
          slug: 'cabinet-hardware',
          subtitle: 'Architectural hinges & drawer systems',
          productCount: 2,
        ),
        NewLaunchCollection(
          id: 'col-2',
          title: 'Smart Electricals',
          slug: 'smart-electricals',
          subtitle: 'Wi-Fi modular switches',
          productCount: 5,
        ),
      ],
      products: _catalog,
    );
  }

  @override
  Future<NewLaunchCollectionDetailData> fetchCollectionBySlug({
    required String slug,
    String? childSlug,
    String? search,
    List<String> brands = const [],
    double? minPrice,
    double? maxPrice,
    String sort = 'relevance',
    int page = 1,
    int limit = 20,
  }) async {
    lastChildSlug = childSlug;
    lastSort = sort;

    final filtered = _catalog.where((p) {
      if (childSlug != null &&
          childSlug.isNotEmpty &&
          p.categorySlug != childSlug) {
        return false;
      }
      if (brands.isNotEmpty && !brands.contains(p.brand)) return false;
      if (search != null &&
          search.isNotEmpty &&
          !p.name.toLowerCase().contains(search.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return NewLaunchCollectionDetailData(
      collection: NewLaunchCollection(
        id: 'col-1',
        title: slug == 'smart-electricals'
            ? 'Smart Electricals'
            : 'Cabinet Hardware',
        slug: slug,
        description: 'Latest launched SKUs mapped from Admin',
        productCount: filtered.length,
      ),
      collections: const [
        NewLaunchCollection(
          id: 'col-1',
          title: 'Cabinet Hardware',
          slug: 'cabinet-hardware',
        ),
        NewLaunchCollection(
          id: 'col-2',
          title: 'Smart Electricals',
          slug: 'smart-electricals',
        ),
      ],
      shortcuts: const [
        NewLaunchShortcut(
          label: 'Hinges',
          slug: 'hinges',
          categoryGroupSlug: 'furniture-hardware',
          childCategorySlug: 'hinges',
          childCategoryName: 'Hinges',
          productCount: 1,
        ),
        NewLaunchShortcut(
          label: 'Channels',
          slug: 'channels',
          categoryGroupSlug: 'furniture-hardware',
          childCategorySlug: 'channels',
          childCategoryName: 'Channels',
          productCount: 1,
        ),
      ],
      products: filtered,
      allCollectionProductsCount: _catalog.length,
      availableBrands: const ['Hettich', 'Ebco'],
      filterDimensions: const [
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          options: [
            FilterOptionItem(value: 'Hettich', label: 'Hettich', count: 1),
            FilterOptionItem(value: 'Ebco', label: 'Ebco', count: 1),
          ],
          sortOrder: 1,
        ),
      ],
    );
  }
}

class _PhaseFFakeFilterRepo implements FilterRepository {
  @override
  void clearCache() {}

  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    return FilterConfigurationResult(
      dimensions: const [
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          options: [
            FilterOptionItem(value: 'Hettich', label: 'Hettich', count: 1),
            FilterOptionItem(value: 'Ebco', label: 'Ebco', count: 1),
          ],
          sortOrder: 1,
        ),
        DynamicFilterDimension(
          id: 'price',
          name: 'Price Range',
          type: FilterDimensionType.range,
          minPriceBoundary: 100,
          maxPriceBoundary: 1000,
          sortOrder: 99,
        ),
      ],
      hasFilterConfiguration: true,
      filterConfigVersion: 1,
      totalMatchingProducts: 2,
      fetchedAt: DateTime.now(),
    );
  }
}

class _PhaseFFakeDealsRepo implements DealsRepository {
  @override
  Future<DealsCatalogData> fetchDeals() async {
    return const DealsCatalogData(
      coupons: [
        DealCoupon(
          id: 'cp-1',
          code: 'BUILD60',
          title: 'Flat ₹300 Off Site Materials',
          description: 'First site order offer',
          discountType: 'FIXED',
          discountValue: 300,
          isEligible: true,
        ),
      ],
    );
  }

  @override
  Future<DealOfferDetail> fetchOfferDetail(String idOrCode) async {
    return const DealOfferDetail(
      offerType: 'COUPON',
      coupon: DealCoupon(
        id: 'cp-1',
        code: 'BUILD60',
        title: 'Flat ₹300 Off Site Materials',
        discountType: 'FIXED',
        discountValue: 300,
      ),
    );
  }

  @override
  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  }) async {
    return const DealOfferValidationResult(
      valid: true,
      offerType: 'COUPON',
      code: 'BUILD60',
    );
  }
}

class _PhaseFFakeCatRepo implements CategoriesRepository {
  static const _hinges = ChildCategoryNode(
    id: 'cat-hinges',
    name: 'Hinges',
    slug: 'hinges',
    sortOrder: 1,
    productCount: 1,
    mainCategoryId: 'mc-furn',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );
  static const _channels = ChildCategoryNode(
    id: 'cat-channels',
    name: 'Channels',
    slug: 'channels',
    sortOrder: 2,
    productCount: 1,
    mainCategoryId: 'mc-furn',
    mainCategorySlug: 'furniture-hardware',
    mainCategoryName: 'Furniture & Architectural Hardware',
    isActive: true,
  );
  static const _main = MainCategoryNode(
    id: 'mc-furn',
    name: 'Furniture & Architectural Hardware',
    slug: 'furniture-hardware',
    sortOrder: 1,
    productCount: 2,
    showInNavigation: true,
    isActive: true,
    childCategories: [_hinges, _channels],
  );

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      TaxonomyHierarchySnapshot(
        mainCategories: const [_main],
        childCategories: const [_hinges, _channels],
        productTypes: const [],
        fetchedAt: DateTime(2026, 12, 8),
      );

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: _main,
        childCategories: const [_hinges, _channels],
        fetchedAt: DateTime(2026, 12, 8),
      );

  @override
  void clearCache() {}
}

class _PhaseFFakeSearchRepo implements SearchRepository {
  ActiveCatalogFilters? lastFilters;
  final List<ActiveCatalogFilters> requests = [];

  static const _items = <CatalogProductItem>[
    CatalogProductItem(
      id: 'nl-1',
      name: 'Hettich Soft-Close Hinge Set',
      slug: 'hettich-soft-close-hinge',
      brand: 'Hettich',
      price: 540,
      mrp: 680,
      discount: 21,
      unit: 'per Pair',
      availableStock: 25,
      inStock: true,
      isAsap60: true,
      childCategorySlug: 'hinges',
      childCategoryName: 'Hinges',
    ),
    CatalogProductItem(
      id: 'nl-2',
      name: 'Ebco Sleek Drawer Slide',
      slug: 'ebco-sleek-drawer-slide',
      brand: 'Ebco',
      price: 380,
      mrp: 400,
      discount: 5,
      unit: 'per Pair',
      availableStock: 0,
      inStock: false,
      isAsap60: false,
      childCategorySlug: 'channels',
      childCategoryName: 'Channels',
    ),
  ];

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    lastFilters = filters;
    requests.add(filters);
    var list = _items.where((p) {
      if (filters.categorySlug != null &&
          filters.categorySlug!.isNotEmpty &&
          p.childCategorySlug != filters.categorySlug) {
        return false;
      }
      if (filters.asapOnly && !p.isAsap60) return false;
      if (filters.inStockOnly && !p.inStock) return false;
      if (filters.selectedBrands.isNotEmpty &&
          !filters.selectedBrands.contains(p.brand)) {
        return false;
      }
      final q = (filters.searchQuery ?? '').trim().toLowerCase();
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
    if (filters.sortBy == CatalogSortOption.priceLowToHigh) {
      list.sort((a, b) => a.price.compareTo(b.price));
    }
    return PaginatedProductsResult(
      items: list,
      total: list.length,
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

class _PhaseFCartStub implements CartRepository {
  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      const CartSnapshot();
  @override
  Future<void> clearLocalGuestCart() async {}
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

class _PhaseFWishStub implements WishlistRepository {
  @override
  Future<List<WishlistProductItem>> addWishlistItem(String productId) async =>
      const [];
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
  Future<List<WishlistProductItem>> removeWishlistItem(String productId) async =>
      const [];
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('NewLaunchCollectionDetailDataModel parses shortcut slugs and filterConfigs', () {
    final model = NewLaunchCollectionDetailDataModel.fromJson(const {
      'collection': {
        'id': 'col-1',
        'title': 'Cabinet Hardware',
        'slug': 'cabinet-hardware',
      },
      'shortcuts': [
        {
          'displayLabel': 'Soft Hinges',
          'slug': 'hinges',
          'categoryGroupSlug': 'furniture-hardware',
          'childCategorySlug': 'hinges',
          'childCategoryName': 'Hinges',
          'productCount': 10,
        },
      ],
      'filterConfigs': [
        {
          'fieldKey': 'finish',
          'label': 'Finish',
          'filterType': 'checkbox',
          'selectionMode': 'MULTI',
          'isActive': true,
          'showInCustomer': true,
          'options': [
            {'value': 'matte', 'label': 'Matte', 'count': 4},
          ],
        },
      ],
      'products': [],
    });

    expect(model.shortcuts.single.categoryGroupSlug, 'furniture-hardware');
    expect(model.shortcuts.single.childCategorySlug, 'hinges');
    expect(model.filterDimensions.single.id, 'finish');
    expect(model.filterDimensions.single.options.single.value, 'matte');
  });

  testWidgets(
      'NewLaunchesScreen uses standard split CategoryDetailScreen layout with scoped search, 60-Min filter, SortBy & zero campaign cards',
      (tester) async {
    final searchRepo = _PhaseFFakeSearchRepo();
    final filterRepo = _PhaseFFakeFilterRepo();
    final catRepo = _PhaseFFakeCatRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          categoriesRepositoryProvider.overrideWithValue(catRepo),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
          cartRepositoryProvider.overrideWithValue(_PhaseFCartStub()),
          wishlistRepositoryProvider.overrideWithValue(_PhaseFWishStub()),
        ],
        child: const MaterialApp(home: NewLaunchesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CategoryDetailScreen), findsOneWidget);
    expect(find.text('New Launches'), findsOneWidget);
    expect(find.text('Promotional Launch Campaigns'), findsNothing);
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsOneWidget);
    expect(searchRepo.lastFilters?.newLaunchOnly, isTrue);

    // Scoped AppBar search narrows products
    await tester.tap(find.byKey(const Key('category_split_search_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('listing_scoped_search_input')),
      'Hettich',
    );
    await tester.pumpAndSettle();
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);

    await tester.tap(find.byKey(const Key('listing_scoped_search_close')));
    await tester.pumpAndSettle();
    expect(find.text('Ebco Sleek Drawer Slide'), findsOneWidget);

    // Open redesigned split FilterBottomSheet -> apply 60-Min Delivery & Price Low to High
    await tester.tap(find.byKey(const Key('cat_filter_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_group_availability')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_toggle_asap60')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_group_sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_sort_price_asc')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_sheet_apply')));
    await tester.pumpAndSettle();

    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);
    expect(searchRepo.lastFilters?.asapOnly, isTrue);
    expect(searchRepo.lastFilters?.sortBy, CatalogSortOption.priceLowToHigh);
  });

  testWidgets(
      'NewLaunchCollectionScreen uses standard split CategoryDetailScreen scoped to collectionSlug & initialChildSlug',
      (tester) async {
    final searchRepo = _PhaseFFakeSearchRepo();
    final filterRepo = _PhaseFFakeFilterRepo();
    final catRepo = _PhaseFFakeCatRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          categoriesRepositoryProvider.overrideWithValue(catRepo),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
          cartRepositoryProvider.overrideWithValue(_PhaseFCartStub()),
          wishlistRepositoryProvider.overrideWithValue(_PhaseFWishStub()),
        ],
        child: const MaterialApp(
          home: NewLaunchCollectionScreen(
            slug: 'cabinet-hardware',
            initialChildSlug: 'hinges',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CategoryDetailScreen), findsOneWidget);
    expect(searchRepo.lastFilters?.newLaunchOnly, isTrue);
    expect(searchRepo.lastFilters?.collectionSlug, 'cabinet-hardware');
    expect(searchRepo.lastFilters?.categorySlug, 'hinges');
    expect(find.byKey(const Key('collection_switch_all')), findsOneWidget);
    expect(find.byKey(const Key('collection_active_pill')), findsOneWidget);
    expect(find.byKey(const Key('cat_filter_btn')), findsOneWidget);
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);
  });

  testWidgets(
      '/offers redirects cleanly to standardized DealsScreen & /new-launches/:slug/:childSlug scopes collection and child category',
      (tester) async {
    final searchRepo = _PhaseFFakeSearchRepo();
    final filterRepo = _PhaseFFakeFilterRepo();
    final catRepo = _PhaseFFakeCatRepo();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dealsRepositoryProvider.overrideWithValue(_PhaseFFakeDealsRepo()),
        newLaunchesRepositoryProvider
            .overrideWithValue(_PhaseFFakeNewLaunchesRepo()),
        categoriesRepositoryProvider.overrideWithValue(catRepo),
        searchRepositoryProvider.overrideWithValue(searchRepo),
        filterRepositoryProvider.overrideWithValue(filterRepo),
        cartRepositoryProvider.overrideWithValue(_PhaseFCartStub()),
        wishlistRepositoryProvider.overrideWithValue(_PhaseFWishStub()),
        initialLocationProvider.overrideWithValue(RouteNames.offers),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DealsScreen), findsOneWidget);
    expect(find.byType(CategoryDetailScreen), findsOneWidget);
    expect(find.text('Deals'), findsOneWidget);
    expect(searchRepo.lastFilters?.dealsOnly, isTrue);

    router.go(RouteNames.newLaunchBySlugAndChild('cabinet-hardware', 'hinges'));
    await tester.pumpAndSettle();
    expect(find.byType(NewLaunchCollectionScreen), findsWidgets);
    expect(
      searchRepo.requests.any(
        (r) =>
            r.collectionSlug == 'cabinet-hardware' &&
            r.categorySlug == 'hinges' &&
            r.newLaunchOnly,
      ),
      isTrue,
    );
    expect(find.text('Hettich Soft-Close Hinge Set'), findsWidgets);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);
  });
}
