import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/constants/api_endpoints.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/auth/data/models/auth_models.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockSocketService extends Mock implements SocketService {}

String _makeJwt({
  String sub = 'vnd-apex-01',
  String iss = 'buildora-60',
  String? role,
  String? portal,
}) {
  final header = base64Url.encode(
    utf8.encode(jsonEncode(<String, String>{'alg': 'HS256', 'typ': 'JWT'})),
  );
  final payload = base64Url.encode(
    utf8.encode(
      jsonEncode(<String, dynamic>{
        'sub': sub,
        'email': 'vendor@buildora.in',
        'iss': iss,
        if (role != null) 'role': role,
        if (portal != null) 'portal': portal,
      }),
    ),
  );
  return '$header.$payload.sig';
}

void main() {
  late AppConfig config;
  late _MockSecureStorage secureStorage;
  late _MockSocketService socketService;
  late PreferencesService preferences;
  late Dio mainDio;
  late Dio refreshDio;
  late DioAdapter mainAdapter;
  late ApiClient apiClient;
  late RemoteAuthRepository repository;
  late int sessionExpiredCalls;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferences = PreferencesService(prefs);
    secureStorage = _MockSecureStorage();
    socketService = _MockSocketService();
    sessionExpiredCalls = 0;

    config = const AppConfig(
      environment: AppEnvironment.development,
      appName: 'BUILDORA 60 Vendor',
      apiBaseUrl: 'https://api.example.test/api/v1',
      socketOriginUrl: 'https://api.example.test',
      defaultTenantId: 'tenant-buildora-blr',
      requestTimeout: Duration(seconds: 10),
      uploadTimeout: Duration(seconds: 15),
      enableDebugLogs: false,
      enableSocketRealtime: false,
    );

    mainDio = Dio(BaseOptions(baseUrl: config.apiBaseUrl));
    refreshDio = Dio(BaseOptions(baseUrl: config.apiBaseUrl));
    mainAdapter = DioAdapter(dio: mainDio, matcher: const UrlRequestMatcher());

    when(() => secureStorage.readAccessToken()).thenAnswer((_) async => null);
    when(() => secureStorage.readRefreshToken()).thenAnswer((_) async => null);
    when(
      () => secureStorage.saveTokens(
        accessToken: any(named: 'accessToken'),
        refreshToken: any(named: 'refreshToken'),
        vendorId: any(named: 'vendorId'),
      ),
    ).thenAnswer((_) async {});
    when(() => secureStorage.clearSession()).thenAnswer((_) async {});
    when(
      () => socketService.connect(
        accessToken: any(named: 'accessToken'),
        tenantId: any(named: 'tenantId'),
      ),
    ).thenReturn(null);
    when(() => socketService.disconnect()).thenReturn(null);
    when(() => socketService.dispose()).thenReturn(null);

    apiClient = ApiClient(
      config: config,
      secureStorage: secureStorage,
      preferences: preferences,
      logger: AppLogger(enabled: false),
      onSessionExpired: () async {
        sessionExpiredCalls++;
      },
      dioOverride: mainDio,
      refreshDioOverride: refreshDio,
    );

    repository = RemoteAuthRepository(
      apiClient: apiClient,
      secureStorage: secureStorage,
      preferences: preferences,
      config: config,
    );
  });

  group('RemoteAuthRepository', () {
    test('loginWithPassword persists valid vendor tokens in SecureStorage',
        () async {
      final token = _makeJwt();
      mainAdapter.onPost(
        ApiEndpoints.authLogin,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'message': 'Welcome back!',
          'token': token,
          'refreshToken': 'rf_abc123',
          'expiresIn': 604800,
          'status': 'APPROVED',
          'redirectTo': '/dashboard',
          'vendor': <String, dynamic>{
            'id': 'vnd-apex-01',
            'tenantId': 'tenant-buildora-blr',
            'status': 'APPROVED',
            'storeName': 'Supreme Materials BLR',
            'email': 'vendor@buildora.in',
          },
        }),
        data: <String, dynamic>{
          'identifier': 'vendor@buildora.in',
          'password': 'Password@1',
          'rememberMe': true,
        },
      );

      final res = await repository.loginWithPassword(
        identifier: 'vendor@buildora.in',
        password: 'Password@1',
      );

      expect(res.vendor.vendorId, 'vnd-apex-01');
      expect(res.vendor.accountStatus, VendorAccountStatus.approved);
      verify(
        () => secureStorage.saveTokens(
          accessToken: token,
          refreshToken: 'rf_abc123',
          vendorId: 'vnd-apex-01',
        ),
      ).called(1);
    });

    test('rejects non-vendor JWT token without storing credentials', () async {
      final customerToken = _makeJwt(sub: 'cust-99', role: 'CUSTOMER');
      mainAdapter.onPost(
        ApiEndpoints.authLogin,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'token': customerToken,
          'refreshToken': 'rf_cust',
          'vendor': <String, dynamic>{
            'id': 'cust-99',
            'status': 'APPROVED',
          },
        }),
      );

      await expectLater(
        () => repository.loginWithPassword(
          identifier: 'cust@buildora.in',
          password: 'Password@1',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.forbidden),
        ),
      );
      verifyNever(
        () => secureStorage.saveTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
          vendorId: any(named: 'vendorId'),
        ),
      );
    });

    test('maps 401 invalid credentials and 429 ACCOUNT_LOCKED cleanly',
        () async {
      mainAdapter.onPost(
        ApiEndpoints.authLogin,
        (server) => server.reply(401, <String, dynamic>{
          'success': false,
          'code': 'INVALID_CREDENTIALS',
          'message': 'Invalid password. 4 attempt(s) remaining.',
        }),
      );

      await expectLater(
        () => repository.loginWithPassword(
          identifier: 'vendor@buildora.in',
          password: 'Wrong@123',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.unauthorized)
              .having((e) => e.errorCode, 'errorCode', 'INVALID_CREDENTIALS'),
        ),
      );

      mainAdapter.onPost(
        ApiEndpoints.authLogin,
        (server) => server.reply(429, <String, dynamic>{
          'success': false,
          'code': 'ACCOUNT_LOCKED',
          'minutesRemaining': 15,
          'message': 'Account is temporarily locked.',
        }),
      );

      await expectLater(
        () => repository.loginWithPassword(
          identifier: 'vendor@buildora.in',
          password: 'Wrong@123',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.accountLocked)
              .having((e) => e.errorCode, 'errorCode', 'ACCOUNT_LOCKED'),
        ),
      );
    });

    test('sendOtp, verifyOtp, and loginWithOtp handle success and failures',
        () async {
      mainAdapter.onPost(
        ApiEndpoints.authSendOtp,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'message': 'OTP sent',
          'cooldownSeconds': 60,
          'deliveryProvider': 'DUMMY_OTP',
        }),
      );

      final sendRes = await repository.sendOtp(
        identifier: '9845012345',
        type: VendorOtpType.login,
      );
      expect(sendRes.cooldownSeconds, 60);

      mainAdapter.onPost(
        ApiEndpoints.authVerifyOtp,
        (server) => server.reply(400, <String, dynamic>{
          'message':
              'Verification code has expired. Please request a new code.',
        }),
      );
      await expectLater(
        () => repository.verifyOtp(
          identifier: '9845012345',
          type: VendorOtpType.registrationMobile,
          otp: '123456',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.validation),
        ),
      );

      final otpToken = _makeJwt();
      mainAdapter.onPost(
        ApiEndpoints.authLoginOtp,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'token': otpToken,
          'refreshToken': 'rf_otp',
          'status': 'UNDER_REVIEW',
          'vendor': <String, dynamic>{
            'id': 'vnd-apex-01',
            'status': 'UNDER_REVIEW',
            'applicationId': 'APP-2026-01',
          },
        }),
      );
      final loginRes = await repository.loginWithOtp(
        identifier: '9845012345',
        otp: '654321',
      );
      expect(loginRes.vendor.accountStatus, VendorAccountStatus.pendingReview);
    });

    test('registerStep1, saveRegistrationDraft, and lookupPincode work',
        () async {
      final draftToken = _makeJwt(sub: 'vnd-reg-1');
      mainAdapter.onPost(
        ApiEndpoints.registrationStep1,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'vendorId': 'vnd-reg-1',
          'step': 2,
          'token': draftToken,
          'refreshToken': 'rf_draft',
          'vendor': <String, dynamic>{
            'id': 'vnd-reg-1',
            'status': 'DRAFT',
            'name': 'Rajesh Sharma',
            'email': 'rajesh@apex.in',
            'phone': '9845012345',
            'isEmailVerified': true,
            'isPhoneVerified': true,
            'registrationStep': 2,
          },
        }),
      );

      final step1Res = await repository.registerStep1(
        const RegistrationStep1Request(
          ownerName: 'Rajesh Sharma',
          email: 'rajesh@apex.in',
          phone: '9845012345',
          password: 'Password@1',
          confirmPassword: 'Password@1',
        ),
      );
      expect(step1Res.vendor.accountStatus, VendorAccountStatus.draft);
      expect(step1Res.vendor.registrationStep, 2);

      mainAdapter.onGet(
        ApiEndpoints.pincodeLookup('560058'),
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'pincode': '560058',
          'country': 'India',
          'state': 'Karnataka',
          'city': 'Bengaluru',
          'district': 'Bengaluru Urban',
          'localities': <String>['Peenya'],
        }),
      );
      final pinRes = await repository.lookupPincode('560058');
      expect(pinRes.city, 'Bengaluru');
    });

    test('forgotPasswordSendOtp and forgotPasswordReset execute cleanly',
        () async {
      mainAdapter.onPost(
        ApiEndpoints.authForgotPasswordSendOtp,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'message': 'Code sent',
          'cooldownSeconds': 60,
        }),
      );
      final otpRes = await repository.forgotPasswordSendOtp(
        identifier: 'vendor@buildora.in',
      );
      expect(otpRes.cooldownSeconds, 60);

      mainAdapter.onPost(
        ApiEndpoints.authForgotPasswordReset,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'message': 'Password reset successfully.',
        }),
      );
      final resetMsg = await repository.forgotPasswordReset(
        identifier: 'vendor@buildora.in',
        otp: '123456',
        newPassword: 'NewPassword@1',
        confirmPassword: 'NewPassword@1',
      );
      expect(resetMsg, 'Password reset successfully.');
    });
  });

  group('AuthSessionNotifier', () {
    Future<ProviderContainer> makeContainer() async {
      final prefs = await SharedPreferences.getInstance();
      return ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageServiceProvider.overrideWithValue(secureStorage),
          authRepositoryProvider.overrideWithValue(repository),
          socketServiceProvider.overrideWithValue(socketService),
        ],
      );
    }

    test('initializeSession restores valid vendor session and connects socket',
        () async {
      final token = _makeJwt();
      when(() => secureStorage.readAccessToken())
          .thenAnswer((_) async => token);
      when(() => secureStorage.readRefreshToken())
          .thenAnswer((_) async => 'rf_1');

      mainAdapter.onGet(
        ApiEndpoints.authMe,
        (server) => server.reply(200, <String, dynamic>{
          'success': true,
          'status': 'APPROVED',
          'redirectTo': '/dashboard',
          'vendor': <String, dynamic>{
            'id': 'vnd-apex-01',
            'tenantId': 'tenant-buildora-blr',
            'status': 'APPROVED',
            'storeName': 'Supreme Materials BLR',
          },
        }),
      );

      final container = await makeContainer();
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initializeSession();

      final auth = container.read(authSessionProvider);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.vendor?.vendorId, 'vnd-apex-01');
      verify(
        () => socketService.connect(
          accessToken: token,
          tenantId: 'tenant-buildora-blr',
        ),
      ).called(1);
    });

    test('initializeSession clears session and rejects non-vendor role JWT',
        () async {
      final badToken = _makeJwt(sub: 'cust-1', portal: 'CUSTOMER');
      when(() => secureStorage.readAccessToken())
          .thenAnswer((_) async => badToken);

      final container = await makeContainer();
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initializeSession();

      final auth = container.read(authSessionProvider);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.errorMessage, contains('Unauthorized role'));
      verify(() => secureStorage.clearSession()).called(1);
      verify(() => socketService.disconnect()).called(1);
    });

    test('signOut clears credentials even when server logout fails', () async {
      mainAdapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(500, <String, dynamic>{'message': 'Down'}),
      );

      final container = await makeContainer();
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).setAuthenticatedVendor(
            const VendorSessionSummary(
              vendorId: 'vnd-apex-01',
              tenantId: 'tenant-buildora-blr',
              accountStatus: VendorAccountStatus.approved,
            ),
          );
      expect(container.read(authSessionProvider).isAuthenticated, isTrue);

      await container.read(authSessionProvider.notifier).signOut();

      expect(container.read(authSessionProvider).isAuthenticated, isFalse);
      verify(() => secureStorage.clearSession()).called(1);
      verify(() => socketService.disconnect()).called(1);
      expect(sessionExpiredCalls, 0);
    });
  });
}
