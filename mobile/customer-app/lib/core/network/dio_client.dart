import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../config/app_config.dart';
import '../api/api_interceptors.dart';
import '../storage/secure_storage_service.dart';
import 'api_exceptions.dart';

typedef SessionExpiredCallback = Future<void> Function();

/// Centralized Dio API client configured with tenant isolation, bearer JWT auth,
/// cancellation tokens, and a serialized 401 refresh-and-retry interceptor.
class BuildoraApiClient {
  final AppConfig config;
  final SecureStorageService secureStorage;
  final SessionExpiredCallback? onSessionExpired;
  late final Dio dio;
  late final Dio _refreshDio;

  BuildoraApiClient({
    required this.config,
    required this.secureStorage,
    this.onSessionExpired,
    Dio? customDio,
    Dio? customRefreshDio,
  }) {
    final baseOptions = BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      headers: <String, dynamic>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'x-tenant-id': config.tenantId,
      },
    );

    dio = customDio ?? Dio(baseOptions);
    _refreshDio = customRefreshDio ?? Dio(baseOptions);

    dio.interceptors.add(
      BuildoraAuthRefreshInterceptor(
        config: config,
        secureStorage: secureStorage,
        mainDio: dio,
        refreshDio: _refreshDio,
        onSessionExpired: onSessionExpired,
      ),
    );
  }

  /// Exposes internal refresh Dio adapter for unit tests using [http_mock_adapter].
  @visibleForTesting
  Dio get refreshDioForTesting => _refreshDio;

  /// Unwraps `{ success, data }` envelope while falling back cleanly to raw JSON.
  dynamic unwrapResponseData(dynamic raw) {
    if (raw is Map<String, dynamic> && raw.containsKey('data')) {
      return raw['data'];
    }
    return raw;
  }

  bool _isTransientGetFailure(DioException error) {
    if (error.type == DioExceptionType.cancel) return false;
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = error.response?.statusCode;
    return status == 502 || status == 503 || status == 504;
  }

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
    bool retryOnTransient = true,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        final res = await dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
          cancelToken: cancelToken,
          options: headers != null ? Options(headers: headers) : null,
        );
        final payload = unwrap ? unwrapResponseData(res.data) : res.data;
        return parser != null ? parser(payload) : payload as T;
      } on DioException catch (e) {
        if (retryOnTransient &&
            attempt == 0 &&
            cancelToken?.isCancelled != true &&
            _isTransientGetFailure(e)) {
          attempt++;
          await Future<void>.delayed(const Duration(milliseconds: 250));
          if (cancelToken?.isCancelled == true) {
            throw const RequestCancelledException();
          }
          continue;
        }
        throw mapDioException(e);
      }
    }
  }

  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        path,
        data: data,
        cancelToken: cancelToken,
        options: headers != null ? Options(headers: headers) : null,
      );
      final payload = unwrap ? unwrapResponseData(res.data) : res.data;
      return parser != null ? parser(payload) : payload as T;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<T> put<T>(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
  }) async {
    try {
      final res = await dio.put<dynamic>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      final payload = unwrap ? unwrapResponseData(res.data) : res.data;
      return parser != null ? parser(payload) : payload as T;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<T> patch<T>(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
  }) async {
    try {
      final res = await dio.patch<dynamic>(
        path,
        data: data,
        cancelToken: cancelToken,
      );
      final payload = unwrap ? unwrapResponseData(res.data) : res.data;
      return parser != null ? parser(payload) : payload as T;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<T> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
  }) async {
    try {
      final res = await dio.delete<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );
      final payload = unwrap ? unwrapResponseData(res.data) : res.data;
      return parser != null ? parser(payload) : payload as T;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  Future<T> postMultipart<T>(
    String path, {
    required FormData formData,
    void Function(int sent, int total)? onSendProgress,
    CancelToken? cancelToken,
    T Function(dynamic data)? parser,
    bool unwrap = true,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        path,
        data: formData,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        options: Options(contentType: 'multipart/form-data'),
      );
      final payload = unwrap ? unwrapResponseData(res.data) : res.data;
      return parser != null ? parser(payload) : payload as T;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
