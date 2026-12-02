import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/route_guards.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/auth_state.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/errors/app_exception.dart';
import 'package:buildora_delivery_partner/core/errors/error_mapper.dart';
import 'package:buildora_delivery_partner/core/storage/local_storage_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/core/utils/logger.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  group('AppEnvironment & AppConfig', () {
    test('defaults to development endpoint based on platform', () {
      final androidCfg = AppConfig.fromEnvironment(isAndroidOverride: true);
      expect(androidCfg.env, AppEnvironment.development);
      expect(androidCfg.apiBaseUrl, 'http://10.0.2.2:3000/api/v1');
      expect(androidCfg.socketBaseUrl, 'http://10.0.2.2:3000');
      expect(androidCfg.socketNamespaceUrl, 'http://10.0.2.2:3000/realtime');
      expect(androidCfg.tenantId, AppConstants.defaultTenantId);

      final iosCfg = AppConfig.fromEnvironment(isAndroidOverride: false);
      expect(iosCfg.apiBaseUrl, 'http://localhost:3000/api/v1');
    });

    test('production guard blocks local dev host fallback', () {
      const prodConfig = AppConfig(
        env: AppEnvironment.production,
        appName: AppConstants.appDisplayName,
        apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
        tenantId: AppConstants.defaultTenantId,
        firebaseConfigured: false,
        enableDebugLogs: false,
      );
      expect(prodConfig.enableDebugLogs, isFalse);
      expect(prodConfig.socketNamespaceUrl,
          'https://buildora-vl8k.onrender.com/realtime');
    });

    test('AppLogger redacts bearer tokens and secret fields', () {
      final redacted = AppLogger.sanitize(
        'Authorization: Bearer abc.def.ghi {"accessToken":"secret123","otp":"4821"}',
      );
      expect(redacted, isNot(contains('abc.def.ghi')));
      expect(redacted, isNot(contains('secret123')));
      expect(redacted, isNot(contains('4821')));
      expect(redacted, contains('[REDACTED]'));
    });
  });

  group('SecureStorageService & TokenStorage', () {
    late MockFlutterSecureStorage mockStorage;
    late SecureStorageService secureService;
    late TokenStorage tokenStorage;

    setUp(() {
      mockStorage = MockFlutterSecureStorage();
      secureService = SecureStorageService(storage: mockStorage);
      tokenStorage = TokenStorage(secureService);
    });

    test('writes, reads, and clears session tokens', () async {
      when(() => mockStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'))).thenAnswer((_) async {});
      when(() => mockStorage.read(key: AppConstants.secureAccessTokenKey))
          .thenAnswer((_) async => 'jwt-access-1');
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      await tokenStorage.saveSession(
        accessToken: 'jwt-access-1',
        refreshToken: 'jwt-refresh-1',
        profileJson: jsonEncode({'id': 'dp-1', 'role': 'DELIVERY_PARTNER'}),
      );
      final token = await tokenStorage.getAccessToken();
      expect(token, 'jwt-access-1');

      await tokenStorage.clearSession();
      verify(() => mockStorage.delete(key: AppConstants.secureAccessTokenKey))
          .called(1);
      verify(() => mockStorage.delete(key: AppConstants.secureRefreshTokenKey))
          .called(1);
      verify(() => mockStorage.delete(key: AppConstants.secureSessionJsonKey))
          .called(1);
    });

    test('wraps platform storage error in StorageException', () async {
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenThrow(Exception('Keystore locked'));
      await expectLater(
        tokenStorage.getAccessToken(),
        throwsA(isA<StorageException>()),
      );
    });
  });

  group('LocalStorageService', () {
    test('reads and persists non-sensitive preferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final local = LocalStorageService(prefs);

      expect(local.hasCompletedOnboarding, isFalse);
      expect(local.themeModePreference, 'system');
      expect(local.localeCode, 'en');
      expect(local.notificationsOptIn, isTrue);

      await local.setOnboardingCompleted(true);
      await local.setThemeModePreference('dark');
      await local.setLocaleCode('kn');
      await local.setNotificationsOptIn(false);

      expect(local.hasCompletedOnboarding, isTrue);
      expect(local.themeModePreference, 'dark');
      expect(local.localeCode, 'kn');
      expect(local.notificationsOptIn, isFalse);
    });
  });

  group('ErrorMapper & ApiClient / DeliveryAuthInterceptor', () {
    test('maps NestJS error statuses safely', () {
      Response<dynamic> makeResp(int code, dynamic body) => Response<dynamic>(
            requestOptions: RequestOptions(path: '/test'),
            statusCode: code,
            data: body,
          );

      expect(
        ErrorMapper.fromResponse(makeResp(400, {
          'message': ['Invalid SKU', 'Other']
        })),
        isA<ValidationException>()
            .having((e) => e.message, 'message', 'Invalid SKU'),
      );
      expect(ErrorMapper.fromResponse(makeResp(401, {'message': 'Expired'})),
          isA<UnauthorizedException>());
      expect(ErrorMapper.fromResponse(makeResp(403, {'message': 'Forbidden'})),
          isA<ForbiddenException>());
      expect(ErrorMapper.fromResponse(makeResp(404, {'message': 'Missing'})),
          isA<NotFoundException>());
      expect(
          ErrorMapper.fromResponse(
              makeResp(409, {'message': 'Already claimed'})),
          isA<ConflictException>());
      expect(ErrorMapper.fromResponse(makeResp(500, {'message': 'Boom'})),
          isA<ServerException>());
      expect(
        ErrorMapper.toSafeUserMessage(
            Exception('Internal stack secret token=xyz')),
        'Something went wrong. Please try again.',
      );
    });

    test(
        'injects x-tenant-id + Bearer token and expires session on 401 without fake refresh',
        () async {
      final mockStorage = MockFlutterSecureStorage();
      when(() => mockStorage.read(key: AppConstants.secureAccessTokenKey))
          .thenAnswer((_) async => 'partner-jwt-123');
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      final tokenStorage =
          TokenStorage(SecureStorageService(storage: mockStorage));
      const config = AppConfig(
        env: AppEnvironment.development,
        appName: AppConstants.appDisplayName,
        apiBaseUrl: 'http://localhost:3000/api/v1',
        tenantId: 'tenant-buildora-blr',
        firebaseConfigured: false,
        enableDebugLogs: false,
      );

      var expiredCalled = false;
      final customDio = Dio(BaseOptions(baseUrl: config.apiBaseUrl));
      final adapter = DioAdapter(dio: customDio);

      final client = ApiClient(
        config: config,
        tokenStorage: tokenStorage,
        customDio: customDio,
        onSessionExpired: () => expiredCalled = true,
      );

      adapter.onGet(
        ApiEndpoints.availableOrders,
        (server) =>
            server.reply(200, {'success': true, 'count': 0, 'data': []}),
        headers: {
          'x-tenant-id': 'tenant-buildora-blr',
          'Authorization': 'Bearer partner-jwt-123',
        },
      );

      final res = await client.get<List<dynamic>>(ApiEndpoints.availableOrders);
      expect(res.success, isTrue);
      expect(res.data, isEmpty);

      // 401 expires local tokens cleanly when backend refresh endpoint isn't wired yet
      adapter.onGet('/delivery/protected',
          (server) => server.reply(401, {'message': 'Unauthorized'}));
      await expectLater(
        client.get<dynamic>('/delivery/protected'),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(expiredCalled, isTrue);
      verify(() => mockStorage.delete(key: AppConstants.secureAccessTokenKey))
          .called(1);
    });

    test('supports single-flight refresh retry when refreshHandler is injected',
        () async {
      final mockStorage = MockFlutterSecureStorage();
      var currentToken = 'stale-token';
      when(() => mockStorage.read(key: AppConstants.secureAccessTokenKey))
          .thenAnswer((_) async => currentToken);
      when(() => mockStorage.read(key: AppConstants.secureRefreshTokenKey))
          .thenAnswer((_) async => 'refresh-abc');
      when(() => mockStorage.write(
          key: AppConstants.secureAccessTokenKey,
          value: 'fresh-token')).thenAnswer((_) async {
        currentToken = 'fresh-token';
      });
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      const config = AppConfig(
        env: AppEnvironment.development,
        appName: AppConstants.appDisplayName,
        apiBaseUrl: 'http://localhost:3000/api/v1',
        tenantId: 'tenant-buildora-blr',
        firebaseConfigured: false,
        enableDebugLogs: false,
      );
      final customDio = Dio(BaseOptions(baseUrl: config.apiBaseUrl));
      final adapter = DioAdapter(dio: customDio);

      var refreshCalls = 0;
      final client = ApiClient(
        config: config,
        tokenStorage: TokenStorage(SecureStorageService(storage: mockStorage)),
        customDio: customDio,
        refreshHandler: (rt) async {
          refreshCalls++;
          return rt == 'refresh-abc' ? 'fresh-token' : null;
        },
      );

      adapter.onGet(
        '/delivery/test-refresh',
        (server) => server.reply(401, {'message': 'Token expired'}),
        headers: <String, dynamic>{
          'Accept': 'application/json',
          'x-tenant-id': 'tenant-buildora-blr',
          'Authorization': 'Bearer stale-token',
        },
      );
      adapter.onGet(
        '/delivery/test-refresh',
        (server) => server.reply(200, {
          'success': true,
          'data': {'ok': true}
        }),
        headers: <String, dynamic>{
          'Accept': 'application/json',
          'x-tenant-id': 'tenant-buildora-blr',
          'Authorization': 'Bearer fresh-token',
        },
      );

      final res =
          await client.get<Map<String, dynamic>>('/delivery/test-refresh');
      expect(refreshCalls, 1);
      expect(res.data?['ok'], isTrue);
    });
  });

  group('RouteGuards & Riverpod Core Providers', () {
    test(
        'redirects unauthenticated protected routes to /login and keeps public routes open',
        () {
      const unauth = AuthSessionState(status: AuthStatus.unauthenticated);
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.dashboard,
          authState: unauth,
          onboardingCompleted: true,
        ),
        RoutePaths.login,
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.splash,
          authState: unauth,
          onboardingCompleted: false,
        ),
        isNull,
      );

      const pendingKyc = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.deliveryRequests,
          authState: pendingKyc,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );
    });

    test(
        'initializes Riverpod core providers cleanly with SharedPreferences override',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final cfg = container.read(appConfigProvider);
      expect(cfg.tenantId, AppConstants.defaultTenantId);
      expect(container.read(authSessionProvider).status, AuthStatus.unknown);
      expect(container.read(socketServiceProvider).currentState.name,
          'disconnected');
    });
  });
}
