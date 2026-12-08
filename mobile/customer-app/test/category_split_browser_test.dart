import 'package:customer_app/app.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestSecureStorage extends SecureStorageService {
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

class _StubHomeRepo implements HomeRepository {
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

TaxonomyHierarchySnapshot _buildSplitTaxonomy() {
  const ptOpc = ProductTypeNode(
    id: 'pt-opc',
    name: 'OPC 53 Grade Cement',
    slug: 'opc-53-cement',
    childCategoryId: 'cat-cem',
    categorySlug: 'cement',
    sortOrder: 1,
    productCount: 2,
    isActive: true,
  );
  const ptPpc = ProductTypeNode(
    id: 'pt-ppc',
    name: 'PPC Blended Cement',
    slug: 'ppc-cement',
    childCategoryId: 'cat-cem',
    categorySlug: 'cement',
    sortOrder: 2,
    productCount: 1,
    isActive: true,
  );

  const cementChild = ChildCategoryNode(
    id: 'cat-cem',
    name: 'Cement',
    slug: 'cement',
    description: 'OPC 53, PPC & waterproof grey cements.',
    sortOrder: 1,
    productCount: 3,
    mainCategoryId: 'mc-civil',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
    productTypes: [ptOpc, ptPpc],
  );
  const emptySteelChild = ChildCategoryNode(
    id: 'cat-steel',
    name: 'TMT Steel Bars',
    slug: 'tmt-steel',
    sortOrder: 2,
    productCount: 0,
    mainCategoryId: 'mc-civil',
    mainCategorySlug: 'civil-interiors',
    mainCategoryName: 'Civil & Interiors',
    isActive: true,
  );
  const wiresChild = ChildCategoryNode(
    id: 'cat-wires',
    name: 'Wires & Cables',
    slug: 'wires-cables',
    description: 'Flame-retardant copper house wiring cables.',
    sortOrder: 1,
    productCount: 2,
    mainCategoryId: 'mc-elec',
    mainCategorySlug: 'electrical',
    mainCategoryName: 'Electrical',
    isActive: true,
  );

  const civilMain = MainCategoryNode(
    id: 'mc-civil',
    name: 'Civil & Interiors',
    slug: 'civil-interiors',
    description: 'Structural cement, steel and masonry materials.',
    sortOrder: 1,
    productCount: 3,
    showInNavigation: true,
    isActive: true,
    childCategories: [cementChild, emptySteelChild],
  );
  const elecMain = MainCategoryNode(
    id: 'mc-elec',
    name: 'Electrical',
    slug: 'electrical',
    description: 'Wires, MCBs, switches & distribution boards.',
    sortOrder: 2,
    productCount: 2,
    showInNavigation: true,
    isActive: true,
    childCategories: [wiresChild],
  );

  return TaxonomyHierarchySnapshot(
    mainCategories: const [civilMain, elecMain],
    childCategories: const [cementChild, emptySteelChild, wiresChild],
    productTypes: const [ptOpc, ptPpc],
    fetchedAt: DateTime.now(),
  );
}

class _SplitCategoriesRepo implements CategoriesRepository {
  TaxonomyHierarchySnapshot snapshot = _buildSplitTaxonomy();
  int taxonomyHits = 0;

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    taxonomyHits++;
    return snapshot;
  }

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
        fetchedAt: DateTime.now(),
      );
    }
    final child = snapshot.findChildByIdOrSlug(norm);
    if (child != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.child,
        mainCategory: snapshot.findMainByIdOrSlug(child.mainCategorySlug),
        childCategory: child,
        productTypes: child.productTypes,
        fetchedAt: DateTime.now(),
      );
    }
    throw CategoryUnavailableException(slugOrId: slugOrId);
  }

  @override
  void clearCache() {}
}

class _SplitSearchRepo implements SearchRepository {
  final List<ActiveCatalogFilters> requests = [];

  static const _items = <_MockProductRow>[
    _MockProductRow(
      mainSlug: 'civil-interiors',
      childSlug: 'cement',
      productTypeSlug: 'opc-53-cement',
      item: CatalogProductItem(
        id: 'p-cem-1',
        name: 'UltraTech OPC 53 Cement',
        slug: 'ultratech-opc-53',
        sku: 'UT-53',
        brand: 'UltraTech',
        price: 420,
        mrp: 460,
        discount: 9,
        unit: '50 Kg Bag',
        availableStock: 60,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
      ),
    ),
    _MockProductRow(
      mainSlug: 'civil-interiors',
      childSlug: 'cement',
      productTypeSlug: 'ppc-cement',
      item: CatalogProductItem(
        id: 'p-cem-2',
        name: 'Dalmia DSP PPC Cement',
        slug: 'dalmia-ppc',
        sku: 'DL-PPC',
        brand: 'Dalmia',
        price: 390,
        mrp: 430,
        discount: 9,
        unit: '50 Kg Bag',
        availableStock: 40,
        inStock: true,
        isAsap60: false,
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
      ),
    ),
    _MockProductRow(
      mainSlug: 'electrical',
      childSlug: 'wires-cables',
      productTypeSlug: '',
      item: CatalogProductItem(
        id: 'p-el-1',
        name: 'Finolex FR Copper Wire 90m',
        slug: 'finolex-fr-90m',
        sku: 'FN-90M',
        brand: 'Finolex',
        price: 1650,
        mrp: 1950,
        discount: 15,
        unit: '90m Coil',
        availableStock: 35,
        inStock: true,
        isAsap60: true,
        childCategorySlug: 'wires-cables',
        childCategoryName: 'Wires & Cables',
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
    var rows = List<_MockProductRow>.from(_items);

    if (filters.mainCategorySlug != null &&
        filters.mainCategorySlug!.isNotEmpty) {
      rows = rows
          .where((r) => r.mainSlug == filters.mainCategorySlug)
          .toList();
    }
    if (filters.categorySlug != null && filters.categorySlug!.isNotEmpty) {
      rows = rows.where((r) => r.childSlug == filters.categorySlug).toList();
    }
    if (filters.productTypeSlug != null &&
        filters.productTypeSlug!.isNotEmpty) {
      rows = rows
          .where((r) => r.productTypeSlug == filters.productTypeSlug)
          .toList();
    }
    if (filters.selectedBrands.isNotEmpty) {
      rows = rows
          .where((r) => filters.selectedBrands.contains(r.item.brand))
          .toList();
    }
    if (filters.asapOnly) {
      rows = rows.where((r) => r.item.isAsap60).toList();
    }

    final products = rows.map((r) => r.item).toList();
    if (filters.sortBy == CatalogSortOption.priceLowToHigh) {
      products.sort((a, b) => a.price.compareTo(b.price));
    } else if (filters.sortBy == CatalogSortOption.priceHighToLow) {
      products.sort((a, b) => b.price.compareTo(a.price));
    }

    return PaginatedProductsResult(
      items: products,
      total: products.length,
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

class _MockProductRow {
  final String mainSlug;
  final String childSlug;
  final String productTypeSlug;
  final CatalogProductItem item;

  const _MockProductRow({
    required this.mainSlug,
    required this.childSlug,
    required this.productTypeSlug,
    required this.item,
  });
}

class _SplitFilterRepo implements FilterRepository {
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
      fetchedAt: DateTime.now(),
      dimensions: const [
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          selectionMode: FilterSelectionMode.multi,
          sortOrder: 1,
          options: [
            FilterOptionItem(value: 'UltraTech', label: 'UltraTech', count: 1),
            FilterOptionItem(value: 'Dalmia', label: 'Dalmia', count: 1),
          ],
        ),
        DynamicFilterDimension(
          id: 'price',
          name: 'Price',
          type: FilterDimensionType.range,
          sortOrder: 2,
          minPriceBoundary: 350,
          maxPriceBoundary: 500,
        ),
      ],
    );
  }

  @override
  void clearCache() {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'Split-pane category screen uses two-level Category navigation, switches mains & children, filters inline, caches & shows zero ratings',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final catRepo = _SplitCategoriesRepo();
    final searchRepo = _SplitSearchRepo();
    final filterRepo = _SplitFilterRepo();

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_TestSecureStorage()),
          homeRepositoryProvider.overrideWithValue(_StubHomeRepo()),
          categoriesRepositoryProvider.overrideWithValue(catRepo),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
          initialLocationProvider
              .overrideWithValue('/categories/civil-interiors'),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // State 1 (Initial): Category heading + Main Categories shown; NO child categories simultaneously
    expect(find.byKey(const Key('category_split_left_rail')), findsOneWidget);
    expect(find.byKey(const Key('split_left_category_heading')), findsOneWidget);
    expect(find.byKey(const Key('split_main_cat_civil-interiors')), findsOneWidget);
    expect(find.byKey(const Key('split_main_cat_electrical')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_cement')), findsNothing);
    expect(find.byKey(const Key('cat_nav_child_wires-cables')), findsNothing);

    // Main category products appear on right side without star ratings or unit/bulk/free-delivery clutter
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(find.text('Dalmia DSP PPC Cement'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.text('Finolex FR Copper Wire 90m'), findsNothing);

    // Step 2: Select Civil & Interiors -> hides main category list and reveals ONLY its child categories
    await tester.tap(find.byKey(const Key('split_main_cat_civil-interiors')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('split_main_cat_electrical')), findsNothing);
    expect(find.byKey(const Key('split_active_main_header_civil-interiors')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_cement')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_tmt-steel')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_wires-cables')), findsNothing);

    // Step 3: Select Cement child category -> shows Product Type pills and Cement items
    await tester.tap(find.byKey(const Key('cat_nav_child_cement')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product_type_opc-53-cement')), findsOneWidget);
    expect(find.byKey(const Key('product_type_ppc-cement')), findsOneWidget);

    // Inline ProductType chip filters right grid dynamically without leaving screen
    await tester.tap(find.byKey(const Key('product_type_opc-53-cement')));
    await tester.pumpAndSettle();
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(find.text('Dalmia DSP PPC Cement'), findsNothing);

    // Reset ProductType via "All" chip -> shows both Cement products again
    await tester.tap(find.byKey(const Key('product_type_all')));
    await tester.pumpAndSettle();
    expect(find.text('Dalmia DSP PPC Cement'), findsOneWidget);

    // Switch to Empty Child Category -> shows friendly empty state
    await tester.tap(find.byKey(const Key('cat_nav_child_tmt-steel')));
    await tester.pumpAndSettle();
    expect(find.text('No Products in TMT Steel Bars'), findsOneWidget);

    // Step 4: Tap "Category" heading -> returns to Main Category Selection, then select Electrical
    await tester.tap(find.byKey(const Key('split_left_category_heading')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('split_main_cat_electrical')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_tmt-steel')), findsNothing);

    await tester.tap(find.byKey(const Key('split_main_cat_electrical')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('split_main_cat_civil-interiors')), findsNothing);
    expect(find.byKey(const Key('split_active_main_header_electrical')), findsOneWidget);
    expect(find.byKey(const Key('cat_nav_child_cement')), findsNothing);
    expect(find.byKey(const Key('cat_nav_child_wires-cables')), findsOneWidget);
    expect(find.text('Finolex FR Copper Wire 90m'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switching back to Civil & Interiors uses kept-alive cache (no new fetch)
    final requestsBeforeReturn = searchRepo.requests.length;
    await tester.tap(find.byKey(const Key('split_left_category_heading')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('split_main_cat_civil-interiors')));
    await tester.pumpAndSettle();
    expect(searchRepo.requests.length, requestsBeforeReturn);
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Standalone Sort & 60-Min toolbar buttons removed; Filter sheet hosts Sort By + Delivery & Stock + category filters
    expect(find.byKey(const Key('cat_sort_btn')), findsNothing);
    expect(find.byKey(const Key('cat_asap_btn')), findsNothing);

    await tester.tap(find.byKey(const Key('cat_filter_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter_group_brand')), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter_group_sort')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rating'), findsNothing);
    await tester.tap(find.text('Price – Low to High'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_sheet_apply')));
    await tester.pumpAndSettle();
    expect(searchRepo.requests.last.sortBy, CatalogSortOption.priceLowToHigh);
    expect(searchRepo.requests.last.mainCategorySlug, 'civil-interiors');
    expect(tester.takeException(), isNull);

    // Filter bottom sheet preserves category context and applies brand filter
    await tester.tap(find.byKey(const Key('cat_filter_btn')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Dalmia (1)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Show Products'));
    await tester.pumpAndSettle();
    expect(find.text('Dalmia DSP PPC Cement'), findsOneWidget);
    expect(find.text('UltraTech OPC 53 Cement'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'Split-pane category browser renders cleanly without overflow at 320x640, 390x844, and 800x1100',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();
    final catRepo = _SplitCategoriesRepo();
    final searchRepo = _SplitSearchRepo();
    final filterRepo = _SplitFilterRepo();

    for (final size in [
      const Size(320, 640),
      const Size(390, 844),
      const Size(800, 1100),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('split_size_${size.width}'),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(_TestSecureStorage()),
            homeRepositoryProvider.overrideWithValue(_StubHomeRepo()),
            categoriesRepositoryProvider.overrideWithValue(catRepo),
            searchRepositoryProvider.overrideWithValue(searchRepo),
            filterRepositoryProvider.overrideWithValue(filterRepo),
            initialLocationProvider
                .overrideWithValue('/categories/civil-interiors/cement'),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('category_split_left_rail')), findsOneWidget);
      expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.binding.setSurfaceSize(null);
  });
}
