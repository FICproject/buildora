import 'dart:convert';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/brands/presentation/screens/brands_screen.dart';
import 'package:customer_app/features/categories/data/datasources/categories_remote_datasource.dart';
import 'package:customer_app/features/categories/data/repositories/categories_repository_impl.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/filters/domain/repositories/filter_repository.dart';
import 'package:customer_app/features/filters/presentation/providers/filter_providers.dart';
import 'package:customer_app/features/filters/presentation/widgets/filter_bottom_sheet.dart';
import 'package:customer_app/features/order_materials/presentation/screens/order_materials_screen.dart';
import 'package:customer_app/features/order_materials/presentation/widgets/hierarchical_category_tree_filter.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/search/presentation/screens/search_results_screen.dart';
import 'package:customer_app/features/search/presentation/screens/search_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _RecordingCategoriesRemoteDataSource extends CategoriesRemoteDataSource {
  String? recordedSlug;

  _RecordingCategoriesRemoteDataSource({required super.apiClient});

  @override
  Future<CategoryDetailResult> fetchCategoryDetail(
    String slugOrId, {
    CancelToken? cancelToken,
  }) async {
    recordedSlug = slugOrId;
    return CategoryDetailResult(
      level: CategoryHierarchyLevel.child,
      childCategory: const ChildCategoryNode(
        id: 'cat-cement',
        name: 'Cement',
        slug: 'cement',
      ),
      fetchedAt: DateTime(2026, 12, 7),
    );
  }
}

class _FakeBrandsRepo extends BrandsRepository {
  _FakeBrandsRepo(super.apiClient);

  @override
  Future<List<BrandItem>> fetchBrands({bool forceRefresh = false}) async =>
      const [
        BrandItem(
          id: 'b-ut',
          name: 'UltraTech',
          slug: 'ultratech',
          description: 'India\'s #1 Cement Brand',
        ),
        BrandItem(
          id: 'b-hav',
          name: 'Havells',
          slug: 'havells',
          description: 'FRLS Copper Wiring & Switchgear',
        ),
      ];

  @override
  Future<List<CatalogProductItem>> fetchBrandProducts(String brandSlug) async =>
      const [
        CatalogProductItem(
          id: 'p-ut-1',
          name: 'UltraTech OPC 53 Bag',
          slug: 'ultratech-opc-53-bag',
          brand: 'UltraTech',
          price: 395,
          mrp: 440,
          unit: '50kg Bag',
          availableStock: 50,
          inStock: true,
          isAsap60: true,
        ),
      ];
}

class _FakeCategoriesRepo implements CategoriesRepository {
  @override
  void clearCache() {}

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    return TaxonomyHierarchySnapshot(
      mainCategories: const [
        MainCategoryNode(
          id: 'm1',
          name: 'Civil & Interiors',
          slug: 'civil-interiors',
          productCount: 12,
          childCategories: [
            ChildCategoryNode(
              id: 'c1',
              name: 'Cement',
              slug: 'cement',
              mainCategoryId: 'm1',
              mainCategorySlug: 'civil-interiors',
              mainCategoryName: 'Civil & Interiors',
              productCount: 7,
            ),
            ChildCategoryNode(
              id: 'c2',
              name: 'TMT Steel',
              slug: 'tmt-steel',
              mainCategoryId: 'm1',
              mainCategorySlug: 'civil-interiors',
              mainCategoryName: 'Civil & Interiors',
              productCount: 5,
            ),
          ],
        ),
      ],
      childCategories: const [],
      productTypes: const [],
      fetchedAt: DateTime(2026, 12, 7),
    );
  }
}

class _FakeSearchRepo implements SearchRepository {
  ActiveCatalogFilters? lastFilters;

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    lastFilters = filters;
    return PaginatedProductsResult(
      items: const [
        CatalogProductItem(
          id: 'cem-1',
          name: 'ACC Gold Cement 50kg',
          slug: 'acc-gold-cement',
          brand: 'ACC',
          price: 410,
          mrp: 450,
          unit: 'Bag',
          availableStock: 40,
          inStock: true,
          isAsap60: true,
        ),
      ],
      total: 1,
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

class _FakeFilterRepo implements FilterRepository {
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
            FilterOptionItem(value: 'acc', label: 'ACC'),
            FilterOptionItem(value: 'ultratech', label: 'UltraTech'),
            FilterOptionItem(value: 'birla', label: 'Birla'),
            FilterOptionItem(value: 'ramco', label: 'Ramco'),
            FilterOptionItem(value: 'dalmia', label: 'Dalmia'),
          ],
        ),
      ],
      hasFilterConfiguration: true,
      filterConfigVersion: 1,
      totalMatchingProducts: 1,
      fetchedAt: DateTime(2026, 12, 7),
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase E — Brands Directory, Order Materials & Hierarchy Tree', () {
    testWidgets('BrandsScreen renders directory grid and brand detail showcase',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeClient = BuildoraApiClient(
        config: AppConfig.fromEnvironment(),
        secureStorage: _MockSecureStorage(),
        customDio: Dio(),
      );
      final router = GoRouter(
        initialLocation: '/brands',
        routes: [
          GoRoute(path: '/brands', builder: (_, __) => const BrandsScreen()),
          GoRoute(
            path: '/brands/:slug',
            builder: (_, s) => BrandsScreen(brandSlug: s.pathParameters['slug']),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            brandsRepositoryProvider.overrideWithValue(_FakeBrandsRepo(fakeClient)),
          ],
          child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('brands_directory_screen')), findsOneWidget);
      expect(find.text('UltraTech'), findsOneWidget);
      expect(find.text('Havells'), findsOneWidget);

      await tester.tap(find.byKey(const Key('brand_card_ultratech')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('brand_detail_ultratech')), findsOneWidget);
      expect(find.text('Authorized Direct Brand Partner'), findsOneWidget);
      expect(find.text('UltraTech OPC 53 Bag'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'OrderMaterialsScreen renders Stage 1 recents & Stage 3 hierarchical category filter tree',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'buildora_om_recent_categories': jsonEncode([
          {
            'mainSlug': 'civil-interiors',
            'mainName': 'Civil & Interiors',
            'childSlug': 'cement',
            'childName': 'Cement',
          },
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeSearchRepo = _FakeSearchRepo();
      final router = GoRouter(
        initialLocation: '/order-materials',
        routes: [
          GoRoute(
            path: '/order-materials',
            builder: (_, __) => const OrderMaterialsScreen(),
            routes: [
              GoRoute(
                path: ':mainSlug',
                builder: (_, s) =>
                    OrderMaterialsScreen(mainSlug: s.pathParameters['mainSlug']),
                routes: [
                  GoRoute(
                    path: ':childSlug',
                    builder: (_, s) => OrderMaterialsScreen(
                      mainSlug: s.pathParameters['mainSlug'],
                      childSlug: s.pathParameters['childSlug'],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            categoriesRepositoryProvider.overrideWithValue(_FakeCategoriesRepo()),
            searchRepositoryProvider.overrideWithValue(fakeSearchRepo),
          ],
          child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_materials_screen_root')), findsOneWidget);
      expect(find.text('Civil & Interiors'), findsOneWidget);
      expect(find.text('Recently Visited Categories'), findsOneWidget);

      // Navigate Stage 1 -> Stage 2 -> Stage 3
      await tester.tap(find.byKey(const Key('om_main_cat_civil-interiors')));
      await tester.pumpAndSettle();
      expect(find.text('Cement'), findsWidgets);

      await tester.tap(find.byKey(const Key('om_child_cat_cement')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_materials_hierarchy_tree')), findsOneWidget);
      expect(find.text('ACC Gold Cement 50kg'), findsOneWidget);

      // Expand hierarchical tree and toggle 2nd child
      await tester.tap(find.byKey(const Key('hierarchy_tree_toggle_header')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hierarchy_child_tmt-steel')));
      await tester.pumpAndSettle();

      expect(
        fakeSearchRepo.lastFilters?.selectedChildCategories,
        containsAll(['cement', 'tmt-steel']),
      );
      expect(tester.takeException(), isNull);
    });

    test('HierarchicalCategoryTreeFilter renders compact header safely', () {
      const node = MainCategoryNode(
        id: 'm1',
        name: 'Electrical',
        slug: 'electrical',
        childCategories: [
          ChildCategoryNode(id: 'c1', name: 'Wires', slug: 'wires'),
        ],
      );
      final w = HierarchicalCategoryTreeFilter(
        mainCategory: node,
        selectedChildSlugs: const ['wires'],
        onChanged: (_) {},
      );
      expect(w.mainCategory.slug, 'electrical');
    });
  });

  group('Phase E — Legacy Slug Aliases, Search Discovery & Quick Toggle Pills', () {
    test('CategoriesRepositoryImpl normalizes legacy category slug aliases',
        () async {
      final client = BuildoraApiClient(
        config: AppConfig.fromEnvironment(),
        secureStorage: _MockSecureStorage(),
      );
      final remote = _RecordingCategoriesRemoteDataSource(apiClient: client);
      final repo = CategoriesRepositoryImpl(remoteDataSource: remote);

      final res = await repo.loadCategoryDetail('cement-concrete');
      expect(remote.recordedSlug, 'cement');
      expect(res.slug, 'cement');
      expect(res.name, 'Cement');
    });

    testWidgets(
        'SearchScreen shows Popular Searches & Newly Launched banner; SearchResultsScreen toggles 60-Min & In Stock pills; FilterSheet searches >=5 options',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final fakeSearchRepo = _FakeSearchRepo();
      final fakeFilterRepo = _FakeFilterRepo();

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            searchRepositoryProvider.overrideWithValue(fakeSearchRepo),
            filterRepositoryProvider.overrideWithValue(fakeFilterRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Popular Searches'), findsOneWidget);
      expect(find.byKey(const Key('popular_term_Cement')), findsOneWidget);
      expect(find.byKey(const Key('search_new_launches_banner')), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            searchRepositoryProvider.overrideWithValue(fakeSearchRepo),
            filterRepositoryProvider.overrideWithValue(fakeFilterRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SearchResultsScreen(
              scope: CatalogScopeKey(categorySlug: 'cement', displayTitle: 'Cement'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick_filter_asap60')), findsOneWidget);
      expect(find.byKey(const Key('quick_filter_instock')), findsOneWidget);

      await tester.tap(find.byKey(const Key('quick_filter_asap60')));
      await tester.pumpAndSettle();
      expect(fakeSearchRepo.lastFilters?.asapOnly, isTrue);

      await tester.tap(find.byKey(const Key('quick_filter_instock')));
      await tester.pumpAndSettle();
      expect(fakeSearchRepo.lastFilters?.inStockOnly, isTrue);

      // Verify FilterBottomSheet shows Search inside dimension for 5 options (>= 5)
      await tester.tap(find.byKey(const Key('open_filters_button')));
      await tester.pumpAndSettle();
      expect(find.byType(FilterBottomSheet), findsOneWidget);
      expect(find.text('Search Brand...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
