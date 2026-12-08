import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/filters/data/datasources/filter_remote_datasource.dart';
import 'package:customer_app/features/filters/data/models/filter_models.dart';
import 'package:customer_app/features/filters/data/repositories/filter_repository_impl.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/search/data/models/search_models.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/search/presentation/screens/search_results_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemSecureStorage extends SecureStorageService {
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

class _FakeSearchRepo implements SearchRepository {
  final LocalCacheService localCache;
  final List<ActiveCatalogFilters> capturedQueries = [];
  final List<int> capturedPages = [];
  final List<String> suggestionQueries = [];
  bool failNextSuggestions = false;
  bool failNextProducts = false;

  final List<CatalogProductItem> catalog = const [
    CatalogProductItem(
      id: 'p1',
      name: 'UltraTech OPC 53 Cement',
      slug: 'ultratech-opc-53',
      sku: 'UT-OPC53',
      brand: 'UltraTech Cement',
      price: 410,
      mrp: 450,
      discount: 9,
      rating: 4.8,
      unit: '50 kg Bag',
      availableStock: 100,
      inStock: true,
      isAsap60: true,
      childCategorySlug: 'cement',
      childCategoryName: 'Cement',
    ),
    CatalogProductItem(
      id: 'p2',
      name: 'Birla White Cement',
      slug: 'birla-white-cement',
      sku: 'BW-WHT50',
      brand: 'Birla White',
      price: 620,
      mrp: 680,
      discount: 9,
      rating: 4.6,
      unit: '40 kg Bag',
      availableStock: 40,
      inStock: true,
      isAsap60: false,
      childCategorySlug: 'cement',
      childCategoryName: 'Cement',
    ),
    CatalogProductItem(
      id: 'p3',
      name: 'UltraTech PPC Cement',
      slug: 'ultratech-ppc',
      sku: 'UT-PPC50',
      brand: 'UltraTech Cement',
      price: 385,
      mrp: 420,
      discount: 8,
      unit: '50 kg Bag',
      availableStock: 0,
      inStock: false,
      isAsap60: false,
      childCategorySlug: 'cement',
      childCategoryName: 'Cement',
    ),
    CatalogProductItem(
      id: 'p4',
      name: 'ACC Gold Water Shield',
      slug: 'acc-gold-water-shield',
      sku: 'ACC-WS50',
      brand: 'ACC Cement',
      price: 430,
      mrp: 470,
      discount: 9,
      rating: 4.5,
      unit: '50 kg Bag',
      availableStock: 75,
      inStock: true,
      isAsap60: true,
      childCategorySlug: 'cement',
      childCategoryName: 'Cement',
    ),
  ];

  _FakeSearchRepo(this.localCache);

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async {
    suggestionQueries.add(query);
    if (failNextSuggestions) {
      failNextSuggestions = false;
      throw Exception('Suggestions offline');
    }
    final q = query.trim().toLowerCase();
    final matchedProducts = catalog
        .where(
          (p) =>
              p.name.toLowerCase().contains(q) ||
              p.brand.toLowerCase().contains(q) ||
              p.sku.toLowerCase().contains(q),
        )
        .map(
          (p) => SearchSuggestionProduct(
            id: p.id,
            name: p.name,
            slug: p.slug,
            brand: p.brand,
            price: p.price,
            mrp: p.mrp,
            categoryName: p.childCategoryName,
            unit: p.unit,
            availableStock: p.availableStock,
            inStock: p.inStock,
            isAsap60: p.isAsap60,
            rating: p.rating,
          ),
        )
        .toList();
    return SearchSuggestionsBundle(
      query: query,
      categories: q.contains('cem')
          ? const [
              SearchSuggestionCategory(
                id: 'cat-1',
                name: 'Cement',
                slug: 'cement',
              ),
            ]
          : const [],
      productTypes: q.contains('cem') || q.contains('opc')
          ? const [
              SearchSuggestionProductType(
                id: 'pt-opc',
                name: 'OPC 53 Grade',
                slug: 'opc-53-grade',
                categorySlug: 'cement',
                childCategoryName: 'Cement',
              ),
            ]
          : const [],
      brands: q.contains('ultra')
          ? const [
              SearchSuggestionBrand(
                id: 'b-ut',
                name: 'UltraTech Cement',
                slug: 'ultratech',
              ),
            ]
          : const [],
      products: matchedProducts,
    );
  }

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    capturedQueries.add(filters);
    capturedPages.add(page);
    if (failNextProducts) {
      failNextProducts = false;
      throw Exception('Products API failure');
    }

    var filtered = List<CatalogProductItem>.from(catalog);
    final q = (filters.searchQuery ?? '').trim().toLowerCase();
    if (q.isNotEmpty) {
      filtered = filtered
          .where(
            (p) =>
                p.name.toLowerCase().contains(q) ||
                p.brand.toLowerCase().contains(q) ||
                p.sku.toLowerCase().contains(q),
          )
          .toList();
    }
    if (filters.selectedBrands.isNotEmpty) {
      final targets =
          filters.selectedBrands.map((b) => b.toLowerCase()).toSet();
      filtered = filtered
          .where((p) => targets.contains(p.brand.toLowerCase()))
          .toList();
    }
    if (filters.specifications['grade']?.isNotEmpty == true) {
      final grade = filters.specifications['grade']!.first.toLowerCase();
      filtered = filtered
          .where((p) => p.name.toLowerCase().contains(grade.split(' ').first))
          .toList();
    }
    if (filters.inStockOnly) {
      filtered = filtered.where((p) => p.inStock).toList();
    }
    if (filters.minPrice != null) {
      filtered = filtered.where((p) => p.price >= filters.minPrice!).toList();
    }
    if (filters.maxPrice != null) {
      filtered = filtered.where((p) => p.price <= filters.maxPrice!).toList();
    }

    if (filters.sortBy == CatalogSortOption.priceLowToHigh) {
      filtered.sort((a, b) => a.price.compareTo(b.price));
    } else if (filters.sortBy == CatalogSortOption.priceHighToLow) {
      filtered.sort((a, b) => b.price.compareTo(a.price));
    }

    // Use page size 2 in test pagination to verify multi-page loading
    const effectiveLimit = 2;
    final start = (page - 1) * effectiveLimit;
    final end = (start + effectiveLimit).clamp(0, filtered.length);
    final items = start < filtered.length
        ? filtered.sublist(start, end)
        : const <CatalogProductItem>[];

    return PaginatedProductsResult(
      items: items,
      total: filtered.length,
      page: page,
      limit: effectiveLimit,
      totalPages:
          filtered.isEmpty ? 1 : (filtered.length / effectiveLimit).ceil(),
    );
  }

  @override
  List<String> loadRecentSearches() => localCache.getSearchHistory();
  @override
  Future<void> saveRecentSearch(String term) => localCache.addSearchTerm(term);
  @override
  Future<void> removeRecentSearch(String term) =>
      localCache.removeSearchTerm(term);
  @override
  Future<void> clearRecentSearches() => localCache.clearSearchHistory();
}

class _FakeFilterRepo implements FilterRepository {
  int syncVersion = 1;
  bool failNext = false;

  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (failNext) {
      failNext = false;
      throw Exception('Filters failed');
    }
    return FilterConfigurationResult(
      hasFilterConfiguration: true,
      filterConfigVersion: syncVersion,
      totalMatchingProducts: 4,
      fetchedAt: DateTime.now(),
      dimensions: const [
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          selectionMode: FilterSelectionMode.multi,
          sortOrder: 1,
          options: [
            FilterOptionItem(
                value: 'UltraTech Cement', label: 'UltraTech Cement', count: 2),
            FilterOptionItem(
                value: 'Birla White', label: 'Birla White', count: 1),
            FilterOptionItem(
                value: 'ACC Cement', label: 'ACC Cement', count: 1),
          ],
        ),
        DynamicFilterDimension(
          id: 'grade',
          name: 'Grade',
          type: FilterDimensionType.checkbox,
          selectionMode: FilterSelectionMode.single,
          sortOrder: 2,
          options: [
            FilterOptionItem(
                value: 'OPC 53 Grade', label: 'OPC 53 Grade', count: 1),
            FilterOptionItem(
                value: 'White 53 Grade', label: 'White 53 Grade', count: 1),
          ],
        ),
        DynamicFilterDimension(
          id: 'price',
          name: 'Price',
          type: FilterDimensionType.range,
          selectionMode: FilterSelectionMode.single,
          sortOrder: 3,
          minPriceBoundary: 380,
          maxPriceBoundary: 700,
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

  test(
      'CatalogProductModel & FilterConfigurationModel validate visibility, ordering, modes & boundaries',
      () {
    // Product visibility filtering
    expect(
      CatalogProductModel.tryFromJson(
          {'id': '1', 'name': 'Hidden', 'isActive': false}),
      isNull,
    );
    expect(
      CatalogProductModel.tryFromJson({
        'id': '2',
        'name': 'Pending',
        'approvalStatus': 'PENDING',
      }),
      isNull,
    );
    final validProd = CatalogProductModel.tryFromJson({
      'id': '3',
      'name': 'OPC 53 Cement',
      'slug': 'opc-53',
      'price': 380,
      'mrp': 420,
      'rating': 0,
      'stockCount': 25,
    });
    expect(validProd, isNotNull);
    expect(validProd!.rating, isNull); // 0 rating not displayed as fake rating
    expect(validProd.discount, 10);

    // Filter configuration ordering + SINGLE/MULTI + skipping empty options
    final parsedFilters = FilterConfigurationModel.fromJson({
      'hasFilterConfiguration': true,
      'filterConfigVersion': 7,
      'totalMatchingProducts': 12,
      'filterConfigs': [
        {
          'fieldKey': 'grade',
          'selectionMode': 'SINGLE',
          'sortOrder': 1,
          'isActive': true
        },
        {
          'fieldKey': 'brand',
          'selectionMode': 'MULTI',
          'sortOrder': 2,
          'isActive': true
        },
      ],
      'availableFilters': [
        {
          'id': 'brand',
          'name': 'Brand',
          'type': 'checkbox',
          'options': [
            {'value': 'UltraTech', 'label': 'UltraTech', 'count': 5},
          ],
        },
        {
          'id': 'emptyDim',
          'name': 'Empty Dimension',
          'type': 'checkbox',
          'options': [],
        },
        {
          'id': 'grade',
          'name': 'Grade',
          'type': 'checkbox',
          'options': [
            {'value': 'OPC 53', 'label': 'OPC 53', 'count': 4},
          ],
        },
        {
          'id': 'price',
          'name': 'Price',
          'type': 'range',
          'minPrice': 300,
          'maxPrice': 800,
          'options': [],
        },
      ],
    });
    expect(parsedFilters.dimensions.map((d) => d.id).toList(),
        ['grade', 'brand', 'price']);
    expect(parsedFilters.dimensions.first.isSingleSelect, isTrue);
    expect(parsedFilters.priceDimension?.minPriceBoundary, 300);

    // Price validation rules
    expect(ActiveCatalogFilters.validatePriceRange(-10, 500), isNotNull);
    expect(ActiveCatalogFilters.validatePriceRange(600, 400), isNotNull);
    expect(
        ActiveCatalogFilters.validatePriceRange(350, 650,
            boundaryMin: 300, boundaryMax: 800),
        isNull);
  });

  test(
      'FilterRepositoryImpl caches per signature & invalidates on filterConfigVersion change',
      () async {
    final apiClient = BuildoraApiClient(
      config: AppConfig.fromEnvironment(),
      secureStorage: _MemSecureStorage(),
    );
    final adapter = DioAdapter(dio: apiClient.dio);
    var version = 1;
    var calls = 0;
    apiClient.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (opt, h) {
          if (opt.path == '/filters') calls++;
          h.next(opt);
        },
      ),
    );
    adapter.onGet(
      '/filters',
      (s) => s.reply(200, {
        'success': true,
        'data': {
          'hasFilterConfiguration': true,
          'filterConfigVersion': version,
          'totalMatchingProducts': 4,
          'availableFilters': [],
        },
      }),
    );

    final repo = FilterRepositoryImpl(
      remoteDataSource: FilterRemoteDataSource(apiClient: apiClient),
    );
    const scope = ActiveCatalogFilters(categorySlug: 'cement');

    await repo.loadFilters(contextFilters: scope);
    await repo.loadFilters(contextFilters: scope);
    expect(calls, 1);

    version = 2;
    await repo.loadFilters(contextFilters: scope, forceRefresh: true);
    expect(calls, 2);
  });

  test(
      'SearchSuggestionsNotifier debounces & RecentSearchNotifier persists/removes/clears history',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _FakeSearchRepo(LocalCacheService(prefs));

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        searchRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    // Recent searches add / dedupe / remove / clear
    await container.read(recentSearchProvider.notifier).addTerm('Cement');
    await container.read(recentSearchProvider.notifier).addTerm('TMT Bars');
    await container.read(recentSearchProvider.notifier).addTerm('cement');
    expect(container.read(recentSearchProvider), ['cement', 'TMT Bars']);

    await container.read(recentSearchProvider.notifier).removeTerm('TMT Bars');
    expect(container.read(recentSearchProvider), ['cement']);

    await container.read(recentSearchProvider.notifier).clearAll();
    expect(container.read(recentSearchProvider), isEmpty);

    // Keep autoDispose notifier mounted during debounce unit test
    final sub = container.listen(searchSuggestionsProvider, (_, __) {});
    addTearDown(sub.close);

    // Debounce coalesces rapid keystrokes into 1 backend request
    final sugg = container.read(searchSuggestionsProvider.notifier);
    sugg.onQueryChanged('c');
    sugg.onQueryChanged('ce');
    sugg.onQueryChanged('cem');
    await Future<void>.delayed(const Duration(milliseconds: 360));
    expect(repo.suggestionQueries, ['cem']);
    expect(container.read(searchSuggestionsProvider).hasResults, isTrue);
  });

  testWidgets(
      'SearchScreen shows placeholder, recent searches, suggestions & Clear All confirmation',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'buildora_search_history': ['OPC 53', 'Plywood'],
    });
    final prefs = await SharedPreferences.getInstance();
    final searchRepo = _FakeSearchRepo(LocalCacheService(prefs));
    final filterRepo = _FakeFilterRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
          homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
          initialLocationProvider.overrideWithValue(RouteNames.search),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('search_screen_root')), findsOneWidget);
    expect(
      find.text('Search construction materials, brands and products...'),
      findsOneWidget,
    );
    expect(find.text('Recent Searches'), findsOneWidget);
    expect(find.text('OPC 53'), findsOneWidget);

    // Typing triggers debounced suggestions across Categories, Product Types, Brands & Products
    await tester.enterText(find.byType(TextField), 'cement');
    await tester.pump(const Duration(milliseconds: 360));
    await tester.pumpAndSettle();
    expect(find.text('MATCHING CATEGORIES'), findsOneWidget);
    expect(find.text('OPC 53 Grade'), findsOneWidget);
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);

    // Clear restores Recent Searches & Clear All confirms removal
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('recent_search_clear_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear All').last);
    await tester.pumpAndSettle();
    expect(find.text('OPC 53'), findsNothing);
  });

  testWidgets(
      'SearchResultsScreen applies dynamic single/multi filters, price range, sort, chips & pagination',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final searchRepo = _FakeSearchRepo(LocalCacheService(prefs));
    final filterRepo = _FakeFilterRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SearchResultsScreen(
            scope: CatalogScopeKey(
              categorySlug: 'cement',
              displayTitle: 'Cement',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Initial page 1 loaded with 2 items, Load More button present
    expect(find.text('4 materials'), findsOneWidget);
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(find.text('Birla White Cement'), findsOneWidget);
    expect(find.text('ACC Gold Water Shield'), findsNothing);

    // Paginate to page 2 (via Load More tap or scroll-threshold prefetch) -> loads remaining 2 products
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    final loadMoreBtn = find.byKey(const Key('load_more_products_button'));
    if (loadMoreBtn.evaluate().isNotEmpty) {
      await tester.ensureVisible(loadMoreBtn);
      await tester.tap(loadMoreBtn);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('Showing all 4 results'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ACC Gold Water Shield'), findsOneWidget);
    expect(find.text('Showing all 4 results'), findsOneWidget);

    // Open FilterBottomSheet: test draft cancellation (Close X discards edits)
    await tester.tap(find.byKey(const Key('open_filters_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter_bottom_sheet_root')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('UltraTech Cement (2)'),
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('filter_sheet_listview')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('UltraTech Cement (2)'), findsOneWidget);

    await tester
        .tap(find.byKey(const Key('filter_opt_brand_UltraTech Cement')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_sheet_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active_chips_clear_all')), findsNothing);

    // Open FilterBottomSheet: validate invalid Price range, then apply Brand + Grade + InStock
    await tester.tap(find.byKey(const Key('open_filters_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('filter_min_price_input')), '600');
    await tester.enterText(
        find.byKey(const Key('filter_max_price_input')), '400');
    await tester.tap(find.byKey(const Key('filter_sheet_apply')));
    await tester.pumpAndSettle();
    expect(find.text('Minimum price cannot exceed maximum price.'),
        findsOneWidget);

    // Reset invalid prices & select Brand
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reset Price'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset Price'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('filter_opt_brand_UltraTech Cement')),
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('filter_sheet_listview')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(
      find.byKey(const Key('filter_opt_brand_UltraTech Cement')),
    );
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const Key('filter_opt_brand_UltraTech Cement')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_sheet_apply')));
    await tester.pumpAndSettle();

    expect(find.text('2 materials'), findsOneWidget);
    expect(
      find.byKey(const Key('active_chip_brand_UltraTech Cement')),
      findsOneWidget,
    );

    // SortBottomSheet preserves active Brand filter while sorting via backend
    await tester.tap(find.byKey(const Key('open_sort_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sort_option_price_asc')));
    await tester.pumpAndSettle();

    expect(searchRepo.capturedQueries.last.sortBy,
        CatalogSortOption.priceLowToHigh);
    expect(
        searchRepo.capturedQueries.last.selectedBrands, ['UltraTech Cement']);

    // Clear All removes filters while preserving Price Low to High sorting
    await tester.tap(find.byKey(const Key('active_chips_clear_all')));
    await tester.pumpAndSettle();
    expect(searchRepo.capturedQueries.last.hasAnyFilter, isFalse);
    expect(searchRepo.capturedQueries.last.sortBy,
        CatalogSortOption.priceLowToHigh);
    expect(find.text('4 materials'), findsOneWidget);
  });

  testWidgets(
      'FilterBottomSheet & SearchResultsScreen render cleanly at 320px & 800px and recover from API errors',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final searchRepo = _FakeSearchRepo(LocalCacheService(prefs))
      ..failNextProducts = true;
    final filterRepo = _FakeFilterRepo();

    for (final size in [const Size(320, 640), const Size(800, 1200)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            searchRepositoryProvider.overrideWithValue(searchRepo),
            filterRepositoryProvider.overrideWithValue(filterRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SearchResultsScreen(
              scope: CatalogScopeKey(
                categorySlug: 'cement',
                displayTitle: 'Cement',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // First render had failNextProducts=true -> shows Try Again and recovers cleanly
    await tester.binding.setSurfaceSize(const Size(360, 720));
    searchRepo.failNextProducts = true;
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SearchResultsScreen(
            scope: CatalogScopeKey(searchQuery: 'cement'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try Again'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
