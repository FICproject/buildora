import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/categories/data/datasources/categories_remote_datasource.dart';
import 'package:customer_app/features/categories/data/models/category_models.dart';
import 'package:customer_app/features/categories/data/repositories/categories_repository_impl.dart';
import 'package:customer_app/features/categories/domain/entities/category_entities.dart';
import 'package:customer_app/features/categories/domain/repositories/categories_repository.dart';
import 'package:customer_app/features/categories/presentation/providers/category_providers.dart';
import 'package:customer_app/features/categories/presentation/screens/categories_screen.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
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

class _TestSecureStorage extends SecureStorageService {
  String? _accessToken;
  String? _refreshToken;
  String? _userJson;

  @override
  Future<String?> getAccessToken() async => _accessToken;

  @override
  Future<String?> getRefreshToken() async => _refreshToken;

  @override
  Future<String?> getUserJson() async => _userJson;

  @override
  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    if (userJson != null) _userJson = userJson;
  }

  @override
  Future<void> saveAccessToken(String token) async => _accessToken = token;

  @override
  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    _userJson = null;
  }
}

class _StubHomeRepo implements HomeRepository {
  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners({
    CancelToken? cancelToken,
  }) async =>
      (banners: const <HomeBanner>[], storeCity: 'Bengaluru');

  @override
  Future<
      ({
        List<HomeCategory> exploreCategories,
        List<HomeCategory> quickCategories,
      })> loadCategories({CancelToken? cancelToken}) async => (
        quickCategories: const [
          HomeCategory(
            id: 'mc-1',
            name: 'Civil & Interiors',
            slug: 'civil-and-interiors',
            sortOrder: 1,
          ),
        ],
        exploreCategories: const [
          HomeCategory(
            id: 'cat-1',
            name: 'Cement',
            slug: 'cement',
            productCount: 4,
            sortOrder: 1,
          ),
        ],
      );

  @override
  Future<({List<HomeProduct> dealProducts, List<HomeDealOffer> offers})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[]
          );

  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation({
    CancelToken? cancelToken,
  }) async =>
      null;

  @override
  Future<
      ({
        List<HomeNewLaunchCollection> collections,
        List<HomeProduct> newLaunchProducts,
      })> loadNewLaunches({CancelToken? cancelToken}) async => (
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

Map<String, dynamic> _sampleTaxonomyPayload() {
  return <String, dynamic>{
    'mainCategories': [
      {
        'id': 'mc-2',
        'name': 'MEP & Lighting',
        'slug': 'mep-lighting',
        'description': 'Electrical cables, conduits & lighting.',
        'sortOrder': 2,
        'productCount': 8,
        'showInNavigation': true,
        'isActive': true,
      },
      {
        'id': 'mc-1',
        'name': 'Civil & Interiors',
        'slug': 'civil-and-interiors',
        'description': 'Core structural cement, steel & interiors.',
        'sortOrder': 1,
        'productCount': 14,
        'showInNavigation': true,
        'isActive': true,
      },
      {
        'id': 'mc-inactive',
        'name': 'Archived Seasonal',
        'slug': 'archived-seasonal',
        'sortOrder': 3,
        'productCount': 5,
        'showInNavigation': true,
        'isActive': false,
      },
      {
        'id': 'mc-hidden-nav',
        'name': 'Hidden Main Category',
        'slug': 'hidden-main',
        'sortOrder': 4,
        'productCount': 2,
        'showInNavigation': false,
        'isActive': true,
      },
    ],
    'childCategories': [
      {
        'id': 'cat-2',
        'name': 'TMT Steel Bars',
        'slug': 'steel-tmt',
        'description': 'High-ductility Fe550D construction rebars.',
        'sortOrder': 2,
        'productCount': 0, // Zero count -> UI should omit count badge cleanly
        'mainCategoryId': 'mc-1',
        'mainCategorySlug': 'civil-and-interiors',
        'mainCategoryName': 'Civil & Interiors',
        'isActive': true,
      },
      {
        'id': 'cat-1',
        'name': 'Cement',
        'slug': 'cement',
        'description': 'OPC 53, PPC & waterproof grey cements.',
        'sortOrder': 1,
        'productCount': 4,
        'mainCategoryId': 'mc-1',
        'mainCategorySlug': 'civil-and-interiors',
        'mainCategoryName': 'Civil & Interiors',
        'isActive': true,
      },
      {
        'id': 'cat-inactive',
        'name': 'Inactive Bricks',
        'slug': 'inactive-bricks',
        'sortOrder': 3,
        'productCount': 9,
        'mainCategoryId': 'mc-1',
        'isActive': false,
      },
      {
        'id': 'cat-orphan-inactive-main',
        'name': 'Orphan Seasonal Tool',
        'slug': 'orphan-tool',
        'sortOrder': 4,
        'productCount': 3,
        'mainCategoryId': 'mc-inactive',
        'isActive': true,
      },
      {
        'id': 'cat-3',
        'name': 'Electrical Wires',
        'slug': 'electrical-wires',
        'description': 'FR & FRLS copper armoured house wires.',
        'sortOrder': 1,
        'productCount': 6,
        'mainCategoryId': 'mc-2',
        'mainCategorySlug': 'mep-lighting',
        'mainCategoryName': 'MEP & Lighting',
        'isActive': true,
      },
    ],
    'productTypes': [
      {
        'id': 'sub-civ-cem-ppc',
        'name': 'PPC Blended Cement',
        'slug': 'ppc-cement',
        'childCategoryId': 'cat-1',
        'categorySlug': 'cement',
        'sortOrder': 2,
        'productCount': 1,
        'isActive': true,
      },
      {
        'id': 'sub-civ-cem-opc',
        'name': 'OPC 53 Grade Cement',
        'slug': 'opc-53-cement',
        'childCategoryId': 'cat-1',
        'categorySlug': 'cement',
        'sortOrder': 1,
        'productCount': 3,
        'isActive': true,
      },
      {
        'id': 'sub-inactive',
        'name': 'Discontinued Slag Cement',
        'slug': 'slag-cement',
        'childCategoryId': 'cat-1',
        'categorySlug': 'cement',
        'sortOrder': 3,
        'productCount': 2,
        'isActive': false,
      },
      {
        'id': 'sub-under-inactive-child',
        'name': 'Clay Brick Type A',
        'slug': 'clay-brick-a',
        'childCategoryId': 'cat-inactive',
        'sortOrder': 1,
        'productCount': 4,
        'isActive': true,
      },
    ],
  };
}

class _FakeCategoriesRepo implements CategoriesRepository {
  int taxonomyFetchCount = 0;
  int detailFetchCount = 0;
  TaxonomyHierarchySnapshot snapshot =
      TaxonomyParser.fromJson(_sampleTaxonomyPayload());

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    taxonomyFetchCount++;
    return snapshot;
  }

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    detailFetchCount++;
    final key = slugOrId.trim().toLowerCase();
    if (key == 'inactive-category') {
      throw const CategoryUnavailableException(slugOrId: 'inactive-category');
    }

    final main = snapshot.findMainByIdOrSlug(key);
    if (main != null) {
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.main,
        mainCategory: main,
        childCategories: main.childCategories,
        fetchedAt: DateTime.now(),
      );
    }

    final child = snapshot.findChildByIdOrSlug(key);
    if (child != null) {
      final parent = snapshot.findMainByIdOrSlug(child.mainCategoryId);
      return CategoryDetailResult(
        level: CategoryHierarchyLevel.child,
        mainCategory: parent,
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test(
      'TaxonomyParser filters inactive hierarchies, sorts deterministically & attaches product types',
      () {
    final snapshot = TaxonomyParser.fromJson(_sampleTaxonomyPayload());

    // Only active showInNavigation Main Categories ordered by sortOrder (mc-1 then mc-2)
    expect(snapshot.mainCategories.map((m) => m.id).toList(), ['mc-1', 'mc-2']);

    // Inactive child, inactive-parent child, and hidden-main excluded
    expect(
      snapshot.childCategories.map((c) => c.id).toList(),
      ['cat-1', 'cat-3', 'cat-2'],
    );

    final civilMain = snapshot.mainCategories.first;
    expect(civilMain.childCategories.map((c) => c.id).toList(),
        ['cat-1', 'cat-2']);

    final cementChild = civilMain.childCategories.first;
    expect(cementChild.productCount, 4);
    expect(cementChild.hasProducts, isTrue);
    expect(
      cementChild.productTypes.map((p) => p.id).toList(),
      ['sub-civ-cem-opc', 'sub-civ-cem-ppc'],
    );

    final steelChild = civilMain.childCategories[1];
    expect(steelChild.productCount, 0);
    expect(steelChild.hasProducts, isFalse);

    // Inactive product type & product type under inactive child excluded
    expect(
      snapshot.productTypes.map((p) => p.id).toList(),
      ['sub-civ-cem-opc', 'sub-civ-cem-ppc'],
    );
  });

  test(
      'CategoriesRepositoryImpl caches taxonomy & deduplicates concurrent requests',
      () async {
    final config = AppConfig.fromEnvironment();
    final apiClient = BuildoraApiClient(
      config: config,
      secureStorage: _TestSecureStorage(),
    );
    final adapter = DioAdapter(dio: apiClient.dio);
    var hits = 0;
    apiClient.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/taxonomy') {
            hits++;
          }
          handler.next(options);
        },
      ),
    );

    adapter.onGet(
      '/taxonomy',
      (server) {
        server.reply(200, {'success': true, 'data': _sampleTaxonomyPayload()});
      },
    );
    adapter.onGet(
      '/categories/cement',
      (server) {
        server.reply(200, {
          'success': true,
          'level': 'CHILD',
          'data': {
            'id': 'cat-1',
            'name': 'Cement',
            'slug': 'cement',
            'productCount': 4,
            'mainCategory': {
              'id': 'mc-1',
              'name': 'Civil & Interiors',
              'slug': 'civil-and-interiors',
              'isActive': true,
            },
            'subcategories': [
              {
                'id': 'sub-civ-cem-opc',
                'name': 'OPC 53 Grade Cement',
                'slug': 'opc-53-cement',
                'productCount': 3,
                'isActive': true,
              },
            ],
          },
        });
      },
    );
    adapter.onGet(
      '/categories/missing-cat',
      (server) {
        server.reply(404, {'message': 'Category missing-cat is unavailable.'});
      },
    );

    final repo = CategoriesRepositoryImpl(
      remoteDataSource: CategoriesRemoteDataSource(apiClient: apiClient),
    );

    // Simultaneous loads coalesce into 1 network call
    final concurrent = await Future.wait([
      repo.loadTaxonomy(),
      repo.loadTaxonomy(),
    ]);
    expect(hits, 1);
    expect(concurrent[0].mainCategories.length, 2);

    // Cached load skips network
    await repo.loadTaxonomy();
    expect(hits, 1);

    // Force refresh triggers new fetch
    await repo.loadTaxonomy(forceRefresh: true);
    expect(hits, 2);

    // Category detail resolves CHILD level & handles 404 via CategoryUnavailableException
    final cement = await repo.loadCategoryDetail('cement');
    expect(cement.level, CategoryHierarchyLevel.child);
    expect(cement.mainCategory?.slug, 'civil-and-interiors');
    expect(cement.productTypes.length, 1);

    expect(
      () => repo.loadCategoryDetail('missing-cat'),
      throwsA(isA<CategoryUnavailableException>()),
    );
  });

  testWidgets(
      'CategoriesScreen renders Main Categories, switches Child Categories & searches all levels',
      (tester) async {
    final repo = _FakeCategoriesRepo();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          categoriesRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CategoriesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Main Categories displayed; inactive & hidden excluded
    expect(find.text('Civil & Interiors'), findsWidgets);
    expect(find.text('MEP & Lighting'), findsOneWidget);
    expect(find.text('Archived Seasonal'), findsNothing);
    expect(find.text('Hidden Main Category'), findsNothing);

    // Default selected Main Category shows Cement (4 items) and TMT Steel Bars (0 count omitted)
    expect(find.text('Cement'), findsOneWidget);
    expect(find.text('TMT Steel Bars'), findsOneWidget);
    expect(find.text('4 items'), findsOneWidget);
    expect(find.text('0 items'), findsNothing);

    // Switching Main Category updates active child grid
    await tester.tap(find.byKey(const Key('main_cat_rail_mep-lighting')));
    await tester.pumpAndSettle();
    expect(find.text('Electrical Wires'), findsOneWidget);
    expect(find.text('6 items'), findsOneWidget);

    // Search filters across Product Types with parent hierarchy breadcrumb preserved
    await tester.enterText(find.byType(TextField), 'OPC 53');
    await tester.pumpAndSettle();
    expect(find.text('OPC 53 Grade Cement'), findsOneWidget);
    expect(find.text('Civil & Interiors • Cement'), findsOneWidget);

    // Empty search displays no-match empty state + Clear button
    await tester.enterText(find.byType(TextField), 'NonexistentXYZ');
    await tester.pumpAndSettle();
    expect(find.text('No matching categories'), findsOneWidget);

    await tester.tap(find.text('Clear Search'));
    await tester.pumpAndSettle();
    expect(find.text('Electrical Wires'), findsOneWidget);
  });

  testWidgets(
      'Guest & Auth flow: Home -> Categories -> Child Detail -> Product Type -> /products -> Back & Unavailable state',
      (tester) async {
    final repo = _FakeCategoriesRepo();
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_TestSecureStorage()),
          homeRepositoryProvider.overrideWithValue(_StubHomeRepo()),
          categoriesRepositoryProvider.overrideWithValue(repo),
          initialLocationProvider.overrideWithValue(RouteNames.home),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap bottom navigation Categories tab as Guest
    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('categories_screen_root')), findsOneWidget);

    // Switch Main Category to Civil & Interiors and open Cement detail screen
    await tester
        .tap(find.byKey(const Key('main_cat_rail_civil-and-interiors')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('child_cat_card_cement')));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const Key('category_detail_screen_cement')), findsOneWidget);
    expect(find.text('OPC 53, PPC & waterproof grey cements.'), findsOneWidget);
    expect(find.text('OPC 53 Grade Cement'), findsOneWidget);

    // Tap nested Product Type -> navigates to /products (`SearchResultsScreen`)
    await tester.tap(find.byKey(const Key('product_type_opc-53-cement')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('search_results_screen_root')), findsOneWidget);
    expect(find.text('OPC 53 Grade Cement'), findsWidgets);

    // Pop back to Cement detail, then back to Categories tab (state preserved)
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
        find.byKey(const Key('category_detail_screen_cement')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('categories_screen_root')), findsOneWidget);

    // Verify authenticated flow works cleanly as well
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('categories_screen_root'))),
    );
    await container
        .read(authFoundationProvider.notifier)
        .saveAuthenticatedSession(
          accessToken: 'jwt-access',
          refreshToken: 'jwt-refresh',
        );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('categories_screen_root')), findsOneWidget);
  });

  testWidgets(
      'CategoryDetailScreen shows friendly recovery on inactive/404 category and renders cleanly at 320px & 800px',
      (tester) async {
    final repo = _FakeCategoriesRepo();
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();

    // Responsive check on CategoriesScreen at 320x640 (compact strip) & 800x1200 (split rail)
    for (final size in [const Size(320, 640), const Size(800, 1200)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            categoriesRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CategoriesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('categories_screen_root')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    // Inactive / 404 category recovery view
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          homeRepositoryProvider.overrideWithValue(_StubHomeRepo()),
          categoriesRepositoryProvider.overrideWithValue(repo),
          initialLocationProvider
              .overrideWithValue('/categories/inactive-category'),
        ],
        child: const BuildoraCustomerApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Category Unavailable'), findsOneWidget);
    expect(find.text('Browse All Categories'), findsOneWidget);

    await tester.tap(find.text('Browse All Categories'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('categories_screen_root')), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
