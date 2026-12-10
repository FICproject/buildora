import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
import 'package:buildora_delivery_partner/app/router/route_guards.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/auth_state.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/errors/app_exception.dart';
import 'package:buildora_delivery_partner/core/network/network_info.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/core/utils/validators.dart';
import 'package:buildora_delivery_partner/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:buildora_delivery_partner/features/authentication/presentation/providers/auth_providers.dart';
import 'package:buildora_delivery_partner/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:buildora_delivery_partner/features/dashboard/data/services/device_readiness_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:buildora_delivery_partner/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _StubReadinessService extends DeviceReadinessService {
  _StubReadinessService() : super(NetworkInfo());

  @override
  Future<DeviceReadinessSnapshot> checkReadiness() async =>
      const DeviceReadinessSnapshot(
        networkConnected: true,
        locationServiceEnabled: true,
        locationPermissionGranted: true,
      );
}

class MockSecureStorage extends Mock implements FlutterSecureStorage {}

class InMemorySecureStorage implements FlutterSecureStorage {
  final Map<String, String> store = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      store.remove(key);
    } else {
      store[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      store[key];

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    store.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _partnerJson({
  String id = 'dp-101',
  String fullName = 'Ramesh Kumar',
  String phone = '9876543210',
  String role = 'DELIVERY_PARTNER',
  String status = 'APPROVED',
  String? rejectionReason,
  String? suspensionReason,
}) =>
    {
      'id': id,
      'tenantId': AppConstants.defaultTenantId,
      'fullName': fullName,
      'phone': phone,
      'email': 'ramesh@buildora.in',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560001',
      'role': role,
      'status': status,
      'kycStatus': status == 'APPROVED' ? 'VERIFIED' : 'NOT_SUBMITTED',
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (suspensionReason != null) 'suspensionReason': suspensionReason,
      'isPhoneVerified': true,
      'termsAccepted': true,
    };

void main() {
  const testConfig = AppConfig(
    env: AppEnvironment.development,
    appName: AppConstants.appDisplayName,
    apiBaseUrl: 'http://localhost:3000/api/v1',
    tenantId: AppConstants.defaultTenantId,
    firebaseConfigured: false,
    enableDebugLogs: false,
  );

  group('Phase 3 – Validators', () {
    test('validates Indian mobile, pincode, email, and OTP cleanly', () {
      expect(Validators.indianMobile('9876543210'), isNull);
      expect(Validators.indianMobile('+91 9876543210'), isNull);
      expect(Validators.indianMobile('1234567890'), isNotNull);
      expect(Validators.indianMobile('98765'), isNotNull);

      expect(Validators.indianPincode('560001'), isNull);
      expect(Validators.indianPincode('060001'), isNotNull);
      expect(Validators.indianPincode('56001'), isNotNull);

      expect(Validators.emailAddress('', required: false), isNull);
      expect(Validators.emailAddress('rider@buildora.in'), isNull);
      expect(Validators.emailAddress('not-an-email'), isNotNull);

      expect(Validators.otpCode('4829'), isNull);
      expect(Validators.otpCode('48'), isNotNull);
    });
  });

  group('Phase 3 – AuthRepositoryImpl, Token Storage & Role Isolation', () {
    late InMemorySecureStorage memStorage;
    late TokenStorage tokenStorage;
    late Dio dio;
    late DioAdapter adapter;
    late AuthRepositoryImpl repo;

    setUp(() {
      memStorage = InMemorySecureStorage();
      tokenStorage = TokenStorage(SecureStorageService(storage: memStorage));
      dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
      adapter = DioAdapter(dio: dio);
      final apiClient = ApiClient(
        config: testConfig,
        tokenStorage: tokenStorage,
        customDio: dio,
      );
      repo = AuthRepositoryImpl(
        remote: AuthRemoteDataSource(apiClient),
        tokenStorage: tokenStorage,
      );
    });

    test('LOGIN verifyOtp persists access + refresh tokens and partner JSON',
        () async {
      adapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(200, {
          'success': true,
          'role': 'DELIVERY_PARTNER',
          'token': 'dp-access-jwt',
          'refreshToken': 'dp-refresh-jwt',
          'expiresIn': 86400,
          'accountStatus': 'APPROVED',
          'partner': _partnerJson(),
        }),
        data: {
          'phone': '9876543210',
          'otp': '4829',
          'purpose': 'LOGIN',
          'challengeToken': 'chal-1',
        },
      );

      final result = await repo.verifyOtp(
        phone: '9876543210',
        otp: '4829',
        purpose: 'LOGIN',
        challengeToken: 'chal-1',
      );

      expect(result.partner?.fullName, 'Ramesh Kumar');
      expect(await tokenStorage.getAccessToken(), 'dp-access-jwt');
      expect(await tokenStorage.getRefreshToken(), 'dp-refresh-jwt');
      expect(await tokenStorage.getSessionProfileJson(),
          contains('DELIVERY_PARTNER'));
    });

    test('rejects non-DELIVERY_PARTNER role cleanly and wipes tokens',
        () async {
      adapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(200, {
          'success': true,
          'role': 'CUSTOMER',
          'token': 'cust-jwt',
          'refreshToken': 'cust-refresh',
          'partner': _partnerJson(role: 'CUSTOMER'),
        }),
        data: {
          'phone': '9876543210',
          'otp': '4829',
          'purpose': 'LOGIN',
        },
      );

      await expectLater(
        repo.verifyOtp(
          phone: '9876543210',
          otp: '4829',
          purpose: 'LOGIN',
        ),
        throwsA(isA<ForbiddenException>()),
      );
      expect(await tokenStorage.getAccessToken(), isNull);
      expect(await tokenStorage.getRefreshToken(), isNull);
    });

    test('logout revokes session remotely and clears secure storage', () async {
      await tokenStorage.saveSession(
        accessToken: 'acc-1',
        refreshToken: 'ref-1',
        profileJson: jsonEncode(_partnerJson()),
      );

      adapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(200, {'success': true}),
        data: {'refreshToken': 'ref-1'},
      );

      await repo.logout();
      expect(await tokenStorage.getAccessToken(), isNull);
      expect(await tokenStorage.getRefreshToken(), isNull);
      expect(await tokenStorage.getSessionProfileJson(), isNull);
    });
  });

  group('Phase 3 – AuthSessionNotifier & Status Route Guards', () {
    test('RouteGuards enforces status destinations strictly', () {
      const kycPending = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'KYC_PENDING',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.dashboard,
          authState: kycPending,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );

      const underReview = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'PENDING_VERIFICATION',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.kyc,
          authState: underReview,
          onboardingCompleted: true,
        ),
        RoutePaths.accountStatus,
      );

      const suspended = AuthSessionState(
        status: AuthStatus.suspended,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'SUSPENDED',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.deliveryRequests,
          authState: suspended,
          onboardingCompleted: true,
        ),
        RoutePaths.accountStatus,
      );

      const approved = AuthSessionState(
        status: AuthStatus.authenticated,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'APPROVED',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.login,
          authState: approved,
          onboardingCompleted: true,
        ),
        RoutePaths.dashboard,
      );
    });

    test('restoreSession validates live backend session and wipes invalid role',
        () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.prefOnboardingCompletedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final memStorage = InMemorySecureStorage();
      final tokenStorage =
          TokenStorage(SecureStorageService(storage: memStorage));
      final dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
      final adapter = DioAdapter(dio: dio);

      await tokenStorage.saveSession(
        accessToken: 'dp-token-valid',
        refreshToken: 'dp-refresh-valid',
        profileJson: jsonEncode(_partnerJson(status: 'APPROVED')),
      );

      adapter.onGet(
        ApiEndpoints.authSession,
        (server) => server.reply(200, {
          'authenticated': true,
          'role': 'DELIVERY_PARTNER',
          'accountStatus': 'SUSPENDED',
          'partner': _partnerJson(
            status: 'SUSPENDED',
            suspensionReason: 'Audit verification hold',
          ),
        }),
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(testConfig),
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider
              .overrideWithValue(SecureStorageService(storage: memStorage)),
          apiClientProvider.overrideWithValue(
            ApiClient(
              config: testConfig,
              tokenStorage: tokenStorage,
              customDio: dio,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).restoreSession();
      final state = container.read(authSessionProvider);
      expect(state.status, AuthStatus.suspended);
      expect(state.statusReason, 'Audit verification hold');

      // Now simulate poisoned CUSTOMER role in secure storage
      await tokenStorage.saveSession(
        accessToken: 'fake-cust-token',
        profileJson: jsonEncode(_partnerJson(role: 'CUSTOMER')),
      );
      await container.read(authSessionProvider.notifier).restoreSession();
      expect(container.read(authSessionProvider).status,
          AuthStatus.unauthenticated);
      expect(await tokenStorage.getAccessToken(), isNull);
    });
  });

  group('Phase 3 – End-to-End Widget & GoRouter Auth Flows', () {
    Future<
        ({
          ProviderContainer container,
          DioAdapter adapter,
          InMemorySecureStorage storage
        })> buildAppHarness({
      bool onboardingCompleted = true,
    }) async {
      SharedPreferences.setMockInitialValues({
        if (onboardingCompleted) AppConstants.prefOnboardingCompletedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final memStorage = InMemorySecureStorage();
      final secureService = SecureStorageService(storage: memStorage);
      final tokenStorage = TokenStorage(secureService);
      final dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
      final adapter = DioAdapter(dio: dio);

      final apiClient = ApiClient(
        config: testConfig,
        tokenStorage: tokenStorage,
        customDio: dio,
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(testConfig),
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(secureService),
          apiClientProvider.overrideWithValue(apiClient),
          dashboardEnableSocketProvider.overrideWithValue(false),
          deviceReadinessServiceProvider
              .overrideWithValue(_StubReadinessService()),
          splashMinDurationProvider
              .overrideWithValue(const Duration(milliseconds: 50)),
        ],
      );

      return (container: container, adapter: adapter, storage: memStorage);
    }

    testWidgets(
        'Login -> OTP -> Approved Partner -> Dashboard -> Logout returns to Login',
        (tester) async {
      final harness = await buildAppHarness();
      addTearDown(harness.container.dispose);

      harness.adapter.onPost(
        ApiEndpoints.authRequestOtp,
        (server) => server.reply(200, {
          'success': true,
          'phone': '9876543210',
          'purpose': 'LOGIN',
          'challengeToken': 'chal-login-1',
          'expiresInSeconds': 300,
          'resendAfterSeconds': 30,
          'devMode': true,
          'devOtp': '123456',
        }),
        data: {'phone': '9876543210', 'purpose': 'LOGIN'},
      );

      harness.adapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(200, {
          'success': true,
          'role': 'DELIVERY_PARTNER',
          'token': 'dp-jwt-live',
          'refreshToken': 'dp-rf-live',
          'expiresIn': 86400,
          'accountStatus': 'APPROVED',
          'partner': _partnerJson(status: 'APPROVED'),
        }),
        data: {
          'phone': '9876543210',
          'otp': '123456',
          'purpose': 'LOGIN',
          'challengeToken': 'chal-login-1',
        },
      );

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'partner': _partnerJson(status: 'APPROVED'),
            'availability': {
              'status': 'OFFLINE',
              'isOnline': false,
              'canGoOnline': true,
              'canGoOffline': false,
            },
            'todaySummary': {},
            'deliverySummary': {},
            'earnings': {'configured': false},
            'performance': {'completedDeliveries': 0},
            'recentActivity': [],
            'alerts': [],
            'unreadNotificationsCount': 0,
            'syncedAt': '2026-12-02T10:00:00.000Z',
          },
        }),
      );

      harness.adapter.onGet(
        ApiEndpoints.profile,
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'partner': _partnerJson(status: 'APPROVED'),
            'personalInfo': _partnerJson(status: 'APPROVED'),
            'kycSummary': {
              'kycStatus': 'APPROVED',
              'accountStatus': 'APPROVED',
            },
          },
        }),
      );

      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(200, {'success': true}),
        data: {'refreshToken': 'dp-rf-live'},
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('DELIVERY PARTNER'), findsOneWidget);

      await tester.enterText(
          find.byKey(const Key('login_phone_field')), '9876543210');
      await tester.tap(find.byKey(const Key('login_request_otp_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Verify Mobile OTP'), findsOneWidget);
      expect(find.text('Development Mode • Test OTP: 123456'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('otp_pinput')), '123456');
      await tester.pumpAndSettle();

      expect(find.text('Shift Availability'), findsOneWidget);
      expect(harness.storage.store[AppConstants.secureAccessTokenKey],
          'dp-jwt-live');

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('profile_logout_btn')));
      await tester.tap(find.byKey(const Key('profile_logout_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(find.text('DELIVERY PARTNER'), findsOneWidget);
      expect(harness.storage.store[AppConstants.secureAccessTokenKey], isNull);
    });

    testWidgets(
        'Registration validates terms, completes OTP + register API, and enters KYC gate',
        (tester) async {
      final harness = await buildAppHarness();
      addTearDown(harness.container.dispose);

      harness.adapter.onPost(
        ApiEndpoints.authRequestOtp,
        (server) => server.reply(200, {
          'success': true,
          'phone': '9123456789',
          'purpose': 'REGISTER',
          'challengeToken': 'chal-reg-1',
          'expiresInSeconds': 300,
          'resendAfterSeconds': 30,
          'devMode': true,
          'devOtp': '123456',
        }),
        data: {'phone': '9123456789', 'purpose': 'REGISTER'},
      );

      harness.adapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(200, {
          'success': true,
          'purpose': 'REGISTER',
          'phoneVerified': true,
          'registrationToken': 'reg-jwt-15m',
        }),
        data: {
          'phone': '9123456789',
          'otp': '123456',
          'purpose': 'REGISTER',
          'challengeToken': 'chal-reg-1',
        },
      );

      harness.adapter.onPost(
        ApiEndpoints.authRegister,
        (server) => server.reply(201, {
          'success': true,
          'role': 'DELIVERY_PARTNER',
          'token': 'dp-new-jwt',
          'refreshToken': 'dp-new-rf',
          'accountStatus': 'KYC_PENDING',
          'partner': _partnerJson(
            id: 'dp-202',
            fullName: 'Suresh Gowda',
            phone: '9123456789',
            status: 'KYC_PENDING',
          ),
        }),
        data: {
          'fullName': 'Suresh Gowda',
          'phone': '9123456789',
          'email': 'suresh@buildora.in',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560066',
          'referralCode': 'BLR60',
          'termsAccepted': true,
          'registrationToken': 'reg-jwt-15m',
        },
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_go_register_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Delivery Partner Registration'), findsOneWidget);
      expect(find.text('Step 1 of 4 • Personal'), findsOneWidget);

      await tester.enterText(
          find.byKey(const Key('reg_fullname_field')), 'Suresh Gowda');
      await tester.enterText(
          find.byKey(const Key('reg_phone_field')), '9123456789');
      await tester.enterText(
          find.byKey(const Key('reg_email_field')), 'suresh@buildora.in');

      // Pick Date of Birth via DatePicker dialog
      await tester.ensureVisible(find.byKey(const Key('reg_dob_field')));
      await tester.tap(find.byKey(const Key('reg_dob_field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Next is disabled / blocked until Step 1 mobile OTP is verified
      await tester.ensureVisible(find.byKey(const Key('reg_next_btn')));
      await tester.tap(find.byKey(const Key('reg_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 4 • Personal'), findsOneWidget);

      // Send OTP in Step 1 -> Demo OTP: 123456 appears immediately
      await tester.ensureVisible(find.byKey(const Key('reg_send_otp_btn')));
      await tester.tap(find.byKey(const Key('reg_send_otp_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Demo OTP: 123456'), findsOneWidget);

      // Incorrect OTP shows error
      await tester.enterText(find.byKey(const Key('reg_otp_field')), '000000');
      await tester.ensureVisible(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.tap(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Invalid OTP. Please enter 123456.'), findsOneWidget);

      // Enter 123456 -> Mobile Number Verified appears
      await tester.enterText(find.byKey(const Key('reg_otp_field')), '123456');
      await tester.ensureVisible(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.tap(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reg_otp_verified_badge')), findsOneWidget);
      expect(find.text('Mobile Number Verified'), findsOneWidget);

      // Advance Step 1 -> Step 2 (Address)
      await tester.ensureVisible(find.byKey(const Key('reg_next_btn')));
      await tester.tap(find.byKey(const Key('reg_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 4 • Address'), findsOneWidget);

      // Changing mobile number back on Step 1 resets OTP verification
      await tester.ensureVisible(find.byKey(const Key('reg_back_btn')));
      await tester.tap(find.byKey(const Key('reg_back_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('reg_phone_field')), '9123456788');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reg_otp_verified_badge')), findsNothing);

      // Re-verify original number and advance to Step 2
      await tester.enterText(
          find.byKey(const Key('reg_phone_field')), '9123456789');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('reg_send_otp_btn')));
      await tester.tap(find.byKey(const Key('reg_send_otp_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('reg_otp_field')), '123456');
      await tester.ensureVisible(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.tap(find.byKey(const Key('reg_verify_otp_btn')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('reg_next_btn')));
      await tester.tap(find.byKey(const Key('reg_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 4 • Address'), findsOneWidget);

      await tester.enterText(
          find.byKey(const Key('reg_pincode_field')), '560066');
      await tester.enterText(
          find.byKey(const Key('reg_referral_field')), 'BLR60');
      await tester.enterText(
          find.byKey(const Key('reg_address_field')),
          '42 Outer Ring Road, Whitefield');

      // Advance Step 2 -> Step 3 (Vehicle)
      await tester.ensureVisible(find.byKey(const Key('reg_next_btn')));
      await tester.tap(find.byKey(const Key('reg_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 4 • Vehicle'), findsOneWidget);

      // Two Wheeler hides commercial capacity & fitness permit; Tata Ace shows them
      expect(find.byKey(const Key('reg_vehicle_capacity_field')), findsNothing);
      expect(find.byKey(const Key('reg_doc_fitness')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('reg_vehicle_dropdown')));
      await tester.tap(find.byKey(const Key('reg_vehicle_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tata Ace / Mini Truck').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reg_vehicle_capacity_field')), findsOneWidget);
      expect(find.byKey(const Key('reg_doc_fitness')), findsOneWidget);

      // Complete OTP registration via RegistrationController (with Terms validation)
      final regCtrl =
          harness.container.read(registrationControllerProvider.notifier);
      final missingTermsOk = await tester.runAsync(() => regCtrl.submit(
            fullName: 'Suresh Gowda',
            phone: '9123456789',
            email: 'suresh@buildora.in',
            city: 'Bengaluru',
            stateName: 'Karnataka',
            pincode: '560066',
            referralCode: 'BLR60',
          ));
      expect(missingTermsOk, isFalse);

      regCtrl.setTermsAccepted(true);
      final ok = await tester.runAsync(() => regCtrl.submit(
            fullName: 'Suresh Gowda',
            phone: '9123456789',
            email: 'suresh@buildora.in',
            city: 'Bengaluru',
            stateName: 'Karnataka',
            pincode: '560066',
            referralCode: 'BLR60',
          ));
      expect(ok, isTrue);

      harness.container.read(appRouterProvider).push(RoutePaths.otpVerification);
      await tester.pumpAndSettle();

      expect(find.text('Verify Mobile OTP'), findsOneWidget);

      harness.adapter.onGet(
        ApiEndpoints.kycStatus,
        (server) => server.reply(200, {
          'success': true,
          'accountStatus': 'KYC_PENDING',
          'kycStatus': 'NOT_SUBMITTED',
          'canEdit': true,
          'canSubmit': false,
          'canResubmit': false,
          'missingRequirements': ['Personal Info'],
          'requirements': {
            'estimatedProcessingTime': null,
            'uploadLimits': {
              'maxFileSizeBytes': 5242880,
              'maxFileSizeMb': 5,
              'allowedExtensions': ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
            },
            'vehicleRules': {'vehicleCatalog': []},
            'mandatoryDocTypes': ['PROFILE_PHOTO', 'AADHAAR_FRONT'],
          },
          'onboarding': {
            'personalInfo': {
              'fullName': 'Suresh Gowda',
              'phone': '9123456789',
              'city': 'Bengaluru',
              'state': 'Karnataka',
              'pincode': '560066',
            },
          },
          'documents': [],
          'additionalRequests': [],
        }),
      );

      await tester.enterText(find.byKey(const Key('otp_pinput')), '123456');
      await tester.pumpAndSettle();

      expect(find.text('Complete Your Delivery Partner KYC'), findsOneWidget);
      expect(harness.container.read(authSessionProvider).accountStatus,
          'KYC_PENDING');
    });

    testWidgets(
        'Compact 320x568 viewport renders Login screen without layout overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await buildAppHarness();
      addTearDown(harness.container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('DELIVERY PARTNER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Suspended partner routes to AccountStatusScreen showing reason and signs out cleanly',
        (tester) async {
      final harness = await buildAppHarness();
      addTearDown(harness.container.dispose);

      harness.adapter.onPost(
        ApiEndpoints.authRequestOtp,
        (server) => server.reply(200, {
          'success': true,
          'phone': '9876543210',
          'purpose': 'LOGIN',
          'challengeToken': 'chal-susp-1',
          'expiresInSeconds': 300,
          'resendAfterSeconds': 30,
          'devMode': true,
          'devOtp': '123456',
        }),
        data: {'phone': '9876543210', 'purpose': 'LOGIN'},
      );

      harness.adapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(200, {
          'success': true,
          'role': 'DELIVERY_PARTNER',
          'token': 'dp-susp-jwt',
          'refreshToken': 'dp-susp-rf',
          'accountStatus': 'SUSPENDED',
          'partner': _partnerJson(
            status: 'SUSPENDED',
            suspensionReason: 'Pending safety audit review',
          ),
        }),
        data: {
          'phone': '9876543210',
          'otp': '123456',
          'purpose': 'LOGIN',
          'challengeToken': 'chal-susp-1',
        },
      );

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'partner': _partnerJson(status: 'APPROVED'),
            'availability': {
              'status': 'OFFLINE',
              'isOnline': false,
              'canGoOnline': true,
              'canGoOffline': false,
            },
            'todaySummary': {},
            'deliverySummary': {},
            'earnings': {'configured': false},
            'performance': {'completedDeliveries': 0},
            'recentActivity': [],
            'alerts': [],
            'unreadNotificationsCount': 0,
            'syncedAt': '2026-12-02T10:00:00.000Z',
          },
        }),
      );

      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(200, {'success': true}),
        data: {'refreshToken': 'dp-susp-rf'},
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byKey(const Key('login_phone_field')), '9876543210');
      await tester.tap(find.byKey(const Key('login_request_otp_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('otp_pinput')), '123456');
      await tester.pumpAndSettle();

      expect(find.text('Account Suspended'), findsOneWidget);
      expect(find.text('Reason: Pending safety audit review'), findsOneWidget);

      await tester
          .ensureVisible(find.byKey(const Key('account_status_logout_btn')));
      await tester.tap(find.byKey(const Key('account_status_logout_btn')));
      await tester.pumpAndSettle();

      expect(find.text('DELIVERY PARTNER'), findsOneWidget);
    });
  });
}
