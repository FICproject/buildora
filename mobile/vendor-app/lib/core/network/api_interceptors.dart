import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../storage/preferences_service.dart';
import '../storage/secure_storage_service.dart';
import '../utils/app_logger.dart';

/// Injects `X-Tenant-ID` and `Authorization: Bearer <token>` headers on outbound requests.
class AuthTenantInterceptor extends Interceptor {
  AuthTenantInterceptor({
    required SecureStorageService secureStorage,
    required PreferencesService preferences,
    required AppConfig config,
  })  : _secureStorage = secureStorage,
        _preferences = preferences,
        _config = config;

  final SecureStorageService _secureStorage;
  final PreferencesService _preferences;
  final AppConfig _config;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final tenantId = _preferences.getTenantId()?.trim();
    options.headers[AppConstants.tenantHeaderName] =
        (tenantId != null && tenantId.isNotEmpty)
            ? tenantId
            : _config.defaultTenantId;

    final skipAuth = options.extra['skipAuth'] == true;
    if (!skipAuth &&
        !options.headers.containsKey(AppConstants.authorizationHeaderName)) {
      final token = await _secureStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers[AppConstants.authorizationHeaderName] =
            '${AppConstants.bearerPrefix}$token';
      }
    }

    handler.next(options);
  }
}

/// Callback invoked when a token refresh succeeds with new access/refresh tokens.
typedef TokenRefreshExecutor = Future<String?> Function(String refreshToken);

/// Callback invoked when session recovery fails and the user must re-authenticate.
typedef SessionExpiredCallback = Future<void> Function();

/// Single-flight `401` token refresh interceptor using `QueuedInterceptor`.
///
/// Mirrors `apps/vendor-web/src/services/apiClient.ts`:
/// - Skips refresh on login/refresh/forgot/reset endpoints.
/// - Deduplicates concurrent 401 refresh calls behind a shared `Completer`.
/// - Retries the original request once with the refreshed token.
/// - Clears tokens and triggers [onSessionExpired] when refresh fails.
class TokenRefreshInterceptor extends QueuedInterceptor {
  TokenRefreshInterceptor({
    required Dio retryDio,
    required SecureStorageService secureStorage,
    required TokenRefreshExecutor refreshExecutor,
    required SessionExpiredCallback onSessionExpired,
    required AppLogger logger,
  })  : _retryDio = retryDio,
        _secureStorage = secureStorage,
        _refreshExecutor = refreshExecutor,
        _onSessionExpired = onSessionExpired,
        _logger = logger;

  final Dio _retryDio;
  final SecureStorageService _secureStorage;
  final TokenRefreshExecutor _refreshExecutor;
  final SessionExpiredCallback _onSessionExpired;
  final AppLogger _logger;

  Completer<String?>? _activeRefresh;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final options = err.requestOptions;

    final isUnauthorized = response?.statusCode == 401;
    final alreadyRetried = options.extra['_authRetried'] == true;
    final isNonRefreshablePath = ApiEndpoints.nonRefreshableAuthPaths.any(
      (path) => options.path.endsWith(path),
    );

    if (!isUnauthorized || alreadyRetried || isNonRefreshablePath) {
      handler.next(err);
      return;
    }

    try {
      final newAccessToken = await _refreshAccessTokenSingleFlight();
      if (newAccessToken == null || newAccessToken.isEmpty) {
        await _handleRefreshFailure();
        handler.next(err);
        return;
      }

      options.extra['_authRetried'] = true;
      options.headers[AppConstants.authorizationHeaderName] =
          '${AppConstants.bearerPrefix}$newAccessToken';

      final retriedResponse = await _retryDio.fetch<dynamic>(options);
      handler.resolve(retriedResponse);
    } on DioException catch (retryError) {
      if (retryError.response?.statusCode == 401) {
        await _handleRefreshFailure();
      }
      handler.next(retryError);
    } catch (error, stackTrace) {
      _logger.error(
        'TokenRefreshInterceptor',
        'Unexpected error during single-flight token refresh',
        err: error,
        stackTrace: stackTrace,
      );
      await _handleRefreshFailure();
      handler.next(err);
    }
  }

  Future<String?> _refreshAccessTokenSingleFlight() async {
    final existing = _activeRefresh;
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<String?>();
    _activeRefresh = completer;

    try {
      final refreshToken = await _secureStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(null);
        return await completer.future;
      }

      final newAccessToken = await _refreshExecutor(refreshToken);
      completer.complete(newAccessToken);
      return await completer.future;
    } catch (error) {
      completer.complete(null);
      return null;
    } finally {
      _activeRefresh = null;
    }
  }

  Future<void> _handleRefreshFailure() async {
    await _secureStorage.clearSession();
    await _onSessionExpired();
  }
}

/// Retries transient `502`, `503`, `504` gateway errors caused by cold starts.
class TransientGatewayRetryInterceptor extends Interceptor {
  TransientGatewayRetryInterceptor({
    required Dio dio,
    required AppLogger logger,
    this.maxRetries = AppConstants.maxTransientRetries,
  })  : _dio = dio,
        _logger = logger;

  final Dio _dio;
  final AppLogger _logger;
  final int maxRetries;

  static const Set<int> _retryableStatusCodes = <int>{502, 503, 504};

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final options = err.requestOptions;
    final currentAttempt = (options.extra['_transientRetryCount'] as int?) ?? 0;

    final shouldRetry = statusCode != null &&
        _retryableStatusCodes.contains(statusCode) &&
        currentAttempt < maxRetries &&
        options.method.toUpperCase() == 'GET';

    if (!shouldRetry) {
      handler.next(err);
      return;
    }

    final nextAttempt = currentAttempt + 1;
    options.extra['_transientRetryCount'] = nextAttempt;
    _logger.warn(
      'TransientRetry',
      'Retrying GET ${options.path} after HTTP $statusCode ($nextAttempt/$maxRetries)',
    );

    await Future<void>.delayed(Duration(milliseconds: 800 * nextAttempt));

    try {
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}

/// Development-only HTTP logger that never prints `Authorization` headers or PII bodies.
class SafeLoggingInterceptor extends Interceptor {
  SafeLoggingInterceptor(this._logger);

  final AppLogger _logger;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _logger.debug(
        'HTTP ->', '${options.method} ${options.path}', <String, Object?>{
      if (options.queryParameters.isNotEmpty) 'query': options.queryParameters,
    });
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _logger.debug(
      'HTTP <-',
      '${response.statusCode} ${response.requestOptions.method} ${response.requestOptions.path}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _logger.warn(
      'HTTP !',
      '${err.response?.statusCode ?? err.type.name} ${err.requestOptions.method} ${err.requestOptions.path}',
    );
    handler.next(err);
  }
}
