import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/network/connectivity_provider.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

Map<String, dynamic> _product(
  String id,
  String name, {
  double price = 400,
  double mrp = 480,
  bool isBestSeller = false,
  bool isDealOfTheDay = false,
  bool isPublished = true,
  String approvalStatus = 'APPROVED',
  String? dealStartDate,
  String? dealEndDate,
}) =>
    {
      'id': id,
      'name': name,
      'slug': id,
      'brand': 'Buildora Brand',
      'price': price,
      'mrp': mrp,
      'unit': '50kg Bag',
      'availableStock': 40,
      'inStock': true,
      'deliverySpeedAvailable': ['ASAP_60'],
      'isBestSeller': isBestSeller,
      'isDealOfTheDay': isDealOfTheDay,
      'isActive': true,
      'isPublished': isPublished,
      'approvalStatus': approvalStatus,
      'rewardPointsPerUnit': 10,
      if (dealStartDate != null) 'dealStartDate': dealStartDate,
      if (dealEndDate != null) 'dealEndDate': dealEndDate,
    };

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Mobile Homepage, Navigation & Location Selection Alignment', () {
    late _MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
      });
      prefs = await SharedPreferences.getInstance();
      mockStorage = _MockSecureStorage();
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.getRefreshToken()).thenAnswer((_) async => null);
      when(() => mockStorage.getUserJson()).thenAnswer((_) async => null);
      when(() => mockStorage.saveSessionTokens(
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
            userJson: any(named: 'userJson'),
          )).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});

      const config = AppConfig(
        env: AppEnvironment.development,
        apiBaseUrl: 'http://localhost:3000/api/v1',
        tenantId: 'tenant-buildora-blr',
        appName: 'BUILDORA 60',
      );
      final opts = BaseOptions(baseUrl: config.apiBaseUrl);
      mainDio = Dio(opts);
      refreshDio = Dio(opts);
      mainAdapter = DioAdapter(dio: mainDio);
      apiClient = BuildoraApiClient(
        config: config,
        secureStorage: mockStorage,
        customDio: mainDio,
        customRefreshDio: refreshDio,
      );
    });

    void registerBaseApis({
      required List<Map<String, dynamic>> products,
      required List<Map<String, dynamic>> dealProducts,
      List<Map<String, dynamic>> addresses = const [],
      bool includeExploreCategories = true,
    }) {
      mainAdapter.onGet(
        '/config/store',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'city': 'Bengaluru',
            'content': {
              'announcements': [],
              'banners': [
                {
                  'id': 'ban-1',
                  'contentType': 'BANNER',
                  'badge': 'EXPRESS 60-MIN',
                  'title': '60-Minute Site Delivery Across Bengaluru',
                  'ctaUrl': '/products',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
            },
          },
        }),
      );
      mainAdapter.onGet(
        '/taxonomy',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'mainCategories': [
              {
                'id': 'mc-civil',
                'name': 'Civil & Interiors',
                'slug': 'civil-interiors',
                'isActive': true,
                'showInNavigation': true,
                'sortOrder': 1,
                'productCount': 12,
              }
            ],
            'exploreCategories': includeExploreCategories
                ? [
                    {
                      'id': 'ec-cement',
                      'name': 'Cement',
                      'slug': 'cement',
                      'isActive': true,
                      'productCount': 5,
                      'mainCategoryId': 'mc-civil',
                    }
                  ]
                : [],
            'childCategories': includeExploreCategories
                ? [
                    {
                      'id': 'ec-cement',
                      'name': 'Cement',
                      'slug': 'cement',
                      'mainCategoryId': 'mc-civil',
                      'isActive': true,
                      'productCount': 5,
                    }
                  ]
                : [],
          },
        }),
      );
      mainAdapter.onGet(
        '/new-launches',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'collections': [
              {
                'id': 'nl-1',
                'title': 'Cabinet Hardware',
                'slug': 'cabinet-hardware',
                'isActive': true,
                'publishStatus': 'PUBLISHED',
                'displayOrder': 1,
                'productIds': ['p-feat-1'],
              }
            ],
            'products': products,
          },
        }),
      );
      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'coupons': [],
            'promotions': [],
            'products': dealProducts,
          },
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {'success': true, 'data': products}),
        queryParameters: {'page': 1, 'limit': 24},
      );
      mainDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/products' &&
                options.queryParameters['sortBy'] == 'random') {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'success': true,
                    'data': products,
                    'meta': {
                      'page': 1,
                      'limit': 10,
                      'total': products.length,
                      'totalPages': 1,
                      'hasMore': false,
                    },
                  },
                ),
              );
              return;
            }
            handler.next(options);
          },
        ),
      );
      mainAdapter.onGet(
        '/customer/addresses',
        (s) => s.reply(200, {'success': true, 'data': addresses}),
      );
      mainAdapter.onGet(
        '/notifications/unread-count',
        (s) => s.reply(200, const {'success': true, 'data': {'unreadCount': 0}}),
      );
      mainAdapter.onGet(
        '/cart',
        (s) => s.reply(200, const {'success': true, 'data': {'items': []}}),
      );
    }

    testWidgets(
        'Shows Best Sellers without Contractor subtitle, places active Deal of the Day above Explore Categories, filters expired deals, and supports New Launches & Deals navigation',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final futureEnd =
          DateTime.now().add(const Duration(hours: 3, minutes: 20));
      final pastEnd = DateTime.now().subtract(const Duration(hours: 2));

      registerBaseApis(
        products: [
          _product('p-feat-1', 'Regular Copper Wire', mrp: 410, price: 400),
          _product(
            'p-best-1',
            'UltraTech Super Cement (PPC)',
            mrp: 440,
            price: 395,
            isBestSeller: true,
          ),
        ],
        dealProducts: [
          _product(
            'deal-active',
            'JSW Active Deal TMT Bar',
            mrp: 720,
            price: 610,
            isDealOfTheDay: true,
            dealEndDate: futureEnd.toIso8601String(),
          ),
          _product(
            'deal-expired',
            'Expired Deal Cement',
            mrp: 500,
            price: 350,
            isDealOfTheDay: true,
            dealEndDate: pastEnd.toIso8601String(),
          ),
          _product(
            'deal-unpub',
            'Unpublished Deal Tile',
            mrp: 900,
            price: 600,
            isDealOfTheDay: true,
            isPublished: false,
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.home),
          connectivityStreamProvider.overrideWith(
            (ref) => Stream.value([ConnectivityResult.wifi]),
          ),
          isOfflineProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).hydrateLocalSession();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Deal of the Day renders above Explore Categories without countdown timer and with active items only
      expect(find.byKey(const Key('home_deal_of_the_day_section')),
          findsOneWidget);
      expect(find.text('Deal of the Day'), findsOneWidget);
      expect(find.byKey(const Key('home_deal_countdown_timer')), findsNothing);
      expect(find.byIcon(Icons.schedule_rounded), findsNothing);
      expect(find.text('JSW Active Deal TMT Bar'), findsAtLeastNWidgets(1));
      expect(find.text('Expired Deal Cement'), findsNothing);
      expect(find.text('Unpublished Deal Tile'), findsNothing);

      final dealRect =
          tester.getRect(find.byKey(const Key('home_deal_of_the_day_section')));
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Explore Categories'),
        200,
        scrollable: scrollable,
      );
      final exploreRect = tester.getRect(find.text('Explore Categories'));
      expect(exploreRect.top, greaterThan(dealRect.top));

      // Scroll back slightly to verify Quick Category strip has New Launches & Deals shortcuts
      await tester.scrollUntilVisible(
        find.byKey(const Key('quick_cat_new_launches')),
        -200,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('quick_cat_new_launches')), findsOneWidget);
      expect(find.byKey(const Key('quick_cat_deals')), findsOneWidget);

      // Scroll to Best Sellers -> verifies heading and removed Contractor subtitle
      await tester.scrollUntilVisible(
        find.text('Best Sellers'),
        240,
        scrollable: scrollable,
      );
      expect(find.text('Best Sellers'), findsOneWidget);
      expect(find.text('Contractor Best Sellers'), findsNothing);
      expect(find.text('Most ordered by contractors and builders'),
          findsNothing);
      expect(
        find.text(
            'Most reordered materials by builders and interior contractors this week.'),
        findsNothing,
      );

      // Open Categories tab -> New Launches & Deals visible alongside intact 5 bottom tabs
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Categories').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('categories_nav_new_launches')),
          findsOneWidget);
      expect(find.byKey(const Key('categories_nav_deals')), findsOneWidget);

      // Navigate to New Launches
      await tester.tap(find.byKey(const Key('categories_nav_new_launches')));
      await tester.pumpAndSettle();
      expect(find.text('New Launches'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      // Pop back to Categories & navigate to Deals
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('categories_nav_deals')));
      await tester.pumpAndSettle();
      expect(find.text('Deals & Offers'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Hides Deal of the Day with zero blank space when no active deals exist',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      registerBaseApis(
        products: [
          _product('p-1', 'Normal Sand 40kg', mrp: 100, price: 98),
        ],
        dealProducts: [
          _product(
            'deal-old',
            'Past Deal Item',
            mrp: 500,
            price: 350,
            isDealOfTheDay: true,
            dealEndDate: DateTime.now()
                .subtract(const Duration(days: 1))
                .toIso8601String(),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.home),
          connectivityStreamProvider.overrideWith(
            (ref) => Stream.value([ConnectivityResult.wifi]),
          ),
          isOfflineProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).hydrateLocalSession();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_deal_of_the_day_section')),
          findsNothing);
      expect(find.text('Deal of the Day'), findsNothing);
      expect(find.text('Explore Categories'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Delivery Location modal validates pincode/city via backend, syncs saved address selection, prevents invalid/unsupported pincodes, and syncs across app sizes',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => 'tok-cust-1');
      when(() => mockStorage.getUserJson()).thenAnswer(
        (_) async => '{"id":"cust-1","name":"Kathir S","phone":"9988776655"}',
      );
      mainAdapter.onGet(
        '/auth/session',
        (s) => s.reply(200, const {
          'authenticated': true,
          'user': {'id': 'cust-1', 'name': 'Kathir S', 'phone': '9988776655'},
        }),
      );

      registerBaseApis(
        products: [
          _product('p-1', 'Ultra Cement', mrp: 440, price: 395),
        ],
        dealProducts: [],
        addresses: [
          {
            'id': 'addr-1',
            'type': 'HOME',
            'recipientName': 'Kathir S',
            'mobile': '9988776655',
            'building': '142, Papareddypalya',
            'street': 'Nagarbhavi',
            'area': 'Nagarbhavi',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'pincode': '560072',
            'isDefault': true,
          },
          {
            'id': 'addr-2',
            'type': 'CONSTRUCTION_SITE',
            'recipientName': 'Kathir S',
            'mobile': '9988776655',
            'building': 'Plot 19, 100 Feet Road',
            'street': 'Indiranagar',
            'area': 'Indiranagar',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'pincode': '560038',
            'isDefault': false,
          },
        ],
      );

      mainAdapter.onGet(
        '/serviceability/pincode/560072',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'pincode': '560072',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'district': 'Bengaluru Urban',
            'isServiceable': true,
            'etaMinutes': 60,
            'etaText': 'Delivery in 60 mins',
            'message': 'Express delivery available',
          },
        }),
      );
      mainAdapter.onGet(
        '/serviceability/pincode/560038',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'pincode': '560038',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'district': 'Bengaluru Urban',
            'isServiceable': true,
            'etaMinutes': 60,
            'etaText': 'Delivery in 60 mins',
            'message': 'Express delivery available',
          },
        }),
      );
      mainAdapter.onGet(
        '/serviceability/pincode/560032',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'pincode': '560032',
            'city': 'Bengaluru',
            'state': 'Karnataka',
            'district': 'Bengaluru Urban',
            'isServiceable': true,
            'etaMinutes': 75,
            'etaText': 'Delivery in 75 mins',
            'message': 'Delivery available in Bengaluru',
          },
        }),
      );
      mainAdapter.onGet(
        '/serviceability/pincode/999999',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'pincode': '999999',
            'city': 'Unknown',
            'state': '',
            'isServiceable': false,
            'etaMinutes': 0,
            'etaText': '',
            'message': 'PIN code 999999 is outside our delivery network.',
          },
        }),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.home),
          connectivityStreamProvider.overrideWith(
            (ref) => Stream.value([ConnectivityResult.wifi]),
          ),
          isOfflineProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).hydrateLocalSession();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Delivery Location modal
      await tester.tap(find.byKey(const Key('home_location_selector')));
      await tester.pumpAndSettle();
      expect(find.text('Delivery Location'), findsOneWidget);
      expect(find.text('Saved Delivery Addresses'), findsOneWidget);

      // 1. Selecting a saved address populates pincode & city without closing sheet
      await tester.tap(find.byKey(const Key('location_saved_address_addr-2')));
      await tester.pumpAndSettle();
      final pinField = tester.widget<TextField>(
        find.byKey(const Key('location_pincode_input')),
      );
      final cityField = tester.widget<TextField>(
        find.byKey(const Key('location_city_input')),
      );
      expect(pinField.controller?.text, '560038');
      expect(cityField.controller?.text, 'Bengaluru');
      expect(find.text('Delivery Location'), findsOneWidget);

      // 2. Apply selected saved address updates header to Bengaluru • 560038
      await tester.tap(find.byKey(const Key('location_apply_pincode_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Bengaluru • 560038'), findsOneWidget);

      // 3. Re-open and test invalid format rejection
      await tester.tap(find.byKey(const Key('home_location_selector')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('location_pincode_input')), '12345');
      await tester.tap(find.byKey(const Key('location_apply_pincode_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid 6-digit Indian pincode.'), findsOneWidget);
      expect(find.text('Delivery Location'), findsOneWidget);
      expect(container.read(appShellProvider).pincode, '560038');

      // 4. Test unsupported pincode rejection (does NOT update or close sheet)
      await tester.enterText(
          find.byKey(const Key('location_pincode_input')), '999999');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('location_apply_pincode_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('location_validation_error')), findsOneWidget);
      expect(find.text('PIN code 999999 is outside our delivery network.'),
          findsAtLeastNWidgets(1));
      expect(container.read(appShellProvider).pincode, '560038');

      // 5. Test manual pincode 560032 clears stale saved address selection & syncs cleanly
      await tester.enterText(
          find.byKey(const Key('location_pincode_input')), '560032');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('location_apply_pincode_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Bengaluru • 560032'), findsOneWidget);
      expect(container.read(appShellProvider).pincode, '560032');
      expect(container.read(appShellProvider).selectedAddressId, isNull);

      // Reopen sheet -> neither addr-1 nor addr-2 radio is checked while 560032 is active!
      await tester.tap(find.byKey(const Key('home_location_selector')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);

      // Navigate via Manage Saved Site Addresses
      await tester.tap(find.byKey(const Key('location_manage_addresses_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('addresses_screen_root')), findsOneWidget);

      // Verify compact & tablet widths render cleanly
      await tester.binding.setSurfaceSize(const Size(320, 640));
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
