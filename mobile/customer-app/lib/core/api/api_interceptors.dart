import 'package:dio/dio.dart';
import '../../config/app_config.dart';
import '../api/api_endpoints.dart';
import '../logging/app_logger.dart';
import '../storage/secure_storage_service.dart';
import '../network/dio_client.dart';

/// Serialized Dio interceptor handling tenant isolation, auth tokens,
/// 401 refresh-and-retry, and secret-safe dev logging.
class BuildoraAuthRefreshInterceptor extends QueuedInterceptorsWrapper {
  final AppConfig config;
  final SecureStorageService secureStorage;
  final Dio mainDio;
  final Dio refreshDio;
  final SessionExpiredCallback? onSessionExpired;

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

  Future<String?> _tryRefreshToken() async {
    final refreshToken = await secureStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }
    try {
      final response = await refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.refreshToken,
        data: <String, dynamic>{'refreshToken': refreshToken},
        options:
            Options(headers: <String, dynamic>{'x-tenant-id': config.tenantId}),
      );
      final body = response.data;
      final token =
          (body?['token'] ?? (body?['data'] as Map?)?['token']) as String?;
      if (token != null && token.isNotEmpty) {
        await secureStorage.saveAccessToken(token);
        return token;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
