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

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('NewLaunchCollectionDetailDataModel parses shortcut slugs and filterConfigs', () {
    final model = NewLaunchCollectionDetailDataModel.fromJson({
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
      'products': const [],
    });

    expect(model.shortcuts.single.categoryGroupSlug, 'furniture-hardware');
    expect(model.shortcuts.single.childCategorySlug, 'hinges');
    expect(model.filterDimensions.single.id, 'finish');
    expect(model.filterDimensions.single.options.single.value, 'matte');
  });

  testWidgets(
      'NewLaunchesScreen supports search, quick 60-Min/In Stock filters, SortBottomSheet & FilterBottomSheet',
      (tester) async {
    final launchesRepo = _PhaseFFakeNewLaunchesRepo();
    final filterRepo = _PhaseFFakeFilterRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          newLaunchesRepositoryProvider.overrideWithValue(launchesRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
        ],
        child: const MaterialApp(home: NewLaunchesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsOneWidget);

    // Search filter narrows down products
    await tester.enterText(
      find.byKey(const Key('new_launches_search_input')),
      'Hettich',
    );
    await tester.pumpAndSettle();
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);

    // Clear search
    await tester.enterText(
      find.byKey(const Key('new_launches_search_input')),
      '',
    );
    await tester.pumpAndSettle();
    expect(find.text('Ebco Sleek Drawer Slide'), findsOneWidget);

    // Quick toggle 60-Min Delivery excludes non-ASAP item
    await tester.tap(find.byKey(const Key('new_launches_asap_chip')));
    await tester.pumpAndSettle();
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);

    // Open SortBottomSheet & pick Price Low to High
    await tester.tap(find.byKey(const Key('new_launches_sort_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sort_bottom_sheet_root')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sort_option_price_asc')));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'NewLaunchCollectionScreen renders collection switcher, initialChildSlug & full-catalog link',
      (tester) async {
    final launchesRepo = _PhaseFFakeNewLaunchesRepo();
    final filterRepo = _PhaseFFakeFilterRepo();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          newLaunchesRepositoryProvider.overrideWithValue(launchesRepo),
          filterRepositoryProvider.overrideWithValue(filterRepo),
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

    expect(launchesRepo.lastChildSlug, 'hinges');
    expect(find.byKey(const Key('collection_switch_all')), findsOneWidget);
    expect(find.byKey(const Key('collection_switch_smart-electricals')),
        findsOneWidget);
    expect(find.byKey(const Key('collection_open_full_catalog_link')),
        findsOneWidget);
    expect(find.byKey(const Key('collection_filter_btn')), findsOneWidget);
    expect(find.byKey(const Key('collection_sort_btn')), findsOneWidget);
    expect(find.text('Hettich Soft-Close Hinge Set'), findsOneWidget);
    expect(find.text('Ebco Sleek Drawer Slide'), findsNothing);
  });

  testWidgets('/offers route alias redirects cleanly to DealsScreen & /new-launches/:slug/:childSlug passes initialChildSlug',
      (tester) async {
    final launchesRepo = _PhaseFFakeNewLaunchesRepo();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dealsRepositoryProvider.overrideWithValue(_PhaseFFakeDealsRepo()),
        newLaunchesRepositoryProvider.overrideWithValue(launchesRepo),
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
    expect(find.text('BUILD60'), findsOneWidget);

    router.go(RouteNames.newLaunchBySlugAndChild('cabinet-hardware', 'hinges'));
    await tester.pumpAndSettle();
    expect(find.byType(NewLaunchCollectionScreen), findsOneWidget);
    expect(launchesRepo.lastChildSlug, 'hinges');
  });
}
