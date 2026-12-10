import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/auth/presentation/providers/auth_providers.dart';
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

  group('Phase 3 - Auth State, Repository & Token Management', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
        'buildora_selected_pincode': '560072',
        'buildora_selected_city': 'Bengaluru',
        'buildora_guest_cart_json': '[{"id":"prod-1"}]',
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
      when(() => mockStorage.saveAccessToken(any())).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});

      apiClient = BuildoraApiClient(
        config: config,
        secureStorage: mockStorage,
        customDio: mainDio,
        customRefreshDio: refreshDio,
      );
    });

    test(
        'Production environment suppresses devOtp display even if payload contains one',
        () async {
      const prodConfig = AppConfig(
        env: AppEnvironment.production,
        apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
        tenantId: 'tenant-buildora-blr',
        appName: 'BUILDORA 60',
      );
      final prodDio = Dio(BaseOptions(baseUrl: prodConfig.apiBaseUrl));
      final prodAdapter = DioAdapter(dio: prodDio);
      prodAdapter.onPost(
        '/auth/request-otp',
        (s) => s.reply(200, {
          'success': true,
          'message': 'OTP sent',
          'otpMode': 'development',
          'devOtp': '4321',
        }),
        data: {'phone': '9876543210'},
      );
      final prodClient = BuildoraApiClient(
        config: prodConfig,
        secureStorage: mockStorage,
        customDio: prodDio,
        customRefreshDio: Dio(BaseOptions(baseUrl: prodConfig.apiBaseUrl)),
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(prodConfig),
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(prodClient),
        ],
      );
      addTearDown(container.dispose);

      final result = await container
          .read(authRepositoryProvider)
          .requestOtp(phone: '9876543210');
      expect(result.devOtp, isNull);
      expect(result.otpMode, isNull);
    });

    test(
        'Session restore refreshes expired JWT via /auth/refresh when refreshToken exists',
        () async {
      var activeAccessToken = 'expired-access-jwt';
      when(() => mockStorage.getAccessToken())
          .thenAnswer((_) async => activeAccessToken);
      when(() => mockStorage.getRefreshToken())
          .thenAnswer((_) async => 'valid-refresh-jwt');
      when(() => mockStorage.saveAccessToken('fresh-access-jwt'))
          .thenAnswer((_) async {
        activeAccessToken = 'fresh-access-jwt';
      });

      mainAdapter.onGet(
        '/auth/session',
        (server) => server.reply(200, {'authenticated': false, 'user': null}),
        headers: <String, dynamic>{
          'Authorization': 'Bearer expired-access-jwt'
        },
      );
      mainAdapter.onGet(
        '/auth/session',
        (server) => server.reply(200, {
          'authenticated': true,
          'user': {'id': 'cust-9876543210', 'name': 'Arjun Verma'},
        }),
        headers: <String, dynamic>{'Authorization': 'Bearer fresh-access-jwt'},
      );
      mainAdapter.onPost(
        '/auth/refresh',
        (server) =>
            server.reply(200, {'success': true, 'token': 'fresh-access-jwt'}),
        data: {'refreshToken': 'valid-refresh-jwt'},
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
      final state = container.read(authFoundationProvider);
      expect(state.status, AuthStatus.authenticated);
      expect(state.displayName, 'Arjun Verma');
      verify(() => mockStorage.saveAccessToken('fresh-access-jwt')).called(1);
    });

    test(
        'Logout clears tokens & guest cart while preserving onboarding & pincode',
        () async {
      when(() => mockStorage.getRefreshToken())
          .thenAnswer((_) async => 'refresh-123');
      mainAdapter.onPost(
        '/auth/logout',
        (server) => server.reply(200, {'success': true}),
        data: {'refreshToken': 'refresh-123'},
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authFoundationProvider.notifier).logout();

      expect(container.read(authFoundationProvider).status,
          AuthStatus.guest);
      verify(() => mockStorage.clearSession()).called(1);
      expect(container.read(localCacheProvider).hasCompletedOnboarding, isTrue);
      expect(container.read(localCacheProvider).selectedPincode, '560072');
      expect(container.read(localCacheProvider).getGuestCartItems(), isEmpty);
    });

    test(
        'Login -> 429 cooldown error & suspended 403 error are handled gracefully',
        () async {
      mainAdapter.onPost(
        '/auth/request-otp',
        (server) => server.reply(429, {
          'code': 'OTP_COOLDOWN',
          'retryAfterSeconds': 22,
          'message': 'Please wait 22s before requesting a new OTP.',
        }),
        data: {'phone': '9876543210'},
      );
      mainAdapter.onPost(
        '/auth/request-otp',
        (server) => server.reply(200, {
          'success': true,
          'message': 'OTP sent',
          'cooldownSeconds': 30,
        }),
        data: {'phone': '9999999999'},
      );
      mainAdapter.onPost(
        '/auth/verify-otp',
        (server) => server.reply(403, {
          'message': 'Your account has been suspended by Buildora Compliance.',
        }),
        data: {'phone': '9999999999', 'otp': '1234', 'name': 'Rajesh Kumar'},
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      container.read(loginProvider.notifier).updateFullName('Rajesh Kumar');
      container.read(loginProvider.notifier).updatePhone('9876543210');
      final firstOk = await container.read(loginProvider.notifier).submit();
      expect(firstOk, isFalse);
      expect(container.read(loginProvider).serverError, contains('22s'));

      container.read(loginProvider.notifier).updatePhone('9999999999');
      final secondOk = await container.read(loginProvider.notifier).submit();
      expect(secondOk, isTrue);

      container.read(otpVerificationProvider.notifier).updateOtp('1234');
      final verifyOk =
          await container.read(otpVerificationProvider.notifier).verifyOtp();
      expect(verifyOk, isFalse);
      expect(
        container.read(otpVerificationProvider).errorMessage,
        contains('suspended'),
      );
    });
  });

  group('Phase 3 - Login, Registration & OTP UI & GoRouter Flows', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(
          {'buildora_onboarding_completed': true});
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

    testWidgets(
        'Full protected-route redirect -> Login -> Paste OTP -> Redirects back & Account Logout',
        (tester) async {
      mainAdapter.onPost(
        '/auth/request-otp',
        (server) => server.reply(200, {
          'success': true,
          'message': 'OTP sent successfully to +91 9876543210',
          'cooldownSeconds': 30,
          'expiresInSeconds': 300,
          'otpMode': 'development',
          'devOtp': '4821',
        }),
        data: {'phone': '9876543210'},
      );
      mainAdapter.onPost(
        '/auth/verify-otp',
        (server) => server.reply(200, {
          'success': true,
          'message': 'Authentication successful',
          'token': 'jwt-access-1',
          'refreshToken': 'jwt-refresh-1',
          'user': {
            'id': 'cust-9876543210',
            'name': 'Arjun Verma',
            'phone': '9876543210',
            'email': 'arjun.verma@buildora.com',
          },
        }),
        data: {'phone': '9876543210', 'otp': '4821'},
      );
      mainAdapter.onPost(
        '/auth/logout',
        (server) => server.reply(200, {'success': true}),
        data: {},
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

      // Unauthenticated guest user taps Orders tab -> shows Sign In Required prompt -> taps Sign In -> /login?from=%2Forders
      await tester.tap(find.text('Orders').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders_guest_prompt')), findsOneWidget);
      await tester.tap(find.byKey(const Key('orders_login_cta')));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to BUILDORA 60'), findsOneWidget);
      expect(find.byKey(const Key('auth_name_input')), findsOneWidget);

      // Invalid phone inline validation check
      await tester.enterText(
          find.byKey(const Key('auth_name_input')), 'Rajesh Kumar');
      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '12345');
      await tester.pump();
      expect(find.text('Enter a valid 10-digit Indian mobile number.'),
          findsOneWidget);

      // Valid Indian mobile -> navigates to OTP Verification screen
      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '9876543210');
      await tester.pump();
      await tester.tap(find.byKey(const Key('login_submit_otp_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Verify Your Mobile Number'), findsOneWidget);
      expect(find.textContaining('+91 ******3210'), findsOneWidget);
      expect(find.textContaining('4821'), findsOneWidget);
      expect(find.textContaining('Resend OTP ('), findsOneWidget);

      // Paste / Fill OTP into first box -> distributes across all 4 boxes
      await tester.enterText(find.byKey(const Key('otp_box_0')), '4821');
      await tester.pump();

      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.tap(find.text('Verify OTP'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Verification Successful!'), findsOneWidget);

      // Advance past celebratory transition -> lands on originally requested /orders route!
      await tester.pump(const Duration(milliseconds: 750));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).isAuthenticated, isTrue);
      expect(find.text('My Orders'), findsOneWidget);

      // Navigate to Account tab -> Sign Out -> Confirm dialog
      await tester.tap(find.text('Account').last);
      await tester.pumpAndSettle();
      expect(find.text('My Account'), findsOneWidget);
      expect(find.byKey(const Key('account_navigation_menu_card')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('account_nav_sign_out')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account_nav_sign_out')));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure you want to sign out of BUILDORA 60?'),
          findsOneWidget);
      await tester.tap(find.text('Sign Out').last);
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).isAuthenticated, isFalse);
      expect(find.byKey(const Key('account_guest_screen_root')), findsOneWidget);
    });

    testWidgets(
        'Registration flow validates fields, preserves inputs on Change Number & verifies on small screen',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      mainAdapter.onPost(
        '/auth/request-otp',
        (server) => server.reply(200, {
          'success': true,
          'message': 'OTP sent',
          'cooldownSeconds': 30,
        }),
        data: {'phone': '9123456789'},
      );
      mainAdapter.onPost(
        '/auth/verify-otp',
        (server) => server.reply(200, {
          'success': true,
          'message': 'Authentication successful',
          'token': 'jwt-reg-1',
          'refreshToken': 'ref-reg-1',
          'user': {
            'id': 'cust-9123456789',
            'name': 'Ramesh Builder',
            'phone': '9123456789',
            'email': 'ramesh@infra.in',
          },
        }),
        data: {
          'phone': '9123456789',
          'otp': '5511',
          'name': 'Ramesh Builder',
          'email': 'ramesh@infra.in',
        },
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.register),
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
      expect(tester.takeException(), isNull);

      expect(find.text('Create Your Account'), findsOneWidget);

      // Missing Full Name + invalid Email check
      await tester.enterText(
          find.byKey(const Key('register_email_input')), 'bad-email');
      await tester.ensureVisible(find.text('Send Verification OTP'));
      await tester.tap(find.text('Send Verification OTP'));
      await tester.pump();
      expect(find.text('Please enter your full name.'), findsOneWidget);
      expect(find.text('Please enter a valid email address.'), findsOneWidget);

      // Enter valid Registration details
      await tester.enterText(
          find.byKey(const Key('register_name_input')), 'Ramesh Builder');
      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '9123456789');
      await tester.enterText(
          find.byKey(const Key('register_email_input')), 'ramesh@infra.in');
      await tester.ensureVisible(find.text('Send Verification OTP'));
      await tester.tap(find.text('Send Verification OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Verify Your Mobile Number'), findsOneWidget);

      // Tap Change Mobile Number -> returns to Registration with entered details preserved
      await tester.ensureVisible(find.text('Change Mobile Number'));
      await tester.tap(find.text('Change Mobile Number'));
      await tester.pumpAndSettle();

      expect(find.text('Create Your Account'), findsOneWidget);
      expect(container.read(registrationProvider).fullName, 'Ramesh Builder');
      expect(container.read(registrationProvider).email, 'ramesh@infra.in');

      // Re-submit & enter OTP digit by digit
      await tester.ensureVisible(find.text('Send Verification OTP'));
      await tester.tap(find.text('Send Verification OTP'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('otp_box_0')), '5');
      await tester.enterText(find.byKey(const Key('otp_box_1')), '5');
      await tester.enterText(find.byKey(const Key('otp_box_2')), '1');
      await tester.enterText(find.byKey(const Key('otp_box_3')), '1');
      await tester.pump();

      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.tap(find.text('Verify OTP'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(container.read(authFoundationProvider).isAuthenticated, isTrue);
      expect(
          container.read(authFoundationProvider).displayName, 'Ramesh Builder');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Login screen rejects non-Indian numbers and omits separate Create Account CTA',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.login),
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

      expect(find.text('Create Account'), findsNothing);
      await tester.enterText(
          find.byKey(const Key('auth_name_input')), 'Rajesh Kumar');
      await tester.enterText(
          find.byKey(const Key('auth_phone_input')), '501234567');
      await tester.pump();

      expect(
        find.text('Enter a valid 10-digit Indian mobile number.'),
        findsOneWidget,
      );
    });

    testWidgets('Guest returning from protected Login prompt can return to browsing',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.login),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authFoundationProvider.notifier).enterGuestMode();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_back_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
      expect(container.read(authFoundationProvider).status, AuthStatus.guest);
    });
  });
}
