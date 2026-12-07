import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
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

class _MockSecureStorage extends Mock implements SecureStorageService {}

Map<String, dynamic> _productJson(
  String id,
  String name, {
  double price = 420,
  double mrp = 480,
  int rewardPointsPerUnit = 0,
  bool isActive = true,
  String approvalStatus = 'APPROVED',
  bool isDeleted = false,
  bool isPublished = true,
}) =>
    {
      'id': id,
      'name': name,
      'slug': id,
      'brand': 'Buildora Brand',
      'price': price,
      'mrp': mrp,
      'unit': '50kg Bag',
      'availableStock': 25,
      'inStock': true,
      'deliverySpeedAvailable': ['ASAP_60'],
      'rewardPointsPerUnit': rewardPointsPerUnit,
      'isActive': isActive,
      'approvalStatus': approvalStatus,
      'isDeleted': isDeleted,
      'isPublished': isPublished,
    };

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Customer Mobile Homepage Continuous Randomized Product Feed', () {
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

    void registerBaseHomeEndpoints() {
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
                  'badge': 'HERO',
                  'title': 'Direct Mill Supply Hero',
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
        (s) => s.reply(200, const {
          'success': true,
          'data': {'mainCategories': [], 'exploreCategories': []},
        }),
      );
      mainAdapter.onGet(
        '/new-launches',
        (s) => s.reply(200, const {
          'success': true,
          'data': {'collections': [], 'products': []},
        }),
      );
      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'coupons': [],
            'promotions': [],
            'products': [
              _productJson('p-deal-1', 'Deal Saver Cement 50kg'),
            ],
          },
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, const {'success': true, 'data': []}),
        queryParameters: {'page': 1, 'limit': 24},
      );
    }

    testWidgets(
        'Removes footer info card, renders randomized feed after Deals & Site Savings, deduplicates pages, handles retry & end-of-feed',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      registerBaseHomeEndpoints();

      final requestedSeeds = <String>[];
      final requestedPages = <int>[];
      var failPage2Once = true;

      mainDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/products' &&
                options.queryParameters['sortBy'] == 'random') {
              final p = (options.queryParameters['page'] as num?)?.toInt() ?? 1;
              final seed = (options.queryParameters['seed'] ?? '').toString();
              requestedSeeds.add(seed);
              requestedPages.add(p);

              if (p == 1) {
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'success': true,
                      'data': [
                        _productJson('feed-1', 'ACC Gold Cement',
                            rewardPointsPerUnit: 10),
                        _productJson('feed-2', 'JSW TMT Bar 12mm'),
                        _productJson('feed-3', 'Birla White Putty'),
                        _productJson('feed-4', 'Finolex PVC Conduit'),
                        // Ineligible entries must be filtered out automatically
                        _productJson('bad-inactive', 'Hidden Inactive',
                            isActive: false),
                        _productJson('bad-draft', 'Hidden Unpublished',
                            isPublished: false),
                        _productJson('bad-unapproved', 'Hidden Pending',
                            approvalStatus: 'PENDING'),
                      ],
                      'meta': {
                        'page': 1,
                        'limit': 10,
                        'total': 6,
                        'totalPages': 2,
                        'hasMore': true,
                      },
                    },
                  ),
                );
                return;
              }

              if (p == 2) {
                if (failPage2Once) {
                  failPage2Once = false;
                  handler.reject(
                    DioException(
                      requestOptions: options,
                      type: DioExceptionType.badResponse,
                      response: Response(
                        requestOptions: options,
                        statusCode: 500,
                        data: {'message': 'Temporary feed hiccup'},
                      ),
                    ),
                  );
                  return;
                }
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'success': true,
                      'data': [
                        // Duplicate feed-4 intentionally returned -> must be deduplicated cleanly
                        _productJson('feed-4', 'Finolex PVC Conduit'),
                        _productJson('feed-5', 'Asian Paints Apex Ultima'),
                        _productJson('feed-6', 'Kajaria Vitrified Floor Tile'),
                      ],
                      'meta': {
                        'page': 2,
                        'limit': 10,
                        'total': 6,
                        'totalPages': 2,
                        'hasMore': false,
                      },
                    },
                  ),
                );
                return;
              }
            }
            handler.next(options);
          },
        ),
      );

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

      // 1. Old bottom footer information card must NEVER appear
      expect(
          find.text('BUILDORA 60 • Build Smart. Deliver Fast.'), findsNothing);
      expect(
        find.text(
            'Vendor-direct fulfilment with genuine supplier inventory and GST tax invoices.'),
        findsNothing,
      );
      expect(find.text('Full Catalogue'), findsNothing);
      expect(find.text('Need Help? Support'), findsNothing);

      // 2. Scroll to Deals & Site Savings -> Discovery Feed starts right below
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Deals & Site Savings'),
        240,
        scrollable: scrollable,
      );
      expect(find.text('Deals & Site Savings'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_discovery_feed_header')),
        240,
        scrollable: scrollable,
      );
      expect(
          find.byKey(const Key('home_discovery_feed_header')), findsOneWidget);
      expect(find.text('ACC Gold Cement'), findsOneWidget);
      expect(find.text('JSW TMT Bar 12mm'), findsOneWidget);
      expect(find.text('Per 50kg Bag • +10 pts'), findsOneWidget);

      // Verify clean 2-column mobile layout at 390x844 (side-by-side Row 1)
      final firstCardTopLeft =
          tester.getTopLeft(find.text('ACC Gold Cement'));
      final secondCardTopLeft =
          tester.getTopLeft(find.text('JSW TMT Bar 12mm'));
      expect((firstCardTopLeft.dy - secondCardTopLeft.dy).abs(), lessThan(4.0));
      expect(firstCardTopLeft.dx, lessThan(secondCardTopLeft.dx));

      // Ineligible items never rendered
      expect(find.text('Hidden Inactive'), findsNothing);
      expect(find.text('Hidden Unpublished'), findsNothing);
      expect(find.text('Hidden Pending'), findsNothing);

      // 3. Scroll down to bottom -> triggers page 2 (fails first -> Retry recovers without blanking page 1!)
      await tester.scrollUntilVisible(
        find.byKey(const Key('home_discovery_retry_btn')),
        260,
        scrollable: scrollable,
      );
      await tester.drag(scrollable, const Offset(0, -140));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_discovery_error_bar')), findsOneWidget);
      expect(find.text('Finolex PVC Conduit'), findsOneWidget);
      expect(container.read(homeProvider).discoveryProducts.length, 4);

      await tester.tap(find.byKey(const Key('home_discovery_retry_btn')));
      await tester.pumpAndSettle();

      // 4. Page 2 products appended with deduplicated feed-4 and end-of-feed message displayed
      await tester.scrollUntilVisible(
        find.byKey(const Key('home_discovery_end_message')),
        260,
        scrollable: scrollable,
      );
      expect(
        find.text("You've explored all available products."),
        findsOneWidget,
      );
      expect(
        container
            .read(homeProvider)
            .discoveryProducts
            .map((p) => p.id)
            .toList(),
        ['feed-1', 'feed-2', 'feed-3', 'feed-4', 'feed-5', 'feed-6'],
      );
      expect(find.text('Kajaria Vitrified Floor Tile'), findsOneWidget);

      // Consistent non-empty session seed sent across pages
      expect(requestedSeeds.toSet().length, 1);
      expect(requestedSeeds.first.isNotEmpty, isTrue);
      expect(requestedPages, [1, 2, 2]);
      expect(tester.takeException(), isNull);
    });
  });
}
