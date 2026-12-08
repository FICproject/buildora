import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/animations/app_animations.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:customer_app/features/splash/presentation/controllers/startup_controller.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:customer_app/theme/app_theme.dart';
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

  group('Phase 2 - Splash Screen & Startup Routing', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;

    setUp(() {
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

    testWidgets('First-time user: Splash -> Sign In Page (no Home before login)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.isGuestMode()).thenAnswer((_) async => false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(mockStorage),
            apiClientProvider.overrideWithValue(apiClient),
            splashMinimumDurationProvider
                .overrideWithValue(const Duration(milliseconds: 50)),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );

      // Frame 1 immediately displays SplashScreen brand + tagline (zero fake %)
      await tester.pump();
      expect(find.text('Build Smart. Deliver Fast.'), findsOneWidget);
      expect(find.text('BUILDORA 60', findRichText: true), findsOneWidget);

      // Advance past splash intro + startup delay
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // First-time user lands directly on Sign In Page without seeing Home Page
      expect(find.byKey(const Key('login_screen_root')), findsOneWidget);
      expect(find.text('Sign in to Your Account'), findsOneWidget);
      expect(find.byKey(const Key('home_screen_root')), findsNothing);
    });

    testWidgets('Returning Guest user restores Guest Mode -> Home',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.isGuestMode()).thenAnswer((_) async => true);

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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).status, AuthStatus.guest);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    });

    testWidgets('Returning authenticated user restores session -> Home',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'buildora_onboarding_completed': true});
      final prefs = await SharedPreferences.getInstance();
      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => 'jwt-valid');
      mainAdapter.onGet(
        '/auth/session',
        (server) => server.reply(200, {
          'authenticated': true,
          'user': {'id': 'cust-1', 'name': 'Ramesh'},
        }),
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).status,
          AuthStatus.authenticated);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    });

    testWidgets('Expired session without valid refresh transitions safely -> Sign In Page',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => 'jwt-expired');
      when(() => mockStorage.getRefreshToken()).thenAnswer((_) async => null);

      mainAdapter.onGet(
        '/auth/session',
        (server) => server.reply(200, {'authenticated': false, 'user': null}),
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).status,
          AuthStatus.sessionExpired);
      expect(find.byKey(const Key('login_screen_root')), findsOneWidget);
    });

    testWidgets(
        'Initialization failure shows friendly Retry UI and recovers on Retry',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.isGuestMode()).thenAnswer((_) async => false);

      var shouldFail = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(mockStorage),
            apiClientProvider.overrideWithValue(apiClient),
            splashMinimumDurationProvider
                .overrideWithValue(const Duration(milliseconds: 20)),
            startupBootstrapCheckProvider.overrideWithValue((_) async {
              if (shouldFail) throw StateError('Storage bootstrap error');
            }),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      expect(find.text('Startup Interrupted'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_screen_root')), findsOneWidget);
    });
  });

  group('Phase 2 - 3-Screen Onboarding & Persistence', () {
    testWidgets('Navigates Next, Back, Skip, Get Started & persists completion',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
            initialLocationProvider.overrideWithValue(RouteNames.onboarding),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Slide 1: Next + Skip visible, no Back
      expect(find.text('Everything You Need to Build'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Back'), findsNothing);

      // Next -> Slide 2
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Shop from Trusted Vendors'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      // Next -> Slide 3 (Get Started visible, Skip hidden)
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Delivered to Your Doorstep'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);

      // Back -> Slide 2 cleanly
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Shop from Trusted Vendors'), findsOneWidget);

      // Forward to Slide 3 -> Get Started saves completion & navigates to Home
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      expect(prefs.getBool('buildora_onboarding_completed'), isTrue);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
    });

    testWidgets(
        'Skip persists onboarding completion & responsive small phone layout holds',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
            initialLocationProvider.overrideWithValue(RouteNames.onboarding),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(prefs.getBool('buildora_onboarding_completed'), isTrue);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('Android hardware back button steps back within Onboarding',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Shop from Trusted Vendors'), findsOneWidget);

      // Trigger PopScope / system back invocation
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Everything You Need to Build'), findsOneWidget);
    });
  });

  group('Phase 2 - Reusable Animation Library & Reduced Motion', () {
    testWidgets(
        'All basic, interactive & feedback animations build and dispose without leaks',
        (tester) async {
      var counterVal = 1;
      var shakeKey = 0;
      var tabIdx = 0;
      var liked = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    const BuildoraFadeIn(child: Text('FadeIn')),
                    const BuildoraFadeOut(
                        visible: true, child: Text('FadeOut')),
                    const BuildoraSlideIn(child: Text('SlideIn')),
                    const BuildoraSlideOut(
                        dismissed: false, child: Text('SlideOut')),
                    const BuildoraScaleIn(child: Text('ScaleIn')),
                    const BuildoraScaleOut(
                        collapsed: false, child: Text('ScaleOut')),
                    const BuildoraRotation(
                        turns: 0.25, child: Icon(Icons.refresh)),
                    BuildoraHeartAnimation(
                      isLiked: liked,
                      onTap: () => setState(() => liked = !liked),
                    ),
                    BuildoraAnimatedCounter(value: counterVal),
                    BuildoraAnimatedTabStrip(
                      tabs: const ['One', 'Two'],
                      selectedIndex: tabIdx,
                      onChanged: (i) => setState(() => tabIdx = i),
                    ),
                    BuildoraErrorShake(
                      triggerKey: shakeKey,
                      child: const Text('ShakeTarget'),
                    ),
                    const BuildoraPaymentSuccessFoundation(),
                    const BuildoraOrderConfirmationFoundation(),
                    TextButton(
                      onPressed: () => setState(() {
                        counterVal++;
                        shakeKey++;
                      }),
                      child: const Text('Trigger'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Two'));
      await tester.ensureVisible(find.text('Trigger'));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.text('2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Respects MediaQuery disableAnimations (reduced motion)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              splashMinimumDurationProvider
                  .overrideWithValue(const Duration(milliseconds: 50)),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const OnboardingScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Everything You Need to Build'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(find.text('Shop from Trusted Vendors'), findsOneWidget);
    });
  });
}
