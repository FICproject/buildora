import 'package:customer_app/common/widgets/product_card.dart';
import 'package:customer_app/features/cart/presentation/widgets/quick_variant_picker_sheet.dart';
import 'package:customer_app/features/compare/presentation/screens/compare_screen.dart';
import 'package:customer_app/features/home/data/models/home_models.dart';
import 'package:customer_app/features/products/domain/entities/product_entities.dart';
import 'package:customer_app/features/products/domain/repositories/product_repository.dart';
import 'package:customer_app/features/products/presentation/providers/product_providers.dart';
import 'package:customer_app/features/products/presentation/screens/product_details_screen.dart';
import 'package:customer_app/features/search/data/models/search_models.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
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

class _FakePhaseDProductRepo implements ProductRepository {
  final ProductDetail detail;
  _FakePhaseDProductRepo(this.detail);

  @override
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      detail;

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    String? excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  void clearCache() {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase D — Models, Product Card & Bulk Pricing Parity', () {
    test(
        'CatalogProductModel & HomeProductModel parse imageUrls, bulkPricing, rewardPoints, variantCount & allVariantsOutOfStock',
        () {
      final rawJson = <String, dynamic>{
        'id': 'prod-cem-01',
        'name': 'UltraTech OPC 53 Cement',
        'slug': 'ultratech-opc-53',
        'brand': 'UltraTech',
        'price': 395,
        'mrp': 440,
        'gstRate': 28,
        'unit': '50kg Bag',
        'availableStock': 120,
        'inStock': true,
        'rewardPointsPerUnit': 10,
        'images': [
          'https://cdn.buildora.in/cem1.jpg',
          'https://cdn.buildora.in/cem2.jpg',
        ],
        'deliverySpeedAvailable': ['EXPRESS_90'],
        'specifications': {'Grade': 'IS 12269 53 Grade'},
        'bulkPricing': [
          {'minQuantity': 20, 'discountPercentage': 8, 'unitPrice': 363.4},
          {'minQuantity': 50, 'discountPercentage': 12, 'unitPrice': 347.6},
        ],
        'variants': [
          {'id': 'v1', 'isAvailable': false, 'inStock': false, 'stock': 0},
          {'id': 'v2', 'isAvailable': false, 'inStock': false, 'stock': 0},
        ],
      };

      final catalogItem = CatalogProductModel.tryFromJson(rawJson);
      final homeItem = HomeProductModel.tryFromJson(rawJson);

      expect(catalogItem, isNotNull);
      expect(homeItem, isNotNull);
      expect(catalogItem!.imageUrls.length, 2);
      expect(homeItem!.imageUrls.length, 2);
      expect(catalogItem.rewardPointsPerUnit, 10);
      expect(catalogItem.bulkPricing.length, 2);
      expect(homeItem.bulkPricing.first.unitPrice, 363.4);
      expect(catalogItem.variantCount, 2);
      expect(catalogItem.allVariantsOutOfStock, isTrue);
      expect(catalogItem.isEffectivelyOutOfStock, isTrue);
      expect(homeItem.isEffectivelyOutOfStock, isTrue);
      expect(catalogItem.specSubtitle, 'IS 12269 53 Grade');
      expect(catalogItem.gstRate, 28);
    });

    testWidgets(
        'BuildoraProductCard renders multi-image pager, (Incl GST), Free Delivery hint, {N} Options & opens BulkPricingSheet',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const tiers = [
        BulkPricingTier(minQuantity: 10, discountPercentage: 5, unitPrice: 375),
        BulkPricingTier(minQuantity: 25, discountPercentage: 10, unitPrice: 355),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 210,
              height: 360,
              child: BuildoraProductCard(
                name: 'UltraTech Super Cement',
                brand: 'UltraTech',
                sellingPrice: 395,
                mrp: 440,
                unit: '50kg Bag',
                imageUrls: [
                  'https://example.com/1.jpg',
                  'https://example.com/2.jpg',
                ],
                hasMultipleVariants: true,
                variantCount: 3,
                rewardPointsPerUnit: 10,
                bulkPricing: tiers,
                freeDeliveryThreshold: 1000,
                specSubtitle: 'PPC IS 1489',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('card_image_pager_UltraTech Super Cement')),
        findsOneWidget,
      );
      expect(find.text('(Incl GST)'), findsOneWidget);
      expect(find.text('Free Delivery on ₹1,000+'), findsOneWidget);
      expect(find.text('3 Options'), findsOneWidget);
      expect(find.byKey(const Key('bulk_price_trigger_chip')), findsOneWidget);
      expect(find.text('Bulk price ₹355'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bulk_price_trigger_chip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byKey(const Key('bulk_pricing_sheet_root')), findsOneWidget);
      expect(find.text('Bulk Prices'), findsOneWidget);
      expect(find.text('Buy 25+ at'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('bulk_pricing_sheet_root')),
          matching: find.text('10% OFF'),
        ),
        findsOneWidget,
      );
      expect(find.text('₹355/50kg Bag'), findsOneWidget);
      expect(find.byKey(const Key('bulk_pricing_close_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'QuickVariantPickerSheet shows variant savings, stock count & GST delivery footer',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final detail = ProductDetail(
        id: 'p1',
        slug: 'birla-white',
        name: 'Birla White Cement',
        price: 350,
        mrp: 400,
        gstRate: 28,
        deliverySpeedAvailable: const ['ASAP_60'],
        variants: const [
          ProductVariantItem(
            id: 'v1',
            name: '5 Kg Pack',
            price: 180,
            mrp: 220,
            stock: 6,
            inStock: true,
            isAvailable: true,
          ),
        ],
        fetchedAt: DateTime(2026, 12, 7),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            productRepositoryProvider
                .overrideWithValue(_FakePhaseDProductRepo(detail)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuickVariantPickerSheet(
                productSlug: 'birla-white',
                productName: 'Birla White Cement',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('5 Kg Pack'), findsOneWidget);
      expect(find.text('Save ₹40'), findsOneWidget);
      expect(find.text('Only 6 units left'), findsOneWidget);
      expect(find.text('28% GST • 60-Min Site Delivery'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase D — PDP Parity & Side-by-Side Compare', () {
    testWidgets(
        'PDP displays gallery badges, DeliveryInfoBar, BulkPricing trigger & Compare Specs -> /compare at 390px and 320px',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final detail = ProductDetail(
        id: 'p-compare-1',
        slug: 'acc-gold-cement',
        name: 'ACC Gold Water Shield',
        brand: 'ACC',
        childCategorySlug: 'cement',
        childCategoryName: 'Cement',
        price: 62000,
        mrp: 65000,
        gstRate: 28,
        unit: 'Ton',
        moq: 2,
        availableStock: 25,
        inStock: true,
        deliverySpeedAvailable: const ['EXPRESS_90'],
        specifications: const [
          ProductSpecEntry(label: 'Grade', value: 'Water Shield PPC'),
        ],
        bulkPricing: const [
          BulkPricingTier(minQuantity: 5, discountPercentage: 6, unitPrice: 58280),
        ],
        fetchedAt: DateTime(2026, 12, 7),
      );

      final router = GoRouter(
        initialLocation: '/products/acc-gold-cement',
        routes: [
          GoRoute(
            path: '/products/:slug',
            builder: (_, state) => ProductDetailsScreen(
              idOrSlug: state.pathParameters['slug'] ?? '',
            ),
          ),
          GoRoute(
            path: RouteNames.compare,
            builder: (_, __) => const CompareScreen(),
          ),
          GoRoute(
            path: '/categories/:slug',
            builder: (_, __) => const Scaffold(body: Text('Category Route')),
          ),
          GoRoute(
            path: RouteNames.orders,
            builder: (_, __) => const Scaffold(body: Text('Orders Route')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            productRepositoryProvider
                .overrideWithValue(_FakePhaseDProductRepo(detail)),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Cleaned PDP gallery (no guarantee badges/thumbnails/ratings/fullscreen/counter) & no DeliveryInfoBar below attributes
      expect(find.byKey(const Key('pdp_gallery_guarantee_badges')), findsNothing);
      expect(find.byKey(const Key('pdp_thumbnails_list')), findsNothing);
      expect(find.byKey(const Key('pdp_zoom_preview_button')), findsNothing);
      expect(find.byKey(const Key('pdp_image_counter')), findsNothing);
      expect(find.text('Brand Certified Fresh Stock'), findsNothing);
      expect(find.text('Instant B2B GST ITC Invoicing'), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.byKey(const Key('pdp_delivery_info_bar')), findsNothing);
      expect(find.byKey(const Key('pdp_availability_location_card')), findsOneWidget);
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
      expect(find.text('MOQ: 2 Ton'), findsOneWidget);
      expect(find.byKey(const Key('bulk_price_trigger_chip')), findsOneWidget);

      // Sticky Add to Cart button expands across remaining width without wishlist icon next to it
      final addBtnBox =
          tester.getRect(find.byKey(const Key('pdp_add_to_cart_button')));
      expect(addBtnBox.width, greaterThan(180));

      // Tapping Bulk Price trigger opens Customer Web parity Bulk Prices modal & closes cleanly
      await tester.tap(find.byKey(const Key('bulk_price_trigger_chip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bulk_pricing_sheet_root')), findsOneWidget);
      expect(find.text('Bulk Prices'), findsOneWidget);
      expect(find.text('Buy 5+ at'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bulk_pricing_close_btn')));
      await tester.pumpAndSettle();

      // Add to Compare & open CompareScreen (Compare Specs is in secondary section below delivery info)
      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_compare_specs_btn')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_compare_specs_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Compare Now (1)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pdp_compare_specs_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('compare_screen_root')), findsOneWidget);
      expect(find.text('ACC Gold Water Shield'), findsOneWidget);
      expect(find.text('Water Shield PPC'), findsOneWidget);

      // Clear & verify empty state at narrow 320px viewport
      await tester.binding.setSurfaceSize(const Size(320, 640));
      await tester.tap(find.byKey(const Key('compare_clear_btn')));
      await tester.pumpAndSettle();
      expect(find.text('No Products in Compare'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
