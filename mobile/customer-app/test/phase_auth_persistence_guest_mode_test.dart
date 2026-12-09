import 'dart:io';
import 'dart:ui' as ui;

import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/connectivity_provider.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/splash/presentation/controllers/startup_controller.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _artifactDir =
    r'C:\Users\moort\.gemini\antigravity\brain\7fa1c09c-afb9-4094-8b1c-76031d7b91be';

bool _fontsLoaded = false;
Future<void> _loadReadableFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final segoeRegular = File(r'C:\Windows\Fonts\segoeui.ttf');
  final segoeBold = File(r'C:\Windows\Fonts\segoeuib.ttf');
  if (segoeRegular.existsSync()) {
    for (final family in [
      'Roboto',
      'Inter_regular',
      'Inter_medium',
      'Inter_semiBold',
      'Inter_bold',
      'Inter',
      '.AppleSystemUIFont',
    ]) {
      final loader = FontLoader(family)
        ..addFont(
            Future.value(ByteData.sublistView(segoeRegular.readAsBytesSync())));
      if (segoeBold.existsSync()) {
        loader.addFont(
            Future.value(ByteData.sublistView(segoeBold.readAsBytesSync())));
      }
      await loader.load();
    }
  }
  final iconFile = File(
      r'C:\src\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf');
  if (iconFile.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _saveScreenshot(
  WidgetTester tester,
  Key boundaryKey,
  String filename,
) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final renderObj =
        tester.renderObject(find.byKey(boundaryKey)) as RenderRepaintBoundary;
    final img = await renderObj.toImage(pixelRatio: 2.0);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData != null) {
      final dir = Directory(_artifactDir);
      if (dir.existsSync()) {
        File('$_artifactDir${Platform.pathSeparator}$filename')
            .writeAsBytesSync(byteData.buffer.asUint8List());
      }
    }
    img.dispose();
  });
}

class _InMemorySecureStorage extends SecureStorageService {
  String? accessToken;
  String? refreshToken;
  String? userJson;
  int? expiresAtMs;
  bool guestMode = false;

  _InMemorySecureStorage({
    this.accessToken,
    this.refreshToken,
    this.userJson,
    this.expiresAtMs,
  });

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<String?> getUserJson() async => userJson;

  @override
  Future<int?> getSessionExpiresAtMs() async => expiresAtMs;

  @override
  Future<bool> isGuestMode() async => guestMode;

  @override
  Future<void> setGuestMode(bool enabled) async {
    guestMode = enabled;
  }

  @override
  Future<void> saveSessionExpirySeconds(int? expiresInSeconds) async {
    if (expiresInSeconds != null && expiresInSeconds > 0) {
      expiresAtMs =
          DateTime.now().millisecondsSinceEpoch + (expiresInSeconds * 1000);
    }
  }

  @override
  Future<void> saveAccessToken(String token) async {
    accessToken = token;
  }

  @override
  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    this.accessToken = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      this.refreshToken = refreshToken;
    }
    if (userJson != null) {
      this.userJson = userJson;
    }
    guestMode = false;
  }

  @override
  Future<void> clearSession() async {
    accessToken = null;
    refreshToken = null;
    userJson = null;
    expiresAtMs = null;
    guestMode = false;
  }
}

class _PublicCatalogHomeRepo implements HomeRepository {
  static const _cement = HomeProduct(
    id: 'p-guest-cement-1',
    name: 'UltraTech OPC 53 Cement',
    slug: 'ultratech-opc-53-cement',
    brand: 'UltraTech',
    price: 395,
    mrp: 440,
    discountPercent: 10,
    unit: '50 Kg Bag',
    availableStock: 80,
    inStock: true,
    isAsap60: true,
    vendorId: 'vnd-1',
    vendorName: 'Apex Depot',
  );

  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners(
          {CancelToken? cancelToken}) async =>
      (banners: const <HomeBanner>[], storeCity: 'Bengaluru');

  @override
  Future<
      ({
        List<HomeCategory> exploreCategories,
        List<HomeCategory> quickCategories
      })> loadCategories({CancelToken? cancelToken}) async => (
        exploreCategories: const <HomeCategory>[
          HomeCategory(
            id: 'cat-1',
            name: 'Civil & Interiors',
            slug: 'civil-interiors',
            productCount: 4,
          ),
        ],
        quickCategories: const <HomeCategory>[
          HomeCategory(
            id: 'cat-1',
            name: 'Civil & Interiors',
            slug: 'civil-interiors',
            productCount: 4,
          ),
        ],
      );

  @override
  Future<
      ({
        List<HomeNewLaunchCollection> collections,
        List<HomeProduct> newLaunchProducts,
      })> loadNewLaunches({CancelToken? cancelToken}) async => (
        collections: const <HomeNewLaunchCollection>[],
        newLaunchProducts: const <HomeProduct>[],
      );

  @override
  Future<List<HomeProduct>> loadProducts({
    int page = 1,
    int limit = 24,
    String? sortBy,
    CancelToken? cancelToken,
  }) async =>
      const [_cement];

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
        items: const [_cement],
        page: 1,
        total: 1,
        totalPages: 1,
        hasMore: false,
      );

  @override
  Future<({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[],
          );

  @override
  Future<int> loadUnreadNotificationCount({CancelToken? cancelToken}) async =>
      0;

  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation(
          {CancelToken? cancelToken}) async =>
      null;
}

BuildoraApiClient _buildMockApiClient(
  _InMemorySecureStorage storage, {
  Future<void> Function()? onSessionExpired,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
  final refreshDio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
  return BuildoraApiClient(
    config: const AppConfig(
      env: AppEnvironment.development,
      apiBaseUrl: 'http://localhost:3000/api/v1',
      tenantId: 'tenant-buildora-blr',
      appName: 'BUILDORA 60',
    ),
    secureStorage: storage,
    onSessionExpired: onSessionExpired,
    customDio: dio,
    customRefreshDio: refreshDio,
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  setUpAll(_loadReadableFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 9 End-to-End Authentication, Persistence & Guest Mode', () {
    testWidgets(
        'Scenario A — First-Time User: Splash -> Sign In (screenshot) -> OTP Login -> Home',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemorySecureStorage();
      final client = _buildMockApiClient(storage);
      final adapter = DioAdapter(dio: client.dio);
      adapter.onPost(
        '/auth/request-otp',
        (s) => s.reply(200, {
          'success': true,
          'message': 'OTP sent successfully',
          'cooldownSeconds': 30,
          'devOtp': '4821',
          'otpMode': 'development',
        }),
        data: {'phone': '9876543210'},
      );
      adapter.onPost(
        '/auth/verify-otp',
        (s) => s.reply(200, {
          'success': true,
          'token': 'jwt-first-login',
          'refreshToken': 'ref-first-login',
          'expiresIn': 86400,
          'user': {
            'id': 'cust-9876543210',
            'name': 'Arjun Builder',
            'phone': '9876543210',
          },
        }),
        data: {'phone': '9876543210', 'otp': '4821'},
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
          homeRepositoryProvider.overrideWithValue(_PublicCatalogHomeRepo()),
          splashMinimumDurationProvider
              .overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      addTearDown(container.dispose);

      const boundaryKey = Key('capture_signin_screen');
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: UncontrolledProviderScope(
            container: container,
            child: const BuildoraCustomerApp(),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Build Smart. Deliver Fast.'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      // Lands directly on redesigned Sign In screen (never Home first, no Create Account CTA)
      expect(find.byKey(const Key('login_screen_root')), findsOneWidget);
      expect(find.text('Sign in to Your Account'), findsOneWidget);
      expect(find.text('Create Account'), findsNothing);
      expect(find.byKey(const Key('home_screen_root')), findsNothing);

      await _saveScreenshot(tester, boundaryKey, 'after_signin_redesigned.png');

      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '9876543210');
      await tester.tap(find.byKey(const Key('login_submit_otp_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Verify Your Mobile Number'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('otp_box_0')), '4821');
      await tester.pump();
      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.tap(find.text('Verify OTP'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).status,
          AuthStatus.authenticated);
      expect(await storage.getAccessToken(), 'jwt-first-login');
      expect(await storage.getRefreshToken(), 'ref-first-login');
      expect(storage.guestMode, isFalse);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Scenario B & F — Returning Authenticated & Session Expiry / Refresh Token Recovery',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();

      // Part 1: Expired local access token -> automatic refresh succeeds -> Home
      final validRefreshStorage = _InMemorySecureStorage(
        accessToken: 'jwt-stale-local',
        refreshToken: 'ref-good-1',
        expiresAtMs: DateTime.now().millisecondsSinceEpoch - 60000,
      );
      final clientGood = _buildMockApiClient(validRefreshStorage);
      final goodAdapter = DioAdapter(dio: clientGood.dio);
      goodAdapter.onPost(
        '/auth/refresh',
        (s) => s.reply(200, {
          'success': true,
          'token': 'jwt-refreshed-fresh',
          'expiresIn': 3600,
        }),
        data: {'refreshToken': 'ref-good-1'},
      );
      goodAdapter.onGet(
        '/auth/session',
        (s) => s.reply(200, {
          'authenticated': true,
          'user': {'id': 'cust-ret', 'name': 'Karthik Contractor'},
        }),
      );

      final container1 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(validRefreshStorage),
          apiClientProvider.overrideWithValue(clientGood),
          homeRepositoryProvider.overrideWithValue(_PublicCatalogHomeRepo()),
          splashMinimumDurationProvider
              .overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      addTearDown(container1.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container1,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(container1.read(authFoundationProvider).status,
          AuthStatus.authenticated);
      expect(validRefreshStorage.accessToken, 'jwt-refreshed-fresh');
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);

      // Part 2: Invalid refresh token -> clears credentials -> SessionExpired -> Sign In Page
      final badRefreshStorage = _InMemorySecureStorage(
        accessToken: 'jwt-stale-local',
        refreshToken: 'ref-revoked',
        expiresAtMs: DateTime.now().millisecondsSinceEpoch - 60000,
      );
      final clientBad = _buildMockApiClient(badRefreshStorage);
      final badAdapter = DioAdapter(dio: clientBad.dio);
      badAdapter.onPost(
        '/auth/refresh',
        (s) => s.reply(401, {'message': 'Invalid or expired refresh token.'}),
        data: {'refreshToken': 'ref-revoked'},
      );

      final container2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(badRefreshStorage),
          apiClientProvider.overrideWithValue(clientBad),
          splashMinimumDurationProvider
              .overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      addTearDown(container2.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container2,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(container2.read(authFoundationProvider).status,
          AuthStatus.sessionExpired);
      expect(badRefreshStorage.accessToken, isNull);
      expect(find.byKey(const Key('login_screen_root')), findsOneWidget);
    });

    testWidgets(
        'Scenario C, D & E — Sign Out enters Guest Mode -> Guest Browsing -> Add to Cart Prompt -> Login & Return',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemorySecureStorage(
        accessToken: 'jwt-signed-in',
        refreshToken: 'ref-signed-in',
        userJson: '{"id":"cust-1","name":"Arjun"}',
      );
      final client = _buildMockApiClient(storage);
      final adapter = DioAdapter(dio: client.dio);
      adapter.onPost('/auth/logout', (s) => s.reply(200, {'success': true}));
      adapter.onGet(
        '/customer/profile',
        (s) => s.reply(200, {
          'id': 'cust-1',
          'name': 'Arjun',
          'phone': '9876543210',
        }),
      );
      adapter.onPost(
        '/auth/request-otp',
        (s) => s.reply(200, {
          'success': true,
          'message': 'OTP sent',
          'devOtp': '7788',
          'otpMode': 'development',
        }),
        data: {'phone': '9876543210'},
      );
      adapter.onPost(
        '/auth/verify-otp',
        (s) => s.reply(200, {
          'success': true,
          'token': 'jwt-resigned',
          'refreshToken': 'ref-resigned',
          'user': {'id': 'cust-1', 'name': 'Arjun', 'phone': '9876543210'},
        }),
        data: {'phone': '9876543210', 'otp': '7788'},
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
          isOfflineProvider.overrideWithValue(false),
          homeRepositoryProvider.overrideWithValue(_PublicCatalogHomeRepo()),
          initialLocationProvider.overrideWithValue(RouteNames.account),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authFoundationProvider.notifier).hydrateLocalSession();

      const boundaryKey = Key('capture_guest_prompt');
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: UncontrolledProviderScope(
            container: container,
            child: const BuildoraCustomerApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scenario C: Sign Out from Account -> immediately shows dedicated Sign In Account screen in Guest Mode
      await tester.ensureVisible(find.byKey(const Key('account_nav_sign_out')));
      await tester.tap(find.byKey(const Key('account_nav_sign_out')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_dialog_confirm_btn')));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).status, AuthStatus.guest);
      expect(storage.guestMode, isTrue);
      expect(storage.accessToken, isNull);
      expect(find.byKey(const Key('account_guest_screen_root')), findsOneWidget);
      expect(find.byKey(const Key('account_dashboard_screen_root')), findsNothing);
      expect(find.text('Sign in to Your Account'), findsOneWidget);
      expect(find.text('Login / Sign Up with OTP'), findsOneWidget);
      expect(find.text('Material Estimator'), findsOneWidget);
      expect(find.text('Construction Calculator'), findsOneWidget);
      expect(find.text('Support & FAQs'), findsOneWidget);
      expect(find.text('Knowledge Hub'), findsOneWidget);

      // Switch to Home tab for Guest Browsing -> Add to Cart Sign In prompt
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);

      // Scenario E: Guest taps Add to Cart -> Sign In Required prompt appears
      final verticalScroll = find
          .byWidgetPredicate(
            (w) =>
                w is Scrollable &&
                w.axisDirection == AxisDirection.down &&
                w.physics is AlwaysScrollableScrollPhysics,
          )
          .first;
      final productCard = find.byKey(const Key('product_card_p-guest-cement-1'));
      await tester.scrollUntilVisible(
        productCard,
        250,
        scrollable: verticalScroll,
      );
      await tester.pumpAndSettle();
      final addBtn = find.descendant(
        of: productCard,
        matching: find.textContaining('ADD'),
      );
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('buildora_sign_in_prompt_dialog')),
          findsOneWidget);
      expect(find.text('Sign In Required'), findsOneWidget);

      await _saveScreenshot(
          tester, boundaryKey, 'after_guest_signin_prompt.png');

      // Continue Browsing keeps user in Guest Mode on Home
      await tester.tap(find.byKey(const Key('signin_prompt_continue_btn')));
      await tester.pumpAndSettle();
      expect(container.read(authFoundationProvider).status, AuthStatus.guest);
      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);

      // Tapping Wishlist & Orders bottom nav show Sign In Required prompt inside tabs
      await tester.tap(find.text('Wishlist').last);
      await tester.pumpAndSettle();
      expect(find.text('Sign In Required'), findsOneWidget);

      await tester.tap(find.text('Orders').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders_guest_prompt')), findsOneWidget);

      // User taps Sign In from Orders prompt -> completes OTP -> returns cleanly
      await tester.tap(find.byKey(const Key('orders_login_cta')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '9876543210');
      await tester.tap(find.byKey(const Key('login_submit_otp_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('otp_box_0')), '7788');
      await tester.pump();
      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.tap(find.text('Verify OTP'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).isAuthenticated, isTrue);
      expect(find.text('My Orders'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Status Bar uses dark icons on light surface and GoRouter refreshListenable clears protected routes on logout',
      (tester) async {
        expect(AppTheme.lightSystemUiOverlayStyle.statusBarIconBrightness,
            Brightness.dark);
        expect(AppTheme.lightSystemUiOverlayStyle.statusBarBrightness,
            Brightness.light);
        expect(AppTheme.lightTheme.appBarTheme.systemOverlayStyle,
            AppTheme.lightSystemUiOverlayStyle);

        final storage = _InMemorySecureStorage(
          accessToken: 'jwt-access-token',
          refreshToken: 'jwt-refresh-token',
          userJson: '{"id":"cust-sb-01","name":"Ramesh"}',
        );
        final apiClient = _buildMockApiClient(storage);
        final adapter = DioAdapter(dio: apiClient.dio);
        adapter.onPost('/auth/logout', (s) => s.reply(200, {'success': true}));
        adapter.onGet(
          '/customer/profile',
          (s) => s.reply(200, {
            'success': true,
            'data': {'id': 'cust-sb-01', 'name': 'Ramesh', 'phone': '9876543210'},
          }),
        );
        adapter.onGet('/orders', (s) => s.reply(200, {'success': true, 'data': []}));
        adapter.onGet('/wallet', (s) => s.reply(200, {'success': true, 'data': {'balance': 0}}));
        adapter.onGet('/wallet/transactions', (s) => s.reply(200, {'success': true, 'data': []}));
        adapter.onGet('/wishlist', (s) => s.reply(200, {'success': true, 'data': []}));

        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(apiClient),
            isOfflineProvider.overrideWithValue(false),
            homeRepositoryProvider.overrideWithValue(_PublicCatalogHomeRepo()),
            initialLocationProvider.overrideWithValue(RouteNames.home),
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

        // Verify root AnnotatedRegion enforces dark status bar icons on light background
        final regions = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        );
        expect(
          regions.any((r) => r.value == AppTheme.lightSystemUiOverlayStyle),
          isTrue,
        );

        // Navigate to protected Overview screen, then log out -> refreshListenable redirects away cleanly
        final router = container.read(appRouterProvider);
        router.go(RouteNames.accountOverview);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(router.state.matchedLocation, RouteNames.accountOverview);

        await tester.runAsync(() async {
          await container.read(authFoundationProvider.notifier).logout();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(router.state.matchedLocation, isNot(RouteNames.accountOverview));

        router.go(RouteNames.account);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(container.read(authFoundationProvider).status, AuthStatus.guest);
        expect(find.byKey(const Key('account_guest_screen_root')), findsOneWidget);
        expect(router.canPop(), isFalse);
      },
    );
  });
}
