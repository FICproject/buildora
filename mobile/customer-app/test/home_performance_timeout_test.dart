import 'dart:async';
import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/api_exceptions.dart';
import 'package:customer_app/core/network/connectivity_provider.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/splash/presentation/controllers/startup_controller.dart';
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

  group('Performance, Timeout Classification, Cache & Startup Resilience', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late DioAdapter refreshAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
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
      refreshAdapter = DioAdapter(dio: refreshDio);

      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.getRefreshToken()).thenAnswer((_) async => null);
      when(() => mockStorage.saveAccessToken(any())).thenAnswer((_) async {});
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

    test('AppConfig physical-device safe default & distinct timeout messages',
        () {
      final defaultCfg = AppConfig.fromEnvironment();
      expect(
          defaultCfg.apiBaseUrl, 'https://buildora-vl8k.onrender.com/api/v1');
      expect(defaultCfg.isHttpsConfigured, isTrue);

      final recvTimeout = mapDioException(
        DioException(
          requestOptions: RequestOptions(path: '/taxonomy'),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      expect(recvTimeout, isA<TimeoutException>());
      expect((recvTimeout as TimeoutException).kind, TimeoutKind.receive);
      expect(recvTimeout.message, contains('Server is taking longer'));

      final connTimeout = mapDioException(
        DioException(
          requestOptions: RequestOptions(path: '/products'),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      expect(connTimeout, isA<TimeoutException>());
      expect((connTimeout as TimeoutException).kind, TimeoutKind.connection);
      expect(connTimeout.message, contains('Connection timed out'));
    });

    test('Concurrent 401 requests trigger a single-flight /auth/refresh call',
        () async {
      var token = 'expired-jwt';
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => token);
      when(() => mockStorage.getRefreshToken())
          .thenAnswer((_) async => 'valid-refresh');
      when(() => mockStorage.saveAccessToken(any())).thenAnswer((inv) async {
        token = inv.positionalArguments.first as String;
      });

      var refreshCalls = 0;
      refreshAdapter.onPost(
        '/auth/refresh',
        (server) {
          refreshCalls++;
          server.reply(200, {'success': true, 'token': 'fresh-jwt'});
        },
        data: {'refreshToken': 'valid-refresh'},
      );

      for (final path in ['/orders', '/customer/profile', '/wallet']) {
        mainAdapter.onGet(
          path,
          (server) => server.reply(401, {'message': 'Expired'}),
          headers: {'Authorization': 'Bearer expired-jwt'},
        );
        mainAdapter.onGet(
          path,
          (server) => server.reply(200, {
            'success': true,
            'data': {'ok': true}
          }),
          headers: {'Authorization': 'Bearer fresh-jwt'},
        );
      }

      final results = await Future.wait([
        apiClient.get<Map<String, dynamic>>('/orders', retryOnTransient: false),
        apiClient.get<Map<String, dynamic>>('/customer/profile',
            retryOnTransient: false),
        apiClient.get<Map<String, dynamic>>('/wallet', retryOnTransient: false),
      ]);

      expect(results.length, 3);
      expect(refreshCalls, 1);
    });

    test('Transient GET 503 retries once while POST does not retry blindly',
        () async {
      var getHits = 0;
      mainAdapter.onGet('/config/store', (server) {
        server.reply(503, {'message': 'Warming up'});
      });

      // Intercept once to record attempts and swap response on retry
      mainDio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/config/store') {
              getHits++;
              if (getHits == 2) {
                return handler.resolve(
                  Response<dynamic>(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'success': true,
                      'data': {'city': 'Bengaluru'},
                    },
                  ),
                );
              }
            } else if (options.path == '/orders' && options.method == 'POST') {
              return handler.next(options);
            }
            handler.next(options);
          },
        ),
      );

      final res = await apiClient.get<Map<String, dynamic>>('/config/store');
      expect(res['city'], 'Bengaluru');
      expect(getHits, 2);

      var postHits = 0;
      mainAdapter.onPost(
        '/orders',
        (server) {
          postHits++;
          server.reply(503, {'message': 'Temporary outage'});
        },
        data: {'paymentMethod': 'COD'},
      );

      await expectLater(
        apiClient.post<dynamic>('/orders', data: {'paymentMethod': 'COD'}),
        throwsA(isA<ServerException>()),
      );
      expect(postHits, 1);
    });

    test('Home Disk Cache hydrates synchronously & survives background error',
        () async {
      final cache = LocalCacheService(prefs);
      await cache.saveHomeSectionJson('categories', {
        'mainCategories': [
          {
            'id': 'mc-1',
            'name': 'Civil & Interiors',
            'slug': 'civil-interiors',
            'isActive': true,
            'showInNavigation': true,
            'sortOrder': 1,
          }
        ],
        'exploreCategories': [
          {
            'id': 'cc-1',
            'name': 'Cement & Concrete',
            'slug': 'cement',
            'isActive': true,
            'sortOrder': 1,
            'productCount': 12,
          }
        ],
      });
      await cache.saveHomeSectionJson('products', [
        {
          'id': 'prod-cached-1',
          'name': 'UltraTech OPC 53 Bag',
          'slug': 'ultratech-opc-53',
          'brand': 'UltraTech',
          'price': 410,
          'mrp': 450,
          'unit': '50kg bag',
          'availableStock': 100,
          'inStock': true,
          'approvalStatus': 'APPROVED',
        }
      ]);

      for (final path in [
        '/config/store',
        '/taxonomy',
        '/new-launches',
        '/deals',
        '/products',
      ]) {
        mainAdapter.onGet(
          path,
          (s) => s.reply(503, {'message': 'Backend busy'}),
        );
      }

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      // Frame 0: cached slices already available with isLoading == false
      final initialState = container.read(homeProvider);
      expect(initialState.exploreCategories.isLoading, isFalse);
      expect(
          initialState.exploreCategories.data.first.name, 'Cement & Concrete');
      expect(initialState.featuredProducts.data.first.name,
          'UltraTech OPC 53 Bag');

      // Background refresh fails -> cached content remains intact without error overwrite
      await container.read(homeProvider.notifier).loadInitial();
      final afterState = container.read(homeProvider);
      expect(afterState.exploreCategories.errorMessage, isNull);
      expect(afterState.exploreCategories.data.first.name, 'Cement & Concrete');
      expect(
          afterState.featuredProducts.data.first.name, 'UltraTech OPC 53 Bag');
    });

    test(
        'StartupController does not block Splash endlessly on slow /auth/session',
        () async {
      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => 'cached-jwt');

      final slowCompleter = Completer<void>();
      addTearDown(() {
        if (!slowCompleter.isCompleted) slowCompleter.complete();
      });
      mainDio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            if (options.path == '/auth/session') {
              await slowCompleter.future;
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'authenticated': true,
                    'user': {'id': 'u-1', 'name': 'Ramesh'}
                  },
                ),
              );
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
          splashMinimumDurationProvider
              .overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      addTearDown(container.dispose);

      final sw = Stopwatch()..start();
      await container
          .read(startupControllerProvider.notifier)
          .initialize(reduceMotion: true);
      sw.stop();

      expect(container.read(startupControllerProvider).destination,
          StartupDestination.home);
      expect(container.read(authFoundationProvider).status,
          AuthStatus.authenticated);
      // Bounded ~1.2s wait instead of 20s-30s splash lock
      expect(sw.elapsedMilliseconds, lessThan(2500));
    });

    testWidgets(
        'Unified global error banner shows once when all Home sections fail empty, then recovers on Retry All',
        (tester) async {
      var failApis = true;
      mainDio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (failApis) {
              return handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.receiveTimeout,
                ),
              );
            }
            if (options.path == '/config/store') {
              return handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'city': 'Bengaluru',
                    'content': {'banners': []}
                  }
                },
              ));
            }
            if (options.path == '/taxonomy') {
              return handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'mainCategories': [],
                    'exploreCategories': [
                      {
                        'id': 'c1',
                        'name': 'TMT Steel',
                        'slug': 'tmt-steel',
                        'isActive': true,
                        'productCount': 8,
                      }
                    ],
                  }
                },
              ));
            }
            if (options.path == '/new-launches') {
              return handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {'collections': [], 'products': []}
                },
              ));
            }
            if (options.path == '/deals') {
              return handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {'coupons': [], 'promotions': [], 'products': []}
                },
              ));
            }
            if (options.path == '/products') {
              return handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': [
                    {
                      'id': 'p-rec-1',
                      'name': 'JSW Steel Rebar 12mm',
                      'slug': 'jsw-12mm',
                      'price': 640,
                      'mrp': 690,
                      'unit': 'bar',
                      'availableStock': 50,
                      'inStock': true,
                      'approvalStatus': 'APPROVED',
                    }
                  ]
                },
              ));
            }
            handler.next(options);
          },
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(mockStorage),
            apiClientProvider.overrideWithValue(apiClient),
            initialLocationProvider.overrideWithValue(RouteNames.home),
            isOfflineProvider.overrideWithValue(false),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Single unified error banner (no stacked duplicates across sections)
      expect(find.byKey(const Key('home_global_error_banner')), findsOneWidget);
      expect(
          find.text('Server is taking longer than expected. Please try again.'),
          findsOneWidget);
      expect(find.text('Retry All'), findsOneWidget);

      failApis = false;
      await tester.tap(find.text('Retry All'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_global_error_banner')), findsNothing);
      await tester.scrollUntilVisible(
        find.text('TMT Steel'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('TMT Steel'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Featured Products'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.text('JSW Steel Rebar 12mm'), findsAtLeastNWidgets(1));
    });
  });
}
