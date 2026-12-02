import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import '../../app/config/app_config.dart';
import '../auth/token_storage.dart';
import '../utils/logger.dart';

typedef TokenRefreshCallback = Future<String?> Function(String refreshToken);

/// Single-flight auth & error handling interceptor for BUILDORA 60 Delivery Partner API calls.
///
/// Uses a non-reentrant Future lock (`_refreshInFlight`) instead of `QueuedInterceptorsWrapper`
/// so retrying `mainDio.fetch(options)` after token refresh never deadlocks.
/// Until Phase 3 implements `/delivery-partner/auth/refresh` on NestJS, [refreshHandler] stays null
/// and `401` responses safely clear local session state and trigger [onSessionExpired].
class DeliveryAuthInterceptor extends Interceptor {
  final Dio mainDio;
  final AppConfig config;
  final TokenStorage tokenStorage;
  final TokenRefreshCallback? refreshHandler;
  final VoidCallback? onSessionExpired;

  Future<String?>? _refreshInFlight;

  DeliveryAuthInterceptor({
    required this.mainDio,
    required this.config,
    required this.tokenStorage,
    this.refreshHandler,
    this.onSessionExpired,
  });

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['x-tenant-id'] = config.tenantId;
    options.headers.putIfAbsent('Accept', () => 'application/json');

    final skipAuth = options.extra['skipAuth'] == true;
    if (!skipAuth) {
      try {
        final token = await tokenStorage.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
      } catch (e) {
        AppLogger.warn('ApiAuth', 'Could not read access token for request', e);
      }
    }

    if (config.enableDebugLogs) {
      AppLogger.debug('API ->', '${options.method} ${options.path}');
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
        'API <-',
        '${response.statusCode} ${response.requestOptions.path}',
      );
    }
    handler.next(response);
  }

  Future<String?> _performSingleFlightRefresh(String refreshToken) {
    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final future = refreshHandler!(refreshToken).whenComplete(() {
      _refreshInFlight = null;
    });
    _refreshInFlight = future;
    return future;
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final options = err.requestOptions;
    final alreadyRetried = options.extra['_authRetried'] == true;
    final isAuthEndpoint = options.path.contains('/auth/');

    if (status == 401 && !alreadyRetried && !isAuthEndpoint) {
      if (refreshHandler != null) {
        try {
          final refreshToken = await tokenStorage.getRefreshToken();
          if (refreshToken != null && refreshToken.isNotEmpty) {
            final newToken = await _performSingleFlightRefresh(refreshToken);
            if (newToken != null && newToken.isNotEmpty) {
              await tokenStorage.saveAccessToken(newToken);
              options.extra['_authRetried'] = true;
              options.headers['Authorization'] = 'Bearer $newToken';
              final retryResponse = await mainDio.fetch<dynamic>(options);
              handler.resolve(retryResponse);
              return;
            }
          }
        } catch (refreshErr) {
          AppLogger.warn(
              'ApiAuth', 'Token refresh failed; expiring session', refreshErr);
        }
      }

      try {
        await tokenStorage.clearSession();
      } catch (_) {}
      onSessionExpired?.call();
    }

    if (config.enableDebugLogs) {
      AppLogger.warn(
        'API ERR',
        '${status ?? err.type.name} ${options.method} ${options.path}',
      );
    }
    handler.next(err);
  }
}
