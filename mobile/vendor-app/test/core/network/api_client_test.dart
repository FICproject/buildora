import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/constants/api_endpoints.dart';
import 'package:vendor_app/core/constants/app_constants.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  late AppConfig config;
  late _MockSecureStorage secureStorage;
  late PreferencesService preferences;
  late Dio mainDio;
  late Dio refreshDio;
  late DioAdapter mainAdapter;
  late DioAdapter refreshAdapter;
  late int sessionExpiredCalls;
  late ApiClient apiClient;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferences = PreferencesService(prefs);
    secureStorage = _MockSecureStorage();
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
    refreshAdapter = DioAdapter(
      dio: refreshDio,
      matcher: const UrlRequestMatcher(),
    );

    when(() => secureStorage.saveTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
          vendorId: any(named: 'vendorId'),
        )).thenAnswer((_) async {});
    when(() => secureStorage.clearSession()).thenAnswer((_) async {});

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
  });

  test('injects X-Tenant-ID and Bearer headers and unwraps response envelope',
      () async {
    when(() => secureStorage.readAccessToken())
        .thenAnswer((_) async => 'tok-1');

    mainAdapter.onGet(
      ApiEndpoints.authMe,
      (server) => server.reply(200, <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'id': 'v-1', 'approvalStatus': 'APPROVED'},
      }),
      headers: <String, dynamic>{
        AppConstants.tenantHeaderName: 'tenant-buildora-blr',
        AppConstants.authorizationHeaderName: 'Bearer tok-1',
      },
    );

    final result = await apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.authMe,
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );

    expect(result['id'], 'v-1');
    expect(result['approvalStatus'], 'APPROVED');
  });

  test('warmupHealth returns true on 200 and false safely on error', () async {
    refreshAdapter.onGet(
      ApiEndpoints.health,
      (server) => server.reply(200, <String, dynamic>{'status': 'ok'}),
    );
    expect(await apiClient.warmupHealth(), isTrue);

    refreshAdapter.onGet(
      ApiEndpoints.health,
      (server) => server.reply(503, <String, dynamic>{'status': 'down'}),
    );
    expect(await apiClient.warmupHealth(), isFalse);
  });

  test(
      'single-flight 401 refresh refreshes once for concurrent requests and retries',
      () async {
    var currentAccessToken = 'expired-token';
    var refreshCallCount = 0;

    when(() => secureStorage.readAccessToken())
        .thenAnswer((_) async => currentAccessToken);
    when(() => secureStorage.readRefreshToken())
        .thenAnswer((_) async => 'valid-refresh');
    when(() => secureStorage.saveTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
          vendorId: any(named: 'vendorId'),
        )).thenAnswer((invocation) async {
      currentAccessToken =
          invocation.namedArguments[const Symbol('accessToken')] as String;
    });

    mainAdapter.onGet(
      '/vendor/orders',
      (server) {
        server.reply(401, <String, dynamic>{'message': 'Expired'});
      },
      headers: <String, dynamic>{
        AppConstants.authorizationHeaderName: 'Bearer expired-token',
      },
    );
    mainAdapter.onGet(
      '/vendor/products',
      (server) {
        server.reply(401, <String, dynamic>{'message': 'Expired'});
      },
      headers: <String, dynamic>{
        AppConstants.authorizationHeaderName: 'Bearer expired-token',
      },
    );

    mainAdapter.onGet(
      '/vendor/orders',
      (server) => server.reply(200, <String, dynamic>{
        'success': true,
        'data': <String>['ORD-1'],
      }),
      headers: <String, dynamic>{
        AppConstants.authorizationHeaderName: 'Bearer fresh-token',
      },
    );
    mainAdapter.onGet(
      '/vendor/products',
      (server) => server.reply(200, <String, dynamic>{
        'success': true,
        'data': <String>['PROD-1'],
      }),
      headers: <String, dynamic>{
        AppConstants.authorizationHeaderName: 'Bearer fresh-token',
      },
    );

    refreshAdapter.onPost(
      ApiEndpoints.authRefresh,
      (server) {
        refreshCallCount++;
        return server.reply(200, <String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'accessToken': 'fresh-token',
            'refreshToken': 'fresh-refresh',
          },
        });
      },
      data: <String, dynamic>{'refreshToken': 'valid-refresh'},
    );

    final responses = await Future.wait<List<String>>(<Future<List<String>>>[
      apiClient.get<List<String>>(
        '/vendor/orders',
        parser: (d) => List<String>.from(d as List),
      ),
      apiClient.get<List<String>>(
        '/vendor/products',
        parser: (d) => List<String>.from(d as List),
      ),
    ]);

    expect(refreshCallCount, 1);
    expect(responses[0], <String>['ORD-1']);
    expect(responses[1], <String>['PROD-1']);
    expect(sessionExpiredCalls, 0);
  });

  test('clears tokens and triggers onSessionExpired when refresh fails',
      () async {
    when(() => secureStorage.readAccessToken())
        .thenAnswer((_) async => 'expired');
    when(() => secureStorage.readRefreshToken())
        .thenAnswer((_) async => 'dead-refresh');

    mainAdapter.onGet(
      '/vendor/auth/me',
      (server) =>
          server.reply(401, <String, dynamic>{'message': 'Unauthorized'}),
    );
    refreshAdapter.onPost(
      ApiEndpoints.authRefresh,
      (server) =>
          server.reply(401, <String, dynamic>{'message': 'Invalid refresh'}),
      data: <String, dynamic>{'refreshToken': 'dead-refresh'},
    );

    await expectLater(
      () => apiClient.get<dynamic>('/vendor/auth/me'),
      throwsA(
        isA<AppException>().having(
          (e) => e.kind,
          'kind',
          AppErrorKind.unauthorized,
        ),
      ),
    );

    verify(() => secureStorage.clearSession()).called(1);
    expect(sessionExpiredCalls, 1);
  });
}
