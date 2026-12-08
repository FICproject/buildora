import 'dart:async';
import 'package:dio/dio.dart';
import '../../config/app_config.dart';
import '../api/api_endpoints.dart';
import '../logging/app_logger.dart';
import '../storage/secure_storage_service.dart';
import '../network/dio_client.dart';

/// Concurrent Dio interceptor handling tenant isolation, auth tokens,
/// single-flight 401 refresh-and-retry, and secret-safe dev logging.
class BuildoraAuthRefreshInterceptor extends InterceptorsWrapper {
  final AppConfig config;
  final SecureStorageService secureStorage;
  final Dio mainDio;
  final Dio refreshDio;
  final SessionExpiredCallback? onSessionExpired;

  Completer<String?>? _refreshCompleter;

  BuildoraAuthRefreshInterceptor({
    required this.config,
    required this.secureStorage,
    required this.mainDio,
    required this.refreshDio,
    this.onSessionExpired,
  });

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['x-tenant-id'] = config.tenantId;
    final token = await secureStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    } else {
      options.headers.remove('Authorization');
    }
    if (config.enableDebugLogs) {
      AppLogger.debug(
        'HTTP ->',
        '${options.method} ${options.path}',
        options.queryParameters.isNotEmpty ? options.queryParameters : null,
      );
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (config.enableDebugLogs) {
      AppLogger.debug(
        'HTTP <-',
        '${response.statusCode} ${response.requestOptions.path}',
      );
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final path = err.requestOptions.path;
    final alreadyRetried = err.requestOptions.extra['_retried'] == true;

    if (config.enableDebugLogs) {
      AppLogger.warn(
        'HTTP ERR',
        '${status ?? err.type.name} $path',
        err.response?.data,
      );
    }

    if (status == 401 && !alreadyRetried && !path.contains('/auth/')) {
      final newToken = await _tryRefreshToken();
      if (newToken != null && newToken.isNotEmpty) {
        final opts = err.requestOptions;
        opts.extra['_retried'] = true;
        opts.headers['Authorization'] = 'Bearer $newToken';
        try {
          final retryResponse = await mainDio.fetch<dynamic>(opts);
          return handler.resolve(retryResponse);
        } on DioException catch (retryErr) {
          return handler.next(retryErr);
        }
      } else {
        await secureStorage.clearSession();
        if (onSessionExpired != null) {
          await onSessionExpired!.call();
        }
      }
    }
    handler.next(err);
  }

  /// Ensures concurrent 401 failures share one in-flight `/auth/refresh` call.
  Future<String?> _tryRefreshToken() async {
    final existing = _refreshCompleter;
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await secureStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(null);
        return null;
      }

      final response = await refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.refreshToken,
        data: <String, dynamic>{'refreshToken': refreshToken},
        options:
            Options(headers: <String, dynamic>{'x-tenant-id': config.tenantId}),
      );
      final body = response.data;
      final token =
          (body?['token'] ?? (body?['data'] as Map?)?['token']) as String?;
      final expiresIn = (body?['expiresIn'] as num?)?.toInt();
      if (token != null && token.isNotEmpty) {
        await secureStorage.saveAccessToken(token);
        try {
          await secureStorage.saveSessionExpirySeconds(expiresIn);
        } catch (_) {
          // Safe fallback for test stubs
        }
        completer.complete(token);
        return token;
      }
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }
}
