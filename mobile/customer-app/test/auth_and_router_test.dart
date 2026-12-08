import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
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

class _IdleHomeRepo implements HomeRepository {
  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners(
          {CancelToken? cancelToken}) async =>
      (banners: const <HomeBanner>[], storeCity: null);
  @override
  Future<({List<HomeCategory> exploreCategories, List<HomeCategory> quickCategories})>
      loadCategories({CancelToken? cancelToken}) async => (
            quickCategories: const <HomeCategory>[],
            exploreCategories: const <HomeCategory>[]
          );
  @override
  Future<({List<HomeProduct> dealProducts, List<HomeDealOffer> offers})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[]
          );
  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation(
          {CancelToken? cancelToken}) async =>
      null;
  @override
  Future<({List<HomeNewLaunchCollection> collections, List<HomeProduct> newLaunchProducts})>
      loadNewLaunches({CancelToken? cancelToken}) async => (
            collections: const <HomeNewLaunchCollection>[],
            newLaunchProducts: const <HomeProduct>[]
          );
  @override
  Future<List<HomeProduct>> loadProducts(
          {int page = 1,
          int limit = 24,
          String? sortBy,
          CancelToken? cancelToken}) async =>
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AuthFoundationNotifier', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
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

    test('sets unauthenticated when no stored access token exists', () async {
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).restoreSession();
      expect(
        container.read(authFoundationProvider).status,
        AuthStatus.unauthenticatedFirstLaunch,
      );
    });

    test('restores authenticated session via /auth/session & clears on logout',
        () async {
      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => 'jwt-valid');
      when(() => mockStorage.getRefreshToken())
          .thenAnswer((_) async => 'ref-valid');

      mainAdapter.onGet(
        '/auth/session',
        (server) => server.reply(200, {
          'authenticated': true,
          'user': {'id': 'cust-9988', 'name': 'Arjun Verma'},
        }),
      );
      mainAdapter.onPost(
        '/auth/logout',
        (server) => server.reply(200, {'success': true}),
        data: {'refreshToken': 'ref-valid'},
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).restoreSession();
      final authState = container.read(authFoundationProvider);
      expect(authState.status, AuthStatus.authenticated);
      expect(authState.customerId, 'cust-9988');
      expect(authState.displayName, 'Arjun Verma');

      await container.read(authFoundationProvider.notifier).logout();
      expect(
        container.read(authFoundationProvider).status,
        AuthStatus.guest,
      );
      verify(() => mockStorage.clearSession()).called(1);
    });
  });

  group('GoRouter Auth Guards & Unknown Routes', () {
    testWidgets(
        'redirects unauthenticated protected routes to /login and handles 404',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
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

      // Tapping Orders tab as guest shows friendly Sign In Required prompt
      await tester.tap(find.text('Orders').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders_guest_prompt')), findsOneWidget);
      expect(find.text('Sign In Required'), findsOneWidget);

      // Navigating to protected /checkout while unauthenticated redirects to /login?from=%2Fcheckout
      container.read(appRouterProvider).go(RouteNames.checkout);
      await tester.pumpAndSettle();
      expect(find.text('Sign in to Your Account'), findsOneWidget);
      expect(find.text('Login / Sign Up with OTP'), findsOneWidget);

      // Navigating to unknown path renders Page Not Found + Back to Home
      container.read(appRouterProvider).go('/does-not-exist');
      await tester.pumpAndSettle();
      expect(find.text('Page Not Found'), findsOneWidget);

      await tester.tap(find.text('Back to Home'));
      await tester.pumpAndSettle();
      expect(
          container
              .read(appRouterProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          RouteNames.home);
    });
  });
}
