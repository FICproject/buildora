import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/network/api_exceptions.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';

class MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  late MockSecureStorage mockStorage;
  late Dio mainDio;
  late Dio refreshDio;
  late DioAdapter mainAdapter;
  late DioAdapter refreshAdapter;
  late BuildoraApiClient client;
  var sessionExpiredCalls = 0;

  setUp(() {
    mockStorage = MockSecureStorage();
    sessionExpiredCalls = 0;

    const config = AppConfig(
      env: AppEnvironment.development,
      apiBaseUrl: 'http://localhost:3000/api/v1',
      tenantId: 'tenant-buildora-blr',
      appName: 'BUILDORA 60',
    );

    final options = BaseOptions(
      baseUrl: config.apiBaseUrl,
      headers: <String, dynamic>{
        'Content-Type': 'application/json',
        'x-tenant-id': config.tenantId,
      },
    );
    mainDio = Dio(options);
    refreshDio = Dio(options);
    mainAdapter = DioAdapter(dio: mainDio);
    refreshAdapter = DioAdapter(dio: refreshDio);

    when(() => mockStorage.saveAccessToken(any())).thenAnswer((_) async {});
    when(() => mockStorage.clearSession()).thenAnswer((_) async {});

    client = BuildoraApiClient(
      config: config,
      secureStorage: mockStorage,
      customDio: mainDio,
      customRefreshDio: refreshDio,
      onSessionExpired: () async {
        sessionExpiredCalls += 1;
      },
    );
  });

  test('injects x-tenant-id & bearer token and unwraps {success, data}',
      () async {
    when(() => mockStorage.getAccessToken()).thenAnswer((_) async => 'jwt-abc');

    mainAdapter.onGet(
      '/products',
      (server) => server.reply(200, {
        'success': true,
        'data': [
          {'id': 'p-1', 'name': 'UltraTech Cement'}
        ],
      }),
      headers: <String, dynamic>{
        'x-tenant-id': 'tenant-buildora-blr',
        'Authorization': 'Bearer jwt-abc',
      },
    );

    final result = await client.get<List<dynamic>>('/products');
    expect(result.length, 1);
    expect((result.first as Map)['id'], 'p-1');
  });

  test('refreshes expired token on 401 and retries original request', () async {
    var accessToken = 'expired-token';
    when(() => mockStorage.getAccessToken())
        .thenAnswer((_) async => accessToken);
    when(() => mockStorage.getRefreshToken())
        .thenAnswer((_) async => 'refresh-123');
    when(() => mockStorage.saveAccessToken(any())).thenAnswer((inv) async {
      accessToken = inv.positionalArguments.first as String;
    });

    mainAdapter.onGet(
      '/customer/profile',
      (server) => server.reply(401, {'message': 'Token expired'}),
      headers: <String, dynamic>{'Authorization': 'Bearer expired-token'},
    );
    refreshAdapter.onPost(
      '/auth/refresh',
      (server) => server.reply(200, {'success': true, 'token': 'fresh-token'}),
      data: {'refreshToken': 'refresh-123'},
    );
    mainAdapter.onGet(
      '/customer/profile',
      (server) => server.reply(200, {
        'success': true,
        'data': {'id': 'cust-1', 'name': 'Arjun'},
      }),
      headers: <String, dynamic>{'Authorization': 'Bearer fresh-token'},
    );

    final profile = await client.get<Map<String, dynamic>>('/customer/profile');
    expect(profile['id'], 'cust-1');
    expect(sessionExpiredCalls, 0);
    verify(() => mockStorage.saveAccessToken('fresh-token')).called(1);
  });

  test('clears session and invokes onSessionExpired when refresh fails',
      () async {
    when(() => mockStorage.getAccessToken()).thenAnswer((_) async => 'expired');
    when(() => mockStorage.getRefreshToken())
        .thenAnswer((_) async => 'bad-refresh');

    mainAdapter.onGet(
      '/orders',
      (server) => server.reply(401, {'message': 'Unauthorized'}),
    );
    refreshAdapter.onPost(
      '/auth/refresh',
      (server) => server.reply(401, {'message': 'Invalid refresh token'}),
      data: {'refreshToken': 'bad-refresh'},
    );

    await expectLater(
      client.get<List<dynamic>>('/orders'),
      throwsA(isA<UnauthorizedException>()),
    );
    verify(() => mockStorage.clearSession()).called(1);
    expect(sessionExpiredCalls, 1);
  });

  test('maps 429 rate limit responses with retryAfterSeconds', () async {
    when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);

    mainAdapter.onPost(
      '/auth/request-otp',
      (server) => server.reply(429, {
        'message': 'Please wait before requesting another OTP',
        'code': 'OTP_COOLDOWN',
        'retryAfterSeconds': 24,
      }),
      data: {'phone': '9988776655'},
    );

    await expectLater(
      client.post<dynamic>('/auth/request-otp', data: {'phone': '9988776655'}),
      throwsA(
        isA<RateLimitException>()
            .having((e) => e.retryAfterSeconds, 'retryAfter', 24),
      ),
    );
  });
}
