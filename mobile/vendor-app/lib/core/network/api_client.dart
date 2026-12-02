import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../errors/error_mapper.dart';
import '../storage/preferences_service.dart';
import '../storage/secure_storage_service.dart';
import '../utils/app_logger.dart';
import 'api_interceptors.dart';

/// Centralized HTTP client built around `Dio` for all BUILDORA Vendor APIs.
class ApiClient {
  ApiClient({
    required AppConfig config,
    required SecureStorageService secureStorage,
    required PreferencesService preferences,
    required AppLogger logger,
    required SessionExpiredCallback onSessionExpired,
    Dio? dioOverride,
    Dio? refreshDioOverride,
  })  : _config = config,
        _secureStorage = secureStorage,
        _preferences = preferences,
        _logger = logger {
    _refreshDio = refreshDioOverride ?? _createBaseDio(config);
    _dio = dioOverride ?? _createBaseDio(config);

    _dio.interceptors.addAll(<Interceptor>[
      AuthTenantInterceptor(
        secureStorage: _secureStorage,
        preferences: _preferences,
        config: _config,
      ),
      TokenRefreshInterceptor(
        retryDio: _dio,
        secureStorage: _secureStorage,
        refreshExecutor: _performTokenRefresh,
        onSessionExpired: onSessionExpired,
        logger: _logger,
      ),
      TransientGatewayRetryInterceptor(
        dio: _dio,
        logger: _logger,
      ),
      SafeLoggingInterceptor(_logger),
    ]);
  }

  final AppConfig _config;
  final SecureStorageService _secureStorage;
  final PreferencesService _preferences;
  final AppLogger _logger;

  late final Dio _dio;
  late final Dio _refreshDio;

  /// Exposed solely for advanced transport inspection or tests.
  Dio get rawDio => _dio;

  static Dio _createBaseDio(AppConfig config) {
    return Dio(
      BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: config.requestTimeout,
        receiveTimeout: config.requestTimeout,
        sendTimeout: config.requestTimeout,
        headers: const <String, dynamic>{
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
  }

  /// Sends a non-blocking `GET /health` ping to warm up Render cold starts.
  Future<bool> warmupHealth() async {
    try {
      final response = await _refreshDio.get<dynamic>(
        ApiEndpoints.health,
        options: Options(
          sendTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      return (response.statusCode ?? 500) < 400;
    } catch (_) {
      return false;
    }
  }

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<T> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<T> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<T> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.delete<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  /// Uploads a multipart file with upload-specific timeouts matching `vendor-web` (75s).
  Future<T> uploadMultipart<T>(
    String path, {
    required FormData formData,
    ProgressCallback? onSendProgress,
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: formData,
        onSendProgress: onSendProgress,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: _config.uploadTimeout,
          receiveTimeout: _config.uploadTimeout,
        ),
      );
      return _parseSuccessResponse<T>(response.data, parser: parser);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  /// Downloads raw binary files such as PDF invoices or exported CSV reports.
  Future<Uint8List> downloadBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<String?> _performTokenRefresh(String refreshToken) async {
    final tenantId = _preferences.getTenantId()?.trim();
    final response = await _refreshDio.post<dynamic>(
      ApiEndpoints.authRefresh,
      data: <String, dynamic>{'refreshToken': refreshToken},
      options: Options(
        headers: <String, dynamic>{
          AppConstants.tenantHeaderName:
              (tenantId != null && tenantId.isNotEmpty)
                  ? tenantId
                  : _config.defaultTenantId,
        },
      ),
    );

    final unwrapped = _unwrapEnvelope(response.data);
    if (unwrapped is! Map) {
      return null;
    }

    final map = Map<String, dynamic>.from(unwrapped);
    final newAccess =
        map['accessToken']?.toString() ?? map['token']?.toString();
    final newRefresh = map['refreshToken']?.toString() ?? refreshToken;

    if (newAccess == null || newAccess.isEmpty) {
      return null;
    }

    await _secureStorage.saveTokens(
      accessToken: newAccess,
      refreshToken: newRefresh,
    );
    return newAccess;
  }

  T _parseSuccessResponse<T>(
    dynamic rawBody, {
    T Function(dynamic data)? parser,
  }) {
    final payload = _unwrapEnvelope(rawBody);
    if (parser != null) {
      return parser(payload);
    }
    return payload as T;
  }

  dynamic _unwrapEnvelope(dynamic rawBody) {
    if (rawBody is Map &&
        rawBody.containsKey('success') &&
        rawBody.containsKey('data')) {
      return rawBody['data'];
    }
    return rawBody;
  }
}
