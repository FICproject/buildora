import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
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

class MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 4 - Home State Management, Data Filtering & Partial Resilience',
      () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
        'buildora_search_history': ['UltraTech Cement', 'CPVC Pipes'],
      });
      prefs = await SharedPreferences.getInstance();
      mockStorage = MockSecureStorage();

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

      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.getRefreshToken()).thenAnswer((_) async => null);
      when(() => mockStorage.saveSessionTokens(
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
            userJson: any(named: 'userJson'),
          )).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});

      apiClient = BuildoraApiClient(
        config: config,
        secureStorage: mockStorage,
        customDio: mainDio,
        customRefreshDio: refreshDio,
      );
    });

    void registerFullMockHomeApi({bool failBanners = false}) {
      if (failBanners) {
        mainAdapter.onGet(
          '/config/store',
          (s) => s.reply(500, {'message': 'Storefront service unavailable'}),
        );
      } else {
        mainAdapter.onGet(
          '/config/store',
          (s) => s.reply(200, {
            'success': true,
            'data': {
              'city': 'Bengaluru',
              'content': {
                'banners': [
                  {
                    'id': 'ban-1',
                    'status': 'PUBLISHED',
                    'badge': 'FLASH OFFER',
                    'title': 'Bulk Cement Site Supply',
                    'subtitle': 'Direct from verified vendors',
                    'ctaLabel': 'Browse Deals',
                    'ctaUrl': '/deals',
                    'imageUrl': '',
                  },
                  {
                    'id': 'ban-draft',
                    'status': 'DRAFT',
                    'title': 'Hidden Draft Banner',
                    'ctaUrl': '/products',
                  },
                ],
              },
            },
          }),
        );
      }

      mainAdapter.onGet(
        '/taxonomy',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'mainCategories': [
              {
                'id': 'mc-1',
                'name': 'Civil & Interiors',
                'slug': 'civil-interiors',
                'isActive': true,
                'showInNavigation': true,
                'sortOrder': 1,
              },
              {
                'id': 'mc-inactive',
                'name': 'Archived Dept',
                'slug': 'archived-dept',
                'isActive': false,
                'sortOrder': 2,
              },
            ],
            'exploreCategories': [
              {
                'id': 'cat-1',
                'name': 'Cement & Concrete',
                'slug': 'cement-concrete',
                'productCount': 14,
                'mainCategoryId': 'mc-1',
                'isActive': true,
              },
              {
                'id': 'cat-2',
                'name': 'Paints & Finishes',
                'slug': 'paints-finishes',
                'productCount': 8,
                'mainCategoryId': 'mc-2',
                'isActive': true,
              },
              {
                'id': 'cat-hidden',
                'name': 'Disabled Category',
                'slug': 'disabled-cat',
                'productCount': 3,
                'isActive': false,
              },
            ],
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
                'displayOrder': 1,
                'productCount': 2,
                'productIds': ['p-nl-1'],
                'isActive': true,
                'publishStatus': 'PUBLISHED',
              },
              {
                'id': 'nl-2',
                'title': 'Kitchen Systems & Hardware',
                'slug': 'kitchen-systems-hardware',
                'displayOrder': 2,
                'productCount': 1,
                'productIds': ['p-nl-2'],
                'isActive': true,
                'publishStatus': 'PUBLISHED',
              },
            ],
            'products': [
              {
                'id': 'p-nl-1',
                'name': 'Soft-Close Cabinet Hinge',
                'slug': 'soft-close-hinge',
                'brand': 'Hettich',
                'price': 340,
                'mrp': 400,
                'unit': 'pair',
                'availableStock': 50,
                'inStock': true,
                'isNewLaunch': true,
                'approvalStatus': 'APPROVED',
              },
              {
                'id': 'p-nl-2',
                'name': 'Stainless Pull-Out Basket',
                'slug': 'pull-out-basket',
                'brand': 'Ebco',
                'price': 2150,
                'mrp': 2400,
                'unit': 'unit',
                'availableStock': 15,
                'inStock': true,
                'isNewLaunch': true,
                'approvalStatus': 'APPROVED',
              },
            ],
          },
        }),
      );

      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'coupons': [
              {
                'id': 'cp-1',
                'code': 'SITE500',
                'description': 'Flat ₹500 off orders above ₹10,000',
                'isActive': true,
              },
            ],
            'promotions': [],
            'products': [
              {
                'id': 'p-deal-1',
                'name': 'UltraTech Weather Plus',
                'slug': 'ultratech-weather-plus',
                'brand': 'UltraTech',
                'price': 395,
                'mrp': 450,
                'unit': 'bag',
                'availableStock': 100,
                'inStock': true,
                'isDealOfTheDay': true,
                'rating': 4.7,
                'reviewCount': 32,
                'approvalStatus': 'APPROVED',
              },
            ],
          },
        }),
      );

      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {
          'success': true,
          'data': [
            {
              'id': 'p-feat-1',
              'name': 'Havells FRLS Copper Wire',
              'slug': 'havells-frls-wire',
              'brand': 'Havells',
              'price': 1850,
              'mrp': 2100,
              'unit': 'coil',
              'availableStock': 40,
              'inStock': true,
              'rating': 4.8,
              'reviewCount': 61,
              'deliverySpeedAvailable': ['ASAP_60'],
              'approvalStatus': 'APPROVED',
            },
            {
              'id': 'p-pop-1',
              'name': 'Astral CPVC Pipe 1 Inch',
              'slug': 'astral-cpvc-pipe',
              'brand': 'Astral',
              'price': 420,
              'mrp': 460,
              'unit': 'length',
              'availableStock': 85,
              'inStock': true,
              'isBestSeller': true,
              'rating': 4.6,
              'reviewCount': 24,
              'approvalStatus': 'APPROVED',
            },
            {
              'id': 'p-unapproved',
              'name': 'Pending Approval Material',
              'slug': 'pending-item',
              'price': 100,
              'mrp': 120,
              'approvalStatus': 'PENDING',
            },
          ],
        }),
        queryParameters: {'page': 1, 'limit': 24},
      );
    }

    test(
        'Loads live sections, filters drafts/unapproved SKUs, and isolates banner failures',
        () async {
      registerFullMockHomeApi(failBanners: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      await container.read(homeProvider.notifier).loadInitial();
      final state = container.read(homeProvider);

      // Banners failed independently without breaking other sections
      expect(state.banners.errorMessage, isNotNull);
      expect(state.banners.data, isEmpty);

      // Categories filtered inactive ones
      expect(state.quickCategories.data.length, 1);
      expect(state.quickCategories.data.first.name, 'Civil & Interiors');
      expect(state.exploreCategories.data.length, 2);
      expect(state.exploreCategories.data.any((c) => c.id == 'cat-hidden'),
          isFalse);

      // New Launches collections & mapped items loaded cleanly
      expect(state.newLaunches.data.length, 2);
      expect(state.activeCollection?.title, 'Cabinet Hardware');
      expect(state.activeCollection?.products.first.name,
          'Soft-Close Cabinet Hinge');

      // Featured & Popular filtered unapproved products out
      expect(state.featuredProducts.data.any((p) => p.id == 'p-unapproved'),
          isFalse);
      expect(state.popularProducts.data.length, 1);
      expect(state.popularProducts.data.first.name, 'Astral CPVC Pipe 1 Inch');
      expect(state.dealOffers.data.first.code, 'SITE500');
    });

    test(
        'Authenticated customer hydrates notification badge & default address without overwriting explicit choice',
        () async {
      registerFullMockHomeApi();
      mainAdapter.onGet(
        '/notifications/unread-count',
        (s) => s.reply(200, {
          'success': true,
          'data': {'unreadCount': 4}
        }),
      );
      mainAdapter.onGet(
        '/customer/addresses',
        (s) => s.reply(200, {
          'success': true,
          'data': [
            {
              'id': 'addr-1',
              'area': 'Indiranagar Site',
              'city': 'Bengaluru',
              'pincode': '560038',
              'isDefault': true,
            },
          ],
        }),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(authFoundationProvider.notifier)
          .saveAuthenticatedSession(
        accessToken: 'jwt-valid',
        user: {'id': 'cust-1', 'name': 'Ramesh'},
      );
      await container.read(homeProvider.notifier).loadInitial();

      expect(container.read(homeProvider).unreadNotificationCount, 4);
      expect(container.read(homeProvider).deliveryLocation.shortDisplayText,
          'Bengaluru • 560038');

      // Explicit customer pincode update must not be overwritten on refresh
      await container.read(homeProvider.notifier).updateDeliveryLocation(
            city: 'Bengaluru',
            pincode: '560072',
          );
      await container.read(homeProvider.notifier).refreshAll();
      expect(container.read(homeProvider).deliveryLocation.shortDisplayText,
          'Bengaluru • 560072');
    });

    testWidgets(
        'Home screen renders all sections, switches New Launches, navigates & protects guest actions',
        (tester) async {
      registerFullMockHomeApi();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.home),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar, Default "Select Location", Search placeholder (Recent Search chip removed from Homepage)
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
      expect(find.text('Select Location'), findsOneWidget);
      expect(
        find.text('Search construction materials, brands and products...'),
        findsOneWidget,
      );
      expect(find.text('UltraTech Cement'), findsNothing);

      // Promotional Banner Carousel loaded real published banner (draft hidden)
      expect(find.text('Bulk Cement Site Supply'), findsOneWidget);
      expect(find.text('Hidden Draft Banner'), findsNothing);

      // Quick Category & Explore Categories loaded (scroll lazy SliverList smoothly)
      expect(find.text('Civil & Interiors'), findsOneWidget);
      final mainScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Explore Categories'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('Explore Categories'), findsOneWidget);
      expect(find.text('Cement & Concrete'), findsOneWidget);

      // New Launches switching collection updates displayed products
      await tester.scrollUntilVisible(
        find.text('Soft-Close Cabinet Hinge'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('New Launches'), findsOneWidget);
      expect(find.text('Soft-Close Cabinet Hinge'), findsOneWidget);
      await tester.ensureVisible(find.text('Kitchen Systems & Hardware'));
      await tester.tap(find.text('Kitchen Systems & Hardware'));
      await tester.pumpAndSettle();
      expect(find.text('Stainless Pull-Out Basket'), findsOneWidget);

      // Promotional Offers, Featured Products, and Best Sellers (ordered per Customer Website)
      await tester.scrollUntilVisible(
        find.text('SITE500'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('SITE500'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Featured Products'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('Featured Products'), findsOneWidget);
      expect(find.text('Havells FRLS Copper Wire'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.text('Best Sellers'),
        250,
        scrollable: mainScrollable,
      );
      expect(find.text('Best Sellers'), findsOneWidget);
      expect(find.text('Contractor Best Sellers'), findsNothing);
      expect(
        find.text(
            'Most reordered materials by builders and interior contractors this week.'),
        findsNothing,
      );
      expect(find.text('Astral CPVC Pipe 1 Inch'), findsOneWidget);

      // Bottom Navigation 5 tabs exist & switch cleanly
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Categories'), findsWidgets);
      expect(find.text('Wishlist'), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);

      // Guest tapping Wishlist icon on product card redirects to /login
      final heartIcon = find.descendant(
        of: find.byKey(const Key('product_card_p-feat-1')),
        matching: find.byIcon(Icons.favorite_border_rounded),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('product_card_p-feat-1')),
        -200,
        scrollable: mainScrollable,
      );
      await tester.drag(mainScrollable, const Offset(0, 120));
      await tester.pumpAndSettle();
      await tester.tap(heartIcon);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('buildora_sign_in_prompt_dialog')),
          findsOneWidget);
      expect(find.text('Sign In Required'), findsOneWidget);

      // Selecting Continue Browsing closes prompt & stays on Home
      await tester.tap(find.byKey(const Key('signin_prompt_continue_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_search_field')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('home_search_field')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_screen_root')), findsOneWidget);
      expect(find.text('UltraTech Cement'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('search_screen_input')),
        'UltraTech Cement',
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Search all results for "UltraTech Cement"'),
          findsOneWidget);
    });

    testWidgets(
        'Home renders empty state cleanly and adapts columns responsively at 320px and 800px',
        (tester) async {
      mainAdapter.onGet(
        '/config/store',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'content': {'banners': []}
          }
        }),
      );
      mainAdapter.onGet(
        '/taxonomy',
        (s) => s.reply(200, {
          'success': true,
          'data': {'mainCategories': [], 'exploreCategories': []},
        }),
      );
      mainAdapter.onGet(
        '/new-launches',
        (s) => s.reply(200, {
          'success': true,
          'data': {'collections': [], 'products': []}
        }),
      );
      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {'coupons': [], 'promotions': [], 'products': []},
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {'success': true, 'data': []}),
        queryParameters: {'page': 1, 'limit': 24},
      );

      for (final viewport in [const Size(320, 640), const Size(800, 1200)]) {
        await tester.binding.setSurfaceSize(viewport);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureStorageProvider.overrideWithValue(mockStorage),
              apiClientProvider.overrideWithValue(apiClient),
              initialLocationProvider.overrideWithValue(RouteNames.home),
            ],
            child: const BuildoraCustomerApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Build Smart. Deliver Fast.'), findsOneWidget);
        expect(find.text('No active categories available right now.'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}
