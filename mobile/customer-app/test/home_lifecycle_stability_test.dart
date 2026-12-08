import 'dart:async';
import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/logging/app_logger.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/home/presentation/widgets/home_discovery_feed_section.dart';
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

Map<String, dynamic> _prodJson(
  String id,
  String name, {
  bool isBestSeller = false,
  bool isDealOfTheDay = false,
  int discount = 12,
  double mrp = 500,
  double price = 440,
}) =>
    {
      'id': id,
      'name': name,
      'slug': '$id-slug',
      'brand': 'UltraTech',
      'price': price,
      'mrp': mrp,
      'discountPercentage': discount,
      'unit': '50kg Bag',
      'stock': 80,
      'isAsap60': true,
      'isActive': true,
      'isPublished': true,
      'approvalStatus': 'APPROVED',
      'isBestSeller': isBestSeller,
      'isDealOfTheDay': isDealOfTheDay,
      'imageUrls': const <String>[],
    };

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppLogger redacts JWTs, Bearer tokens, OTPs, and phone numbers', () {
    final sanitized = AppLogger.sanitizeForLog({
      'authorization': 'Bearer secret-token-123',
      'nested': 'Call +91 9876543210 token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig',
      'otp': '123456',
    }) as Map;

    expect(sanitized['authorization'], '***REDACTED***');
    expect(sanitized['otp'], '***REDACTED***');
    final nestedStr = sanitized['nested'].toString();
    expect(nestedStr.contains('9876543210'), isFalse);
    expect(nestedStr.contains('eyJhbGciOiJIUzI1NiJ9'), isFalse);
  });

  test('BuildoraProviderObserver captures failing provider errors safely', () {
    final prevEnabled = AppLogger.enabled;
    AppLogger.enabled = false;
    addTearDown(() => AppLogger.enabled = prevEnabled);

    final failingProvider = Provider<int>((ref) {
      throw StateError('Simulated provider failure');
    });
    final container = ProviderContainer(
      observers: [BuildoraProviderObserver()],
    );
    addTearDown(container.dispose);

    expect(() => container.read(failingProvider), throwsA(anything));
  });

  testWidgets(
      'Home Page remains stable across scrolled section mutations, tab switches, pushed routes, partial API errors & auth isBusy transitions',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SharedPreferences.setMockInitialValues({
      'buildora_onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final mockStorage = _MockSecureStorage();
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
    final mainDio = Dio(opts);
    final refreshDio = Dio(opts);
    final adapter = DioAdapter(dio: mainDio);
    final apiClient = BuildoraApiClient(
      config: config,
      secureStorage: mockStorage,
      customDio: mainDio,
      customRefreshDio: refreshDio,
    );

    var failDeals = false;
    mainDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/deals' && failDeals) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: options,
                  statusCode: 500,
                  data: {'message': 'Deals temporarily offline'},
                ),
              ),
            );
            return;
          }
          handler.next(options);
        },
      ),
    );

    adapter.onGet(
      '/config/store',
      (s) => s.reply(200, const {
        'success': true,
        'data': {
          'city': 'Bengaluru',
          'content': {
            'announcements': [
              {
                'id': 'ann-1',
                'contentType': 'ANNOUNCEMENT',
                'badge': 'PROMO',
                'title': 'Free 60-Min Site Dispatch',
                'ctaUrl': '/deals',
                'status': 'PUBLISHED',
                'position': 1,
              }
            ],
            'banners': [
              {
                'id': 'ban-1',
                'contentType': 'BANNER',
                'badge': 'EXPRESS',
                'title': '60-Min Delivery',
                'ctaUrl': '/products',
                'status': 'PUBLISHED',
                'position': 1,
              },
              {
                'id': 'ban-2',
                'contentType': 'BANNER',
                'badge': 'BULK',
                'title': 'Contractor Bulk Rates',
                'ctaUrl': '/deals',
                'status': 'PUBLISHED',
                'position': 2,
              }
            ],
          },
        },
      }),
    );
    adapter.onGet(
      '/taxonomy',
      (s) => s.reply(200, const {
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
              'productCount': 10,
            }
          ],
          'exploreCategories': [
            {
              'id': 'cat-1',
              'name': 'Cement',
              'slug': 'cement',
              'isActive': true,
              'productCount': 5,
            }
          ],
        },
      }),
    );
    adapter.onGet(
      '/new-launches',
      (s) => s.reply(200, {
        'success': true,
        'data': {
          'collections': [
            {
              'id': 'nl-1',
              'title': 'Site Monsoon Kit',
              'slug': 'monsoon-kit',
              'productCount': 1,
              'products': [_prodJson('nl-p1', 'Waterproof Compound')],
            }
          ],
          'products': [],
        },
      }),
    );
    adapter.onGet(
      '/deals',
      (s) => s.reply(200, {
        'success': true,
        'data': {
          'coupons': [],
          'promotions': [],
          'products': [
            _prodJson('dotd-1', 'OPC 53 Deal Bag', isDealOfTheDay: true),
          ],
        },
      }),
    );
    adapter.onGet(
      '/products',
      (s) => s.reply(200, {
        'success': true,
        'data': [
          _prodJson('feat-1', 'UltraTech OPC 53', isBestSeller: false),
          _prodJson('pop-1', 'JSW Steel Bar', isBestSeller: true),
        ],
        'meta': {'page': 1, 'limit': 24, 'total': 2, 'totalPages': 1},
      }),
      queryParameters: {'page': 1, 'limit': 24},
    );
    adapter.onGet(
      RegExp(r'/products.*'),
      (s) => s.reply(200, {
        'success': true,
        'data': [
          _prodJson('disc-1', 'Discovery Tile Box'),
          // Duplicate entry should safely deduplicate without key collisions
          _prodJson('disc-1', 'Discovery Tile Box'),
        ],
        'meta': {'page': 1, 'limit': 10, 'hasMore': false},
      }),
    );
    adapter.onGet(
      '/faqs',
      (s) => s.reply(200, const {'success': true, 'data': []}),
    );
    adapter.onGet(
      '/knowledge-hub',
      (s) => s.reply(200, const {'success': true, 'data': []}),
    );
    adapter.onGet(
      '/cart',
      (s) => s.reply(200, const {'success': true, 'data': {'items': []}}),
    );
    adapter.onGet(
      '/customer/wishlist',
      (s) => s.reply(200, const {'success': true, 'data': []}),
    );
    adapter.onGet(
      '/filters',
      (s) => s.reply(200, const {
        'success': true,
        'data': {'dimensions': [], 'totalMatchingProducts': 1},
      }),
    );
    adapter.onGet(
      '/products/ultratech-opc-53',
      (s) => s.reply(404, {'message': 'Not found'}),
    );
    adapter.onGet(
      '/categories/civil-interiors',
      (s) => s.reply(200, {
        'success': true,
        'level': 'MAIN',
        'data': {
          'id': 'mc-1',
          'name': 'Civil & Interiors',
          'slug': 'civil-interiors',
          'childCategories': [],
        },
      }),
    );
    adapter.onGet(
      '/categories/cement',
      (s) => s.reply(200, {
        'success': true,
        'level': 'CHILD',
        'data': {
          'id': 'cat-1',
          'name': 'Cement',
          'slug': 'cement',
          'mainCategory': {
            'id': 'mc-1',
            'name': 'Civil & Interiors',
            'slug': 'civil-interiors',
          },
          'childCategories': [],
        },
      }),
    );

    final container = ProviderContainer(
      observers: [BuildoraProviderObserver()],
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(mockStorage),
        apiClientProvider.overrideWithValue(apiClient),
        initialLocationProvider.overrideWithValue(RouteNames.home),
      ],
    );
    addTearDown(container.dispose);

    Future<void> settleFrames([int steps = 6]) async {
      for (var i = 0; i < steps; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BuildoraCustomerApp(),
      ),
    );
    await settleFrames(8);
    expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 1. Scroll down deep into Home (moving Banner & Search off-screen), then toggle
    //    announcement dismissal & Deals failure/recovery dynamically while scrolled!
    final mainScrollable = find.byType(Scrollable).first;
    await tester.drag(mainScrollable, const Offset(0, -600));
    await settleFrames();
    expect(tester.takeException(), isNull);

    container.read(homeProvider.notifier).dismissAnnouncement('ann-1');
    await settleFrames();
    expect(tester.takeException(), isNull);

    failDeals = true;
    unawaited(container.read(homeProvider.notifier).refreshAll());
    await settleFrames(12);
    expect(tester.takeException(), isNull);

    failDeals = false;
    unawaited(container.read(homeProvider.notifier).retryDeals());
    await settleFrames(12);
    expect(tester.takeException(), isNull);

    // Scroll back up to Top Bar cleanly
    await tester.drag(mainScrollable, const Offset(0, 900));
    await settleFrames();
    expect(tester.takeException(), isNull);

    // 2. Repeated bottom nav tab switching across public tabs & returning Home,
    //    plus protected Orders tab redirecting to /login and returning cleanly
    for (var cycle = 0; cycle < 3; cycle++) {
      for (final tab in ['Categories', 'Wishlist', 'Account', 'Home']) {
        await tester.tap(find.text(tab).last);
        await settleFrames();
        expect(tester.takeException(), isNull);
      }
    }
    await tester.tap(find.text('Orders').last);
    await settleFrames();
    expect(find.byKey(const Key('orders_guest_prompt')), findsOneWidget);
    expect(find.byKey(const Key('orders_continue_browsing_cta')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('orders_continue_browsing_cta')));
    await tester.tap(find.byKey(const Key('orders_continue_browsing_cta')));
    await settleFrames();
    expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 3. Open Category & return Home cleanly
    await tester.tap(find.byKey(const Key('quick_cat_civil-interiors')));
    await settleFrames();
    expect(
      find.byKey(const Key('category_detail_screen_civil-interiors')),
      findsOneWidget,
    );
    await tester.pageBack();
    await settleFrames();
    expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 4. Open Search -> push Category split-pane from top-level /search -> back -> Home cleanly
    await tester.tap(find.byKey(const Key('home_search_field')));
    await settleFrames();
    expect(tester.takeException(), isNull, reason: 'Search open threw');
    await tester.ensureVisible(
      find.descendant(
        of: find.byKey(const Key('search_shop_by_category')),
        matching: find.text('Cement'),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('search_shop_by_category')),
        matching: find.text('Cement'),
      ),
    );
    await settleFrames();
    expect(find.byKey(const Key('category_detail_screen_cement')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Search -> Category push threw');
    await tester.pageBack();
    await settleFrames();
    await tester.pageBack();
    await settleFrames();
    expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Search -> Category back threw');

    // 5. Auth display name mutation without auth status change never thrashes Home
    container.read(authFoundationProvider.notifier).updateDisplayName('Ignored Guest');
    await settleFrames();
    expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HomeDiscoveryFeedFooter initial skeleton renders cleanly inside unbounded SliverToBoxAdapter',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: HomeDiscoveryFeedFooter(
                  isInitialLoading: true,
                  isLoadingMore: false,
                  hasProducts: false,
                  hasMore: true,
                  errorMessage: null,
                  onRetry: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.byKey(const Key('home_discovery_initial_skeleton')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
