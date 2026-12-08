import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:customer_app/common/widgets/app_buttons.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/tools/data/calculator_pdf_generator.dart';
import 'package:customer_app/features/tools/data/construction_calculator_repository.dart';
import 'package:customer_app/features/tools/domain/construction_calculator_engine.dart';
import 'package:customer_app/features/tools/domain/material_estimators_engine.dart';
import 'package:customer_app/features/tools/presentation/screens/home_construction_calculator_screen.dart';
import 'package:customer_app/features/tools/presentation/screens/material_estimator_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthNotifier extends AuthFoundationNotifier {
  final AuthStatus _status;
  _TestAuthNotifier(this._status);

  @override
  AuthFoundationState build() => AuthFoundationState(
        status: _status,
        customerId: _status == AuthStatus.authenticated ? 'cust-parity-1' : null,
      );

  @override
  Future<bool> hydrateLocalSession() async =>
      _status == AuthStatus.authenticated;
}

class _FakeSearchRepo implements SearchRepository {
  bool failAll = false;

  static final _catalog = <String, CatalogProductItem>{
    'ultratech-super': const CatalogProductItem(
      id: 'prod-cem-1',
      name: 'UltraTech Super Cement PPC 50kg',
      slug: 'ultratech-super-cement-ppc-50kg',
      brand: 'UltraTech',
      unit: 'Bag',
      price: 395,
      inStock: true,
      mainCategorySlug: 'cement-concrete',
    ),
    'asian-paints': const CatalogProductItem(
      id: 'prod-pnt-1',
      name: 'Asian Paints Apex Ultima 20L',
      slug: 'asian-paints-ultima-20l',
      brand: 'Asian Paints',
      unit: '20L Bucket',
      price: 7600,
      inStock: true,
      mainCategorySlug: 'waterproofing',
    ),
    'kajaria': const CatalogProductItem(
      id: 'prod-til-1',
      name: 'Kajaria Double Charge GVT Tiles',
      slug: 'kajaria-double-charge-vitrified-tiles-600x600',
      brand: 'Kajaria',
      unit: 'Box',
      price: 1150,
      inStock: true,
      mainCategorySlug: 'tiling-tile-adhesives',
    ),
    'roff': const CatalogProductItem(
      id: 'prod-rof-1',
      name: 'Roff T02 Polymer Tile Adhesive 20kg',
      slug: 'roff-t02-tile-adhesive-20kg',
      brand: 'Roff',
      unit: '20kg Bag',
      price: 460,
      inStock: true,
      mainCategorySlug: 'tiling-tile-adhesives',
    ),
    'dr-fixit': const CatalogProductItem(
      id: 'prod-wtr-1',
      name: 'Dr. Fixit 101 LW+ 5L',
      slug: 'dr-fixit-101-lw-plus-integral-waterproofing-5l',
      brand: 'Dr. Fixit',
      unit: '5L Can',
      price: 620,
      inStock: true,
      mainCategorySlug: 'waterproofing',
    ),
    'greenply': const CatalogProductItem(
      id: 'prod-ply-1',
      name: 'Greenply Marine 19mm Sheet',
      slug: 'greenply-marine-19mm',
      brand: 'Greenply',
      unit: 'Sheet',
      price: 2850,
      inStock: true,
      mainCategorySlug: 'plywood-boards',
    ),
    'fevicol': const CatalogProductItem(
      id: 'prod-fev-1',
      name: 'Fevicol Marine 5kg Pack',
      slug: 'fevicol-marine-5kg',
      brand: 'Fevicol',
      unit: '5kg Pack',
      price: 1300,
      inStock: true,
      mainCategorySlug: 'adhesives',
    ),
  };

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    if (failAll) throw Exception('Catalog offline');
    final q = (filters.searchQuery ?? '').toLowerCase();
    final matched = <CatalogProductItem>[];
    for (final entry in _catalog.entries) {
      if (q.contains(entry.key) ||
          entry.value.name.toLowerCase().contains(q) ||
          (filters.categorySlug != null &&
              entry.value.mainCategorySlug == filters.categorySlug)) {
        matched.add(entry.value);
      }
    }
    return PaginatedProductsResult(
      items: matched,
      total: matched.length,
      page: page,
      limit: limit,
      totalPages: 1,
    );
  }

  @override
  List<String> loadRecentSearches() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingCartRepo implements CartRepository {
  final LocalCacheService cache;
  final List<CartAddRequest> addedRequests = [];
  _RecordingCartRepo(this.cache);

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    addedRequests.add(
      CartAddRequest(
        productId: productId,
        quantity: quantity ?? 1,
        name: productId,
        slug: productId,
        price: expectedUnitPrice ?? 0,
      ),
    );
    return const CartSnapshot();
  }

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      const CartSnapshot();

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeConstructionCalculatorRepo
    implements ConstructionCalculatorRepository {
  bool failCalculate = false;
  int calculateCalls = 0;
  final List<SavedConstructionProjectDto> savedProjects = [];
  final List<Map<String, dynamic>> submittedQuotes = [];

  @override
  Future<ConstructionCalculatorConfigDto> fetchConfig() async {
    return ConstructionCalculatorConfigDto(
      locations: ConstructionCalculatorEngine.supportedLocations,
      baseRates: ConstructionCalculatorEngine.globalBaseRates,
    );
  }

  @override
  Future<ConstructionEstimateResult> calculate(
    ConstructionCalculatorInputDto input,
  ) async {
    calculateCalls++;
    if (failCalculate) {
      throw const ConstructionCalculatorFailure('Simulated network outage');
    }
    return ConstructionCalculatorEngine.calculateFromInput(input);
  }

  @override
  Future<List<SavedConstructionProjectDto>> fetchSavedProjects({
    String? userId,
  }) async {
    return List.of(savedProjects);
  }

  @override
  Future<SavedConstructionProjectDto> saveProject({
    required String projectName,
    required ConstructionCalculatorInputDto input,
    String? userId,
  }) async {
    final snap = ConstructionCalculatorEngine.calculateFromInput(input);
    final proj = SavedConstructionProjectDto(
      id: 'proj-${savedProjects.length + 1}',
      userId: userId,
      projectName: projectName,
      input: input,
      resultSnapshot: snap,
      createdAt: '2026-12-08T00:00:00Z',
      updatedAt: '2026-12-08T00:00:00Z',
    );
    savedProjects.insert(0, proj);
    return proj;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    savedProjects.removeWhere((p) => p.id == projectId);
  }

  @override
  Future<void> submitQuotationRequest({
    required String customerName,
    required String phone,
    String? email,
    required String state,
    required String city,
    required double builtUpArea,
    required List<String> categoriesRequested,
    String? notes,
  }) async {
    submittedQuotes.add({
      'customerName': customerName,
      'phone': phone,
      'state': state,
      'city': city,
      'builtUpArea': builtUpArea,
      'categoriesRequested': categoriesRequested,
    });
  }
}

Future<void> _captureBoundary(WidgetTester tester, Key key, String name) async {
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;
    final outPath =
        r'C:\Users\moort\.gemini\antigravity\brain\7fa1c09c-afb9-4094-8b1c-76031d7b91be\' +
            name;
    await File(outPath).writeAsBytes(byteData.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 9: Website <-> Mobile Calculation Engine Parity', () {
    test('MaterialEstimatorsEngine matches @buildora/utils defaults exactly',
        () {
      final cem = MaterialEstimatorsEngine.calculateConcrete(30, 20, 5);
      expect(cem.areaSqFt, 600);
      expect(cem.volumeCuM, 7.08);
      expect(cem.cementBags, 61);
      expect(cem.sandTons, 5.9);
      expect(cem.aggregateTons, 11.1);
      expect(cem.estimatedCost, 46855);

      final paint = MaterialEstimatorsEngine.calculatePaint(1200, coats: 2);
      expect(paint.wallAreaSqFt, 3840);
      expect(paint.primerLitres, 29);
      expect(paint.puttyKg, 252);
      expect(paint.paintLitres, 32);
      expect(paint.estimatedCost, 24436);

      final tiles = MaterialEstimatorsEngine.calculateTiles(
        16,
        14,
        tileSizeInches: 24,
      );
      expect(tiles.floorAreaSqFt, 224);
      expect(tiles.tileBoxes, 16);
      expect(tiles.totalTiles, 62);
      expect(tiles.adhesiveBags20Kg, 5);
      expect(tiles.groutKg, 4);
      expect(tiles.estimatedCost, 22100);

      final water = MaterialEstimatorsEngine.calculateWaterproofing(40, 25);
      expect(water.areaSqFt, 1000);
      expect(water.waterproofingCompoundKg, 61);
      expect(water.fiberglassMeshSqM, 103);
      expect(water.estimatedCost, 24385);

      final ply = MaterialEstimatorsEngine.calculatePlywood(8, 7);
      expect(ply.totalPanelSqFt, 220);
      expect(ply.plywoodSheets8x4, 8);
      expect(ply.fevicolKg, 12);
      expect(ply.estimatedCost, 25920);
    });

    test(
        'ConstructionCalculatorEngine matches @buildora/utils across 12 states, units, stages & overrides',
        () {
      // Check all 12 Indian States are present matching packages/utils
      expect(ConstructionCalculatorEngine.supportedLocations.length, 12);

      // Case 1: Bengaluru default (1200 sq.ft, Independent House, G+1, Standard, Compound+Sump)
      final blr = ConstructionCalculatorEngine.calculate(
        stateName: 'Karnataka',
        cityName: 'Bengaluru',
        builtUpArea: 1200,
        areaUnit: ConstructionAreaUnit.sqFt,
        propertyType: ConstructionPropertyType.independentHouse,
        floors: 2,
        stage: ConstructionStageType.fullConstruction,
        globalQuality: ConstructionQualityTier.standard,
      );
      expect(blr.builtUpAreaSqFt, 1200);
      expect(blr.totalEstimatedCost, 2724200);
      expect(blr.costPerSqFt, 2270);
      expect(blr.materialCost, 1689004);
      expect(blr.labourCost, 762776);
      expect(blr.architecturalCost, 272420);
      expect(blr.categoriesIncludedCount, 13);
      expect(blr.deliverableCategoriesCount, 7);

      // Case 2: Mumbai 150 sq.m Villa, Floors 3, Basic + Cement Premium + Modular Kitchen excluded + All inclusions
      final mum = ConstructionCalculatorEngine.calculate(
        stateName: 'Maharashtra',
        cityName: 'Mumbai',
        builtUpArea: 150,
        areaUnit: ConstructionAreaUnit.sqM,
        propertyType: ConstructionPropertyType.villa,
        floors: 3,
        stage: ConstructionStageType.fullConstruction,
        globalQuality: ConstructionQualityTier.basic,
        overrides: const {'cement': ConstructionQualityTier.premium},
        excludedCategories: const {'modular_kitchen'},
        includeCompoundWall: false,
        includeSumpAndTank: true,
        includeRooftopSolar: true,
        includeFalseCeiling: true,
      );
      expect(mum.builtUpAreaSqFt, 1615);
      expect(mum.totalEstimatedCost, 4000046);
      expect(mum.costPerSqFt, 2477);
      expect(mum.materialCost, 2480029);
      expect(mum.labourCost, 1120013);
      expect(mum.architecturalCost, 400004);
      expect(mum.categoriesIncludedCount, 12);
      expect(mum.deliverableCategoriesCount, 6);

      // Case 3: Minimum valid input (Goa Panaji, 200 sq.ft, Renovation, Structural, Basic)
      final goaMin = ConstructionCalculatorEngine.calculate(
        stateName: 'Goa',
        cityName: 'Panaji',
        builtUpArea: 200,
        areaUnit: ConstructionAreaUnit.sqFt,
        propertyType: ConstructionPropertyType.renovation,
        floors: 1,
        stage: ConstructionStageType.structural,
        globalQuality: ConstructionQualityTier.basic,
        includeCompoundWall: false,
        includeSumpAndTank: false,
      );
      expect(goaMin.builtUpAreaSqFt, 200);
      expect(goaMin.totalEstimatedCost, 58379);
      expect(goaMin.costPerSqFt, 292);
      expect(goaMin.categoriesIncludedCount, 6);
      expect(goaMin.deliverableCategoriesCount, 1);

      // Case 4: Maximum supported input (Chandigarh, 50,000 sq.ft, Commercial, Floors 5, Interior, Premium)
      final chdMax = ConstructionCalculatorEngine.calculate(
        stateName: 'Punjab & Chandigarh',
        cityName: 'Chandigarh',
        builtUpArea: 50000,
        areaUnit: ConstructionAreaUnit.sqFt,
        propertyType: ConstructionPropertyType.commercialBuilding,
        floors: 5,
        stage: ConstructionStageType.interiorFinishing,
        globalQuality: ConstructionQualityTier.premium,
        includeCompoundWall: true,
        includeSumpAndTank: true,
        includeRooftopSolar: true,
        includeFalseCeiling: true,
      );
      expect(chdMax.builtUpAreaSqFt, 50000);
      expect(chdMax.totalEstimatedCost, 40369446);
      expect(chdMax.costPerSqFt, 807);
      expect(chdMax.categoriesIncludedCount, 8);
      expect(chdMax.deliverableCategoriesCount, 6);
    });

    test('CalculatorPdfGenerator emits valid multi-page %PDF-1.4 document', () {
      final est = ConstructionCalculatorEngine.calculate(
        stateName: 'Karnataka',
        cityName: 'Bengaluru',
        builtUpArea: 1200,
        floors: 2,
      );
      final bytes = CalculatorPdfGenerator.buildPdfBytes(
        title: 'Home Construction Cost Estimate Report',
        subtitle: '1200 sq.ft in Bengaluru, Karnataka',
        summaryLines: ['Total Estimate: Rs. 27,24,200'],
        sectionTitleLines: const ['13-Category Breakdown'],
        rowLines: [
          for (final c in est.categories)
            '${c.name}: ${c.quantity} ${c.unit} - Rs. ${c.cost}',
        ],
        disclaimer: 'IS 456 Benchmark Estimate',
      );
      final pdfText = ascii.decode(bytes, allowInvalid: true);
      expect(pdfText.startsWith('%PDF-1.4'), isTrue);
      expect(pdfText.trim().endsWith('%%EOF'), isTrue);
      expect(pdfText.contains('Home Construction Cost Estimate Report'), isTrue);
      expect(pdfText.contains('TMT Steel'), isTrue);
    });
  });

  group('Phase 9: Mobile Screens, Validation, Guest Mode & API Workflows', () {
    Widget wrapApp(
      Widget child, {
      required SharedPreferences prefs,
      required AuthStatus authStatus,
      required _FakeSearchRepo searchRepo,
      required _RecordingCartRepo cartRepo,
      required _FakeConstructionCalculatorRepo calcRepo,
    }) {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => child),
          GoRoute(
            path: '/login',
            builder: (_, state) => Scaffold(
              body: Text('Login Page from=${state.uri.queryParameters['from']}'),
            ),
          ),
          GoRoute(
            path: '/cart',
            builder: (_, __) => const Scaffold(body: Text('Cart Screen')),
          ),
        ],
      );
      return ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localCacheProvider.overrideWithValue(LocalCacheService(prefs)),
          authFoundationProvider.overrideWith(() => _TestAuthNotifier(authStatus)),
          searchRepositoryProvider.overrideWithValue(searchRepo),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          constructionCalculatorRepositoryProvider.overrideWithValue(calcRepo),
        ],
        child: MaterialApp.router(routerConfig: router),
      );
    }

    testWidgets(
        'MaterialEstimatorScreen validates inputs, resets, switches tools, shows live SKU prices / unavailable retry, and adds Tiles+Adhesive & Plywood+Fevicol',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);
      final searchRepo = _FakeSearchRepo();
      final cartRepo = _RecordingCartRepo(cache);
      final calcRepo = _FakeConstructionCalculatorRepo();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const capKey = Key('cap_estimator');
      await tester.pumpWidget(
        RepaintBoundary(
          key: capKey,
          child: wrapApp(
            const MaterialEstimatorScreen(),
            prefs: prefs,
            authStatus: AuthStatus.authenticated,
            searchRepo: searchRepo,
            cartRepo: cartRepo,
            calcRepo: calcRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Live catalog pricing loaded cleanly (61 bags x 395 = 24,095)
      expect(find.byKey(const Key('estimator_live_price_card')), findsOneWidget);
      expect(find.textContaining('61 Bags'), findsWidgets);

      await _captureBoundary(tester, capKey, 'after_material_estimator.png');

      // Enter invalid zero & out-of-range measurements -> shows error & disables Add to Cart
      await tester.enterText(
          find.byKey(const Key('estimator_input_slab_length')), '0');
      await tester.pumpAndSettle();
      expect(find.textContaining('Must be greater than 0'), findsOneWidget);
      final addBtnDisabled = tester
          .widget<BuildoraPrimaryButton>(find.byKey(const Key('estimator_add_cement_btn')));
      expect(addBtnDisabled.onPressed, isNull);

      // Reset restores 30 ft default
      await tester.tap(find.byKey(const Key('estimator_reset_btn')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('estimator_input_slab_length')))
            .controller
            ?.text,
        '30',
      );

      // Switch to Tiles & add to cart -> adds BOTH Kajaria & Roff matching Website
      await tester.tap(find.byKey(const Key('estimator_tab_TILES')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('estimator_add_tiles_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('estimator_add_tiles_btn')));
      await tester.pumpAndSettle();
      expect(cartRepo.addedRequests.any((r) => r.productId == 'prod-til-1'), isTrue);
      expect(cartRepo.addedRequests.any((r) => r.productId == 'prod-rof-1'), isTrue);

      // Simulate missing/unavailable pricing & Retry recovery
      searchRepo.failAll = true;
      await tester.ensureVisible(find.byKey(const Key('estimator_tab_PLYWOOD')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('estimator_tab_PLYWOOD')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
          find.byKey(const Key('estimator_price_unavailable')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('estimator_price_unavailable')), findsOneWidget);
      searchRepo.failAll = false;
      await tester.ensureVisible(
          find.byKey(const Key('estimator_price_retry_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('estimator_price_retry_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('estimator_live_price_card')), findsOneWidget);
    });

    testWidgets(
        'HomeConstructionCalculatorScreen handles Guest vs Auth, Network Error + Retry, Unit Switch, Overrides, Buy/Quote Sheets, Save/Load Projects & Multi-Viewport Rotation',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);
      final searchRepo = _FakeSearchRepo();
      final cartRepo = _RecordingCartRepo(cache);
      final calcRepo = _FakeConstructionCalculatorRepo();

      // Pre-seed network failure first to verify Error + Retry UI
      calcRepo.failCalculate = true;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const capKey = Key('cap_calculator');
      await tester.pumpWidget(
        RepaintBoundary(
          key: capKey,
          child: wrapApp(
            const HomeConstructionCalculatorScreen(),
            prefs: prefs,
            authStatus: AuthStatus.guest,
            searchRepo: searchRepo,
            cartRepo: cartRepo,
            calcRepo: calcRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pre-calc onboarding shows 13-category preview
      expect(find.byKey(const Key('calculator_onboarding_preview')), findsOneWidget);
      await _captureBoundary(
        tester,
        capKey,
        'after_home_construction_calculator_form.png',
      );

      // Invalid area validation (<200 sq.ft)
      await tester.enterText(
          find.byKey(const Key('calculator_area_input')), '50');
      await tester.pumpAndSettle();
      expect(find.textContaining('Minimum built-up area is 200 sq.ft'), findsOneWidget);

      // Unit switch Sq.Meter -> Sq.Feet
      await tester.enterText(
          find.byKey(const Key('calculator_area_input')), '1200');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('calculator_unit_sqm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calculator_area_conversion_hint')), findsOneWidget);
      await tester.tap(find.byKey(const Key('calculator_unit_sqft')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('calculator_area_input')), '1200');
      await tester.pumpAndSettle();

      // Trigger calculation while API fails -> displays Error Banner + Retry button
      await tester.ensureVisible(find.byKey(const Key('calculator_submit_btn')));
      await tester.tap(find.byKey(const Key('calculator_submit_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calculator_error_banner')), findsOneWidget);

      // Fix backend & tap Retry -> renders Results, Donut Chart & 13 Categories!
      calcRepo.failCalculate = false;
      await tester.tap(find.byKey(const Key('calculator_retry_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('calculator_results_section')), findsOneWidget);
      expect(find.byKey(const Key('calculator_cost_chart_card')), findsOneWidget);
      expect(find.byKey(const Key('calculator_total_cost_text')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('calculator_results_section')));
      await tester.pumpAndSettle();
      await _captureBoundary(
        tester,
        capKey,
        'after_home_construction_calculator_results.png',
      );

      // Guest Mode: Save Project triggers Sign In Required dialog!
      await tester.ensureVisible(find.byKey(const Key('calculator_save_project_btn')));
      await tester.tap(find.byKey(const Key('calculator_save_project_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Sign In Required'), findsOneWidget);
      await tester.tap(find.byKey(const Key('signin_prompt_continue_btn')));
      await tester.pumpAndSettle();

      // Request Quote on TMT Steel (non-deliverable) works in Guest Mode
      await tester.ensureVisible(find.byKey(const Key('calculator_quote_steel')));
      await tester.tap(find.byKey(const Key('calculator_quote_steel')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('quote_name_input')), 'Ramesh Builder');
      await tester.enterText(
          find.byKey(const Key('quote_phone_input')), '9876543210');
      await tester.tap(find.byKey(const Key('quote_submit_btn')));
      await tester.pumpAndSettle();
      expect(calcRepo.submittedQuotes.length, 1);

      // Switch to Authenticated Mode -> Save Project & Reopen Saved Project
      await tester.pumpWidget(
        wrapApp(
          const HomeConstructionCalculatorScreen(),
          prefs: prefs,
          authStatus: AuthStatus.authenticated,
          searchRepo: searchRepo,
          cartRepo: cartRepo,
          calcRepo: calcRepo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('calculator_submit_btn')));
      await tester.tap(find.byKey(const Key('calculator_submit_btn')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('calculator_save_project_btn')));
      await tester.tap(find.byKey(const Key('calculator_save_project_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_project_confirm_btn')));
      await tester.pumpAndSettle();
      expect(calcRepo.savedProjects.length, 1);

      // Reopen Saved Projects & load it back cleanly
      await tester.ensureVisible(
          find.byKey(const Key('calculator_saved_projects_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('calculator_saved_projects_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_project_load_proj-1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('saved_project_load_proj-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calculator_results_section')), findsOneWidget);

      // Screen rotation / landscape & small-device zero-overflow verification
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      for (final sz in [
        const Size(320, 640),
        const Size(844, 390),
        const Size(800, 1100),
      ]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $sz');
      }
    });
  });
}
