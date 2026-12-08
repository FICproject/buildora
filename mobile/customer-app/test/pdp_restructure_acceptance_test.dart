import 'package:customer_app/common/widgets/app_buttons.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/products/data/models/product_models.dart';
import 'package:customer_app/features/products/domain/entities/product_entities.dart';
import 'package:customer_app/features/products/domain/repositories/product_repository.dart';
import 'package:customer_app/features/products/presentation/providers/product_providers.dart';
import 'package:customer_app/features/products/presentation/screens/product_details_screen.dart';
import 'package:customer_app/features/products/presentation/widgets/product_sections_widgets.dart';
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

class _MemCartRepo implements CartRepository {
  CartSnapshot snapshot;
  final List<CartAddRequest> addedRequests = [];
  _MemCartRepo([this.snapshot = const CartSnapshot()]);

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async =>
      snapshot;

  @override
  Future<void> clearLocalGuestCart() async {}

  @override
  Future<CartSnapshot> clearServerCart() async => const CartSnapshot();

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      snapshot;

  @override
  List<CartItemEntity> loadLocalGuestCart() => snapshot.items;

  @override
  Future<CartSnapshot> mergeGuestCart({
    required List<CartItemEntity> guestItems,
    required String idempotencyKey,
  }) async =>
      snapshot;

  @override
  Future<CartSnapshot> removeServerCartItem({
    required String productId,
    String? variantId,
  }) async =>
      snapshot;

  @override
  Future<void> saveLocalGuestCart(List<CartItemEntity> items) async {}

  @override
  Future<CartSnapshot> updateServerCartItemQuantity({
    required String productId,
    String? variantId,
    required int quantity,
  }) async =>
      snapshot;

  @override
  Future<CartSnapshot> validateGuestItems({
    required List<CartItemEntity> guestItems,
  }) async =>
      snapshot;
}

class _MapProductRepo implements ProductRepository {
  final Map<String, ProductDetail> catalog;
  final List<CatalogProductItem> related;
  _MapProductRepo(this.catalog, {this.related = const []});

  @override
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final p = catalog[idOrSlug];
    if (p == null) {
      throw ProductUnavailableException(slugOrId: idOrSlug);
    }
    return p;
  }

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async =>
      related;

  @override
  void clearCache() {}
}

Map<String, dynamic> _birlaWhiteJson({
  double? freeThreshold = 1000,
  double? deliveryCharge = 199,
  bool isFreeEligible = true,
  String? warehouse = 'Bengaluru West Hub',
}) {
  return <String, dynamic>{
    'id': 'prod-cem-3',
    'slug': 'birla-white-cement',
    'sku': 'CEM-BIR-WHT-50KG',
    'name': 'Birla White Cement',
    'brand': 'Birla White',
    'brandSlug': 'birla-white',
    'childCategorySlug': 'cement-concrete',
    'childCategoryName': 'Cement & Concrete',
    'price': 1240,
    'mrp': 1350,
    'gstRate': 28,
    'unit': '1 Kg',
    'packSize': '50 Kg',
    'inStock': true,
    'availableStock': 500,
    'rating': 4.9,
    'reviewCount': 312,
    'deliverySpeedAvailable': ['ASAP_60', 'STANDARD'],
    'shortDescription': 'Super-white portland cement.',
    'description': 'High whiteness architectural white portland cement.',
    'highlights': ['>89% Hunter whiteness'],
    'specifications': {
      'Grade': 'White Cement 53 Grade',
      'Standard': 'IS 8042 Compliant',
    },
    'bulkPricing': [
      {'minQuantity': 10, 'discountPercentage': 5, 'unitPrice': 38},
      {'minQuantity': 50, 'discountPercentage': 8, 'unitPrice': 36},
    ],
    'returnExchangePolicy': {
      'policyType': 'RETURN_AND_EXCHANGE',
      'returnWindowDays': 7,
      'exchangeWindowDays': 7,
      'returnEligibilityConditions': 'Unopened sealed packs.',
    },
    'vendorId': 'vnd-apex-01',
    'vendorName': 'Supreme Materials BLR',
    'vendorCity': 'Bengaluru',
    'vendorVerified': true,
    'attributes': [
      {
        'id': 'attr-pack-size',
        'name': 'Pack Size',
        'uiType': 'cards',
        'options': ['50 Kg', '5 Kg', '1 Kg'],
      },
    ],
    'variants': [
      {
        'id': 'v-birla-50kg',
        'sku': 'CEM-BIR-WHT-50KG',
        'name': '50 Kg',
        'attributes': {'Pack Size': '50 Kg'},
        'price': 1240,
        'mrp': 1350,
        'stock': 500,
        'inStock': true,
      },
      {
        'id': 'v-birla-5kg',
        'sku': 'CEM-BIR-WHT-5KG',
        'name': '5 Kg',
        'attributes': {'Pack Size': '5 Kg'},
        'price': 140,
        'mrp': 150,
        'stock': 1200,
        'inStock': true,
      },
      {
        'id': 'v-birla-1kg',
        'sku': 'CEM-BIR-WHT-1KG',
        'name': '1 Kg',
        'attributes': {'Pack Size': '1 Kg'},
        'price': 40,
        'mrp': 40,
        'stock': 0,
        'inStock': false,
        'isAvailable': false,
      },
    ],
    'deliveryInfo': {
      'freeDeliveryThreshold': freeThreshold,
      'deliveryCharge': deliveryCharge,
      'isFreeDeliveryEligible': isFreeEligible,
      'assignedWarehouse': warehouse,
      'codEnabled': true,
      'codMaxOrderValue': 50000,
      'isServiceable': true,
      'etaMinutes': 60,
      'etaText': 'Delivery in 60 mins',
    },
    'isActive': true,
    'approvalStatus': 'APPROVED',
  };
}

/// Helper to build a multi-attribute product JSON without explicit `attributes` array
/// to prove dynamic synthesis from `variants` works across every category.
Map<String, dynamic> _synthesizedCategoryProductJson({
  required String id,
  required String slug,
  required String name,
  required String brand,
  required List<Map<String, dynamic>> variants,
  List<Map<String, dynamic>>? explicitAttributes,
  List<Map<String, dynamic>>? bulkPricing,
  double? freeThreshold = 1000,
  double? deliveryCharge = 199,
  bool isFreeEligible = true,
  List<String> deliveryRestrictions = const [],
}) {
  return <String, dynamic>{
    'id': id,
    'slug': slug,
    'sku': variants.first['sku'] ?? 'SKU-DEFAULT',
    'name': name,
    'brand': brand,
    'childCategorySlug': 'materials',
    'childCategoryName': 'Materials',
    'price': variants.first['price'],
    'mrp': variants.first['mrp'] ?? variants.first['price'],
    'gstRate': 18,
    'unit': 'Unit',
    'inStock': true,
    'availableStock': 100,
    'rating': 4.8,
    'reviewCount': 42,
    'deliverySpeedAvailable': const ['ASAP_60', 'STANDARD'],
    'description': 'Construction material verified by BUILDORA.',
    'specifications': {
      'Brand': brand,
    },
    if (bulkPricing != null) 'bulkPricing': bulkPricing,
    if (explicitAttributes != null) 'attributes': explicitAttributes,
    'variants': variants,
    'vendorId': 'vnd-1',
    'vendorName': 'Apex Infra Supply',
    'vendorCity': 'Bengaluru',
    'vendorVerified': true,
    'deliveryInfo': {
      'freeDeliveryThreshold': freeThreshold,
      'deliveryCharge': deliveryCharge,
      'isFreeDeliveryEligible': isFreeEligible,
      'deliveryRestrictions': deliveryRestrictions,
      'assignedWarehouse': 'WH-BLR-01',
      'codEnabled': true,
      'codMaxOrderValue': 50000,
      'isServiceable': true,
      'etaMinutes': 60,
      'etaText': 'Delivery in 60 mins',
    },
    'isActive': true,
    'approvalStatus': 'APPROVED',
  };
}

Future<Widget> _pumpPdpHost({
  required SharedPreferences prefs,
  required ProductRepository repo,
  required String slug,
  CartRepository? cartRepo,
  AppShellState? shellOverride,
}) async {
  final router = GoRouter(
    initialLocation: '/products/$slug',
    routes: [
      GoRoute(
        path: '/products/:slug',
        builder: (_, s) => ProductDetailsScreen(
          idOrSlug: s.pathParameters['slug'] ?? slug,
        ),
      ),
      GoRoute(
        path: RouteNames.compare,
        builder: (_, __) => const Scaffold(body: Text('Compare Screen')),
      ),
      GoRoute(
        path: RouteNames.orders,
        builder: (_, __) => const Scaffold(body: Text('Orders Screen')),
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
        path: '/categories/:slug',
        builder: (_, __) => const Scaffold(body: Text('Category Screen')),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      productRepositoryProvider.overrideWithValue(repo),
      if (cartRepo != null) cartRepositoryProvider.overrideWithValue(cartRepo),
      if (shellOverride != null)
        appShellProvider.overrideWith(() => _FixedShellNotifier(shellOverride)),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
    ),
  );
}

class _FixedShellNotifier extends AppShellNotifier {
  final AppShellState _initial;
  _FixedShellNotifier(this._initial);
  @override
  AppShellState build() => _initial;
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('Part 1-8 & 10 — Layout Hierarchy, No My Orders Link, Dynamic Free Delivery & No Ratings', () {
    testWidgets(
      '1. Birla White Cement: layout order, no duplicate corner label, dynamic free delivery, no Go to My Orders, no stars',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final birla = ProductDetailModel.tryFromJson(_birlaWhiteJson())!;
        final repo = _MapProductRepo({'birla-white-cement': birla});
        await tester.pumpWidget(
          await _pumpPdpHost(
            prefs: prefs,
            repo: repo,
            slug: 'birla-white-cement',
            cartRepo: _MemCartRepo(),
          ),
        );
        await tester.pumpAndSettle();

        // Section 1: Product Identification + Bulk Pricing
        expect(find.byKey(const Key('pdp_identification_section')), findsOneWidget);
        expect(find.byKey(const Key('pdp_product_name')), findsOneWidget);
        expect(find.byKey(const Key('pdp_selling_price')), findsOneWidget);
        expect(find.byKey(const Key('pdp_mrp_price')), findsOneWidget);
        expect(find.byKey(const Key('bulk_price_trigger_chip')), findsOneWidget);

        // Section 2: Attributes appear immediately below Bulk Pricing and BEFORE Delivery Info
        final idBottom = tester
            .getBottomLeft(find.byKey(const Key('pdp_identification_section')))
            .dy;
        final attrTop = tester
            .getTopLeft(find.byKey(const Key('pdp_variant_attributes_section')))
            .dy;
        final attrBottom = tester
            .getBottomLeft(
                find.byKey(const Key('pdp_variant_attributes_section')))
            .dy;
        final deliveryTop = tester
            .getTopLeft(
                find.byKey(const Key('pdp_delivery_availability_section')))
            .dy;
        expect(attrTop, greaterThanOrEqualTo(idBottom));
        expect(deliveryTop, greaterThanOrEqualTo(attrBottom));

        // Duplicate corner Pack Size label removed: only 1 "50 Kg" inside attributes section (the card itself)
        expect(
          find.descendant(
            of: find.byKey(const Key('pdp_variant_attributes_section')),
            matching: find.text('50 Kg'),
          ),
          findsOneWidget,
        );

        // Delivery info block directly below Pack Size is REMOVED while availability location card remains
        expect(find.byKey(const Key('pdp_delivery_info_bar')), findsNothing);
        expect(find.byKey(const Key('pdp_availability_location_card')), findsOneWidget);

        // Wishlist icon sits at top-right of product image gallery and sticky bar expands Add to Cart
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
        expect(find.byKey(const Key('pdp_add_to_cart_button')), findsOneWidget);

        // Bulk Price pill matches Customer Web BulkPricingModal behavior when tapped
        await tester.tap(find.byKey(const Key('bulk_price_trigger_chip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bulk_pricing_sheet_root')), findsOneWidget);
        expect(find.text('Bulk Prices'), findsOneWidget);
        expect(find.text('Buy 10+ at'), findsOneWidget);
        expect(find.text('Buy 50+ at'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('bulk_pricing_sheet_root')),
            matching: find.text('8% OFF'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('bulk_pricing_close_btn')));
        await tester.pumpAndSettle();

        // Tap 5 Kg (₹140): updates price and sticky price dynamically
        await tester.tap(find.byKey(const Key('pdp_card_attr-pack-size_5 Kg')));
        await tester.pumpAndSettle();
        expect(find.text('₹140'), findsWidgets);

        // Disabled unavailable 1 Kg does nothing
        await tester.tap(find.byKey(const Key('pdp_card_attr-pack-size_1 Kg')));
        await tester.pumpAndSettle();
        expect(find.text('₹140'), findsWidgets);

        // Secondary sections are below delivery & availability
        await tester.scrollUntilVisible(
          find.byKey(const Key('pdp_compare_section')).hitTestable(),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('pdp_compare_specs_btn')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('pdp_return_policy_section')).hitTestable(),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('pdp_mandatory_platform_protection_card')),
          findsOneWidget,
        );
        // Part 1: Go to My Orders link is completely removed
        expect(find.byKey(const Key('pdp_policy_orders_link')), findsNothing);
        expect(find.textContaining('Go to My Orders'), findsNothing);

        // Part 8: No product ratings or star icons anywhere
        expect(find.byIcon(Icons.star_rounded), findsNothing);
        expect(find.byIcon(Icons.star), findsNothing);
        expect(find.byIcon(Icons.star_half), findsNothing);
        expect(find.text('4.9'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '10. Dynamic Free Delivery handles missing threshold (never invents ₹1,000), custom ₹10,000 threshold, cart unlock & non-eligible product',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Case A: Backend does NOT provide freeDeliveryThreshold -> do NOT invent ₹1,000
        final noThresholdProd = ProductDetailModel.tryFromJson(
          _birlaWhiteJson(freeThreshold: null, deliveryCharge: 250),
        )!;
        await tester.pumpWidget(
          await _pumpPdpHost(
            prefs: prefs,
            repo: _MapProductRepo({'no-thresh': noThresholdProd}),
            slug: 'no-thresh',
            cartRepo: _MemCartRepo(),
            shellOverride: const AppShellState(
              initialized: true,
              freeDeliveryThreshold: null,
              deliveryCharge: 250,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pdp_delivery_info_bar')), findsNothing);
        expect(find.textContaining('1,000'), findsNothing);
        final caseAStatus = resolvePdpFreeDeliveryStatus(
          product: noThresholdProd,
          effectiveUnitPrice: 1240,
          minOrderQty: 1,
          cartSubtotal: 0,
          shell: const AppShellState(
            initialized: true,
            freeDeliveryThreshold: null,
            deliveryCharge: 250,
          ),
          cartFreeThreshold: null,
          activePincode: '560072',
        );
        expect(caseAStatus.detailText, 'Delivery charge ₹250');

        // Case B: Custom tenant threshold ₹10,000 -> shows ₹10,000+ in dispatch details & dynamic resolver, NOT ₹1,000
        final customThreshProd = ProductDetailModel.tryFromJson(
          _birlaWhiteJson(freeThreshold: 10000, deliveryCharge: 249),
        )!;
        await tester.pumpWidget(
          await _pumpPdpHost(
            prefs: prefs,
            repo: _MapProductRepo({'hyd-prod': customThreshProd}),
            slug: 'hyd-prod',
            cartRepo: _MemCartRepo(),
            shellOverride: const AppShellState(
              initialized: true,
              pincode: '500081',
              city: 'Hyderabad',
              freeDeliveryThreshold: 10000,
              deliveryCharge: 249,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pdp_delivery_info_bar')), findsNothing);
        await tester.scrollUntilVisible(
          find.byKey(const Key('pdp_delivery_dispatch_details_section')).hitTestable(),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Delivery Location and Dispatch Details'));
        await tester.pumpAndSettle();
        expect(find.textContaining('₹10,000+'), findsOneWidget);
        final caseBStatus = resolvePdpFreeDeliveryStatus(
          product: customThreshProd,
          effectiveUnitPrice: 140,
          minOrderQty: 1,
          cartSubtotal: 0,
          shell: const AppShellState(
            initialized: true,
            pincode: '500081',
            city: 'Hyderabad',
            freeDeliveryThreshold: 10000,
            deliveryCharge: 249,
          ),
          cartFreeThreshold: null,
          activePincode: '500081',
        );
        expect(caseBStatus.detailText, contains('₹10,000+'));
        expect(caseBStatus.detailText, contains('₹249 below'));

        // Case C: Product NOT eligible for free delivery
        final nonEligibleProd = ProductDetailModel.tryFromJson(
          _birlaWhiteJson(
            freeThreshold: 1000,
            deliveryCharge: 350,
            isFreeEligible: false,
          ),
        )!;
        final caseCStatus = resolvePdpFreeDeliveryStatus(
          product: nonEligibleProd,
          effectiveUnitPrice: 1240,
          minOrderQty: 1,
          cartSubtotal: 0,
          shell: const AppShellState(
            initialized: true,
            freeDeliveryThreshold: 1000,
            deliveryCharge: 350,
          ),
          cartFreeThreshold: 1000,
          activePincode: '560072',
        );
        expect(
          caseCStatus.detailText,
          'Delivery charge ₹350 (Free delivery not applicable)',
        );

        // Case D: Cart subtotal already qualifies for Free Delivery
        final caseDStatus = resolvePdpFreeDeliveryStatus(
          product: ProductDetailModel.tryFromJson(_birlaWhiteJson())!,
          effectiveUnitPrice: 140,
          minOrderQty: 1,
          cartSubtotal: 1500,
          shell: const AppShellState(
            initialized: true,
            freeDeliveryThreshold: 1000,
            deliveryCharge: 199,
          ),
          cartFreeThreshold: 1000,
          activePincode: '560072',
        );
        expect(caseDStatus.detailText, 'Unlocked with your cart (₹1,000+)');
      },
    );
  });

  group('Part 9 — Multi-Category Dynamic Filter & Variant Selection Matrix', () {
    testWidgets('2. Cement with different grades updates price, SKU & stock', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final cement = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'cem-grade-1',
          slug: 'ultratech-grade-cement',
          name: 'UltraTech Structural Cement',
          brand: 'UltraTech',
          variants: [
            {
              'id': 'v-ppc-50',
              'sku': 'UT-PPC-50',
              'name': 'PPC • 50 Kg',
              'attributes': {'Grade': 'PPC', 'Pack Size': '50 Kg'},
              'price': 395,
              'mrp': 440,
              'stock': 200,
              'inStock': true,
            },
            {
              'id': 'v-opc53-50',
              'sku': 'UT-OPC53-50',
              'name': 'OPC 53 • 50 Kg',
              'attributes': {'Grade': 'OPC 53', 'Pack Size': '50 Kg'},
              'price': 425,
              'mrp': 460,
              'stock': 4,
              'inStock': true,
            },
          ],
        ),
      )!;

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: _MapProductRepo({'ultratech-grade-cement': cement}),
          slug: 'ultratech-grade-cement',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Grade'), findsOneWidget);
      expect(find.text('₹395'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_attr_attr-grade_OPC 53')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_attr_attr-grade_OPC 53')));
      await tester.pumpAndSettle();
      expect(find.text('₹425'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Low Stock (4 left)').hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Low Stock (4 left)'), findsOneWidget);
    });

    testWidgets('3. Electrical cable with different lengths and wire sizes', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final cable = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'elec-wire-1',
          slug: 'havells-cable',
          name: 'Havells FRLS Copper Cable',
          brand: 'Havells',
          variants: [
            {
              'id': 'w-15-90',
              'sku': 'HAV-1.5-90M',
              'name': '1.5 sq mm / 90m',
              'attributes': {'Wire Size': '1.5 sq mm', 'Cable Length': '90m'},
              'price': 1650,
              'mrp': 1950,
              'stock': 80,
              'inStock': true,
            },
            {
              'id': 'w-25-90',
              'sku': 'HAV-2.5-90M',
              'name': '2.5 sq mm / 90m',
              'attributes': {'Wire Size': '2.5 sq mm', 'Cable Length': '90m'},
              'price': 2680,
              'mrp': 3150,
              'stock': 60,
              'inStock': true,
            },
            {
              'id': 'w-25-180',
              'sku': 'HAV-2.5-180M',
              'name': '2.5 sq mm / 180m',
              'attributes': {'Wire Size': '2.5 sq mm', 'Cable Length': '180m'},
              'price': 5200,
              'mrp': 6100,
              'stock': 25,
              'inStock': true,
            },
          ],
        ),
      )!;

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: _MapProductRepo({'havells-cable': cable}),
          slug: 'havells-cable',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Wire Size'), findsOneWidget);
      expect(find.text('Cable Length'), findsOneWidget);
      expect(find.text('₹1,650'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_card_attr-wire-size_2.5 sq mm')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_card_attr-wire-size_2.5 sq mm')));
      await tester.pumpAndSettle();
      expect(find.text('₹2,680'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_card_attr-cable-length_180m')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_card_attr-cable-length_180m')));
      await tester.pumpAndSettle();
      expect(find.text('₹5,200'), findsWidgets);
    });

    testWidgets('4. Tiles with different thicknesses and dimensions', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final tiles = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'tile-1',
          slug: 'kajaria-vitrified',
          name: 'Kajaria Vitrified Floor Tile',
          brand: 'Kajaria',
          variants: [
            {
              'id': 't-600-9',
              'sku': 'KAJ-600-9MM',
              'name': '600x600 mm / 9mm',
              'attributes': {'Tile Size': '600x600 mm', 'Thickness': '9mm'},
              'price': 880,
              'mrp': 1100,
              'stock': 120,
              'inStock': true,
            },
            {
              'id': 't-6001200-12',
              'sku': 'KAJ-600X1200-12MM',
              'name': '600x1200 mm / 12mm',
              'attributes': {'Tile Size': '600x1200 mm', 'Thickness': '12mm'},
              'price': 1640,
              'mrp': 1950,
              'stock': 75,
              'inStock': true,
            },
          ],
        ),
      )!;

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: _MapProductRepo({'kajaria-vitrified': tiles}),
          slug: 'kajaria-vitrified',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tile Size'), findsOneWidget);
      expect(find.text('Thickness'), findsOneWidget);
      expect(find.text('₹880'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_card_attr-tile-size_600x1200 mm')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_card_attr-tile-size_600x1200 mm')));
      await tester.pumpAndSettle();
      expect(find.text('₹1,640'), findsWidgets);
    });

    testWidgets('5. Pipes with different diameters and lengths', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final pipes = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'pipe-1',
          slug: 'astral-cpvc-pipe',
          name: 'Astral CPVC PRO Pipe',
          brand: 'Astral',
          variants: [
            {
              'id': 'p-20-3',
              'sku': 'AST-20MM-3M',
              'name': '20mm / 3m',
              'attributes': {'Diameter': '20mm', 'Length': '3m'},
              'price': 290,
              'mrp': 340,
              'stock': 180,
              'inStock': true,
            },
            {
              'id': 'p-25-5',
              'sku': 'AST-25MM-5M',
              'name': '25mm / 5m',
              'attributes': {'Diameter': '25mm', 'Length': '5m'},
              'price': 610,
              'mrp': 700,
              'stock': 95,
              'inStock': true,
            },
          ],
        ),
      )!;

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: _MapProductRepo({'astral-cpvc-pipe': pipes}),
          slug: 'astral-cpvc-pipe',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Diameter'), findsOneWidget);
      expect(find.text('Length'), findsOneWidget);
      expect(find.text('₹290'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_card_attr-diameter_25mm')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_card_attr-diameter_25mm')));
      await tester.pumpAndSettle();
      expect(find.text('₹610'), findsWidgets);
    });

    testWidgets('6 & 7 & 8. Paint with volumes, finishes, colour swatches, out-of-stock & unavailable combinations', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final paint = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'pnt-1',
          slug: 'asian-paints-ultima',
          name: 'Asian Paints Apex Ultima',
          brand: 'Asian Paints',
          explicitAttributes: [
            {
              'id': 'attr-colour',
              'name': 'Colour',
              'uiType': 'color_swatches',
              'options': ['Brilliant White', 'Slate Blue', 'Earthy Beige'],
            },
            {
              'id': 'attr-finish',
              'name': 'Finish',
              'uiType': 'pills',
              'options': ['Rich Sheen', 'Matt Finish'],
            },
            {
              'id': 'attr-vol',
              'name': 'Volume',
              'uiType': 'cards',
              'options': ['1 Litre', '4 Litres', '20 Litres'],
            },
          ],
          variants: [
            {
              'id': 'v-wht-shn-1l',
              'sku': 'PNT-WHT-SHN-1L',
              'name': 'Brilliant White / Rich Sheen / 1L',
              'attributes': {
                'Colour': 'Brilliant White',
                'Finish': 'Rich Sheen',
                'Volume': '1 Litre',
              },
              'price': 420,
              'mrp': 480,
              'stock': 40,
              'inStock': true,
            },
            {
              'id': 'v-blu-mat-20l',
              'sku': 'PNT-BLU-MAT-20L',
              'name': 'Slate Blue / Matt Finish / 20L',
              'attributes': {
                'Colour': 'Slate Blue',
                'Finish': 'Matt Finish',
                'Volume': '20 Litres',
              },
              'price': 6650,
              'mrp': 7600,
              'stock': 0,
              'inStock': false,
            },
            {
              'id': 'v-bge-shn-4l',
              'sku': 'PNT-BGE-SHN-4L',
              'name': 'Earthy Beige / Rich Sheen / 4L',
              'attributes': {
                'Colour': 'Earthy Beige',
                'Finish': 'Rich Sheen',
                'Volume': '4 Litres',
              },
              'price': 1540,
              'mrp': 1750,
              'stock': 0,
              'inStock': false,
              'isAvailable': false,
            },
          ],
        ),
      )!;

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: _MapProductRepo({'asian-paints-ultima': paint}),
          slug: 'asian-paints-ultima',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('₹420'), findsWidgets);

      // Unavailable swatch "Earthy Beige" is disabled cleanly
      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_swatch_attr-colour_Earthy Beige')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_swatch_attr-colour_Earthy Beige')));
      await tester.pumpAndSettle();
      expect(find.text('₹420'), findsWidgets);

      // Selecting "Slate Blue" auto-syncs to its valid variant (Matt Finish + 20 Litres, out of stock)
      final slateFinder = find.byKey(
        const Key('pdp_swatch_attr-colour_Slate Blue'),
      );
      await Scrollable.ensureVisible(
        tester.element(slateFinder),
        alignment: 0.45,
      );
      await tester.pumpAndSettle();
      await tester.tap(slateFinder);
      await tester.pumpAndSettle();
      expect(find.text('₹6,650'), findsWidgets);
      expect(find.text('Out of Stock'), findsWidgets);
      final addBtn = tester.widget<BuildoraButton>(
        find.byKey(const Key('pdp_add_to_cart_button')),
      );
      expect(addBtn.onPressed, isNull);
    });

    testWidgets('9 & Mandatory Attributes & Selection Preservation across navigation', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final birla = ProductDetailModel.tryFromJson(_birlaWhiteJson())!;
      final other = ProductDetailModel.tryFromJson(
        _synthesizedCategoryProductJson(
          id: 'other-1',
          slug: 'other-cement',
          name: 'Other Cement',
          brand: 'UltraTech',
          variants: [
            {
              'id': 'ov-1',
              'sku': 'OTH-1',
              'name': '50 Kg',
              'attributes': {'Pack Size': '50 Kg'},
              'price': 395,
              'mrp': 440,
              'stock': 50,
              'inStock': true,
            },
          ],
        ),
      )!;

      final repo = _MapProductRepo(
        {'birla-white-cement': birla, 'other-cement': other},
        related: const [
          CatalogProductItem(
            id: 'other-1',
            name: 'Other Cement',
            slug: 'other-cement',
            brand: 'UltraTech',
            price: 395,
            mrp: 440,
            unit: '50 Kg',
            availableStock: 50,
            inStock: true,
          ),
        ],
      );

      await tester.pumpWidget(
        await _pumpPdpHost(
          prefs: prefs,
          repo: repo,
          slug: 'birla-white-cement',
          cartRepo: _MemCartRepo(),
        ),
      );
      await tester.pumpAndSettle();

      // Bulk pricing chip visible in Section 1
      expect(find.byKey(const Key('bulk_price_trigger_chip')), findsOneWidget);

      // Select 5 Kg
      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_card_attr-pack-size_5 Kg')).hitTestable(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_card_attr-pack-size_5 Kg')));
      await tester.pumpAndSettle();
      expect(find.text('₹140'), findsWidgets);

      // Navigate to Related Product and pop back -> 5 Kg selection is preserved!
      await tester.scrollUntilVisible(
        find.byKey(const Key('pdp_related_card_other-1')).hitTestable(),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('pdp_related_card_other-1')));
      await tester.pumpAndSettle();
      expect(find.text('Other Cement'), findsWidgets);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('₹140'), findsWidgets);

      // Responsive check across 320px & 800px viewports with zero overflow
      for (final size in [const Size(320, 640), const Size(800, 1200)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('Mandatory required attribute without selection blocks Add to Cart', (tester) async {
      final mandatoryProd = ProductDetail(
        id: 'req-1',
        slug: 'req-prod',
        name: 'Custom Cut Steel Sheet',
        price: 900,
        mrp: 1000,
        inStock: true,
        availableStock: 20,
        attributes: const [
          ProductAttributeGroup(
            id: 'attr-gauge',
            name: 'Gauge',
            uiType: 'dropdown',
            required: true,
            options: [
              ProductAttributeOption(value: '16G', label: '16 Gauge'),
              ProductAttributeOption(value: '18G', label: '18 Gauge'),
            ],
          ),
        ],
        fetchedAt: DateTime(2026, 12, 8),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          productRepositoryProvider
              .overrideWithValue(_MapProductRepo({'req-prod': mandatoryProd})),
        ],
      );
      addTearDown(container.dispose);

      // Verify state-level mandatory attribute guard
      const missingState = ProductDetailsViewState(
        product: ProductDetail(
          id: 'req-1',
          slug: 'req-prod',
          name: 'Custom Cut Steel Sheet',
          price: 900,
          inStock: true,
          availableStock: 20,
          attributes: [
            ProductAttributeGroup(
              id: 'attr-gauge',
              name: 'Gauge',
              uiType: 'dropdown',
              required: true,
              options: [
                ProductAttributeOption(value: '16G', label: '16 Gauge'),
              ],
            ),
          ],
          fetchedAt: nullFallbackDate,
        ),
        selectedAttributes: {},
      );
      expect(missingState.hasMissingRequiredAttributes, isTrue);
      expect(
        missingState.availabilityStatus,
        ProductAvailabilityStatus.unavailable,
      );
    });
  });
}

const DateTime nullFallbackDate = _ConstDate();

class _ConstDate implements DateTime {
  const _ConstDate();
  @override
  dynamic noSuchMethod(Invocation invocation) => DateTime(2026, 12, 8);
}
