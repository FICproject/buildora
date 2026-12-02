import 'package:flutter/foundation.dart';

import 'environment.dart';

/// Immutable runtime configuration for BUILDORA 60 Vendor Mobile App.
///
/// Supports `development`, `staging`, and `production` via `--dart-define`:
/// - `APP_ENV`: `development` | `staging` | `production`
/// - `API_BASE_URL`: Explicit API base URL override
/// - `TENANT_ID`: Tenant header override (`X-Tenant-ID`)
/// - `SOCKET_URL`: Explicit Socket.IO origin override (defaults to API origin)
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.appName,
    required this.apiBaseUrl,
    required this.socketOriginUrl,
    required this.defaultTenantId,
    required this.requestTimeout,
    required this.uploadTimeout,
    required this.enableDebugLogs,
    required this.enableSocketRealtime,
  });

  final AppEnvironment environment;
  final String appName;
  final String apiBaseUrl;
  final String socketOriginUrl;
  final String defaultTenantId;
  final Duration requestTimeout;
  final Duration uploadTimeout;
  final bool enableDebugLogs;
  final bool enableSocketRealtime;

  /// Default API URLs aligned with `apps/vendor-web/src/config/index.ts`.
  ///
  /// For Android emulators talking to host `localhost:3000`, override with
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1` when running on Android,
  /// or rely on the platform-aware default below when `API_BASE_URL` is omitted.
  static const String _prodApiBaseUrl =
      'https://buildora-vl8k.onrender.com/api/v1';
  static const String _stagingApiBaseUrl =
      'https://buildora-vl8k.onrender.com/api/v1';
  static const String _defaultTenantId = 'tenant-buildora-blr';

  /// Reads compile-time `--dart-define` configuration and produces [AppConfig].
  factory AppConfig.fromEnvironment({bool? isAndroidOverride}) {
    const envRaw = String.fromEnvironment(
      'APP_ENV',
      defaultValue: kReleaseMode ? 'production' : 'development',
    );
    const apiOverride =
        String.fromEnvironment('API_BASE_URL', defaultValue: '');
    const tenantOverride = String.fromEnvironment(
      'TENANT_ID',
      defaultValue: _defaultTenantId,
    );
    const socketOverride = String.fromEnvironment(
      'SOCKET_URL',
      defaultValue: '',
    );

    final environment = AppEnvironment.fromString(envRaw);
    final isAndroid =
        isAndroidOverride ?? defaultTargetPlatform == TargetPlatform.android;

    final resolvedApiBaseUrl = _resolveApiBaseUrl(
      environment: environment,
      override: apiOverride,
      isAndroid: isAndroid,
    );

    final resolvedSocketOrigin = socketOverride.trim().isNotEmpty
        ? _stripTrailingSlash(socketOverride.trim())
        : deriveOriginFromApiBaseUrl(resolvedApiBaseUrl);

    return AppConfig(
      environment: environment,
      appName: 'BUILDORA 60 Vendor',
      apiBaseUrl: resolvedApiBaseUrl,
      socketOriginUrl: resolvedSocketOrigin,
      defaultTenantId: tenantOverride.trim().isEmpty
          ? _defaultTenantId
          : tenantOverride.trim(),
      // Matches vendor-web: 65s for Render cold starts, 75s for uploads.
      requestTimeout: const Duration(milliseconds: 65000),
      uploadTimeout: const Duration(milliseconds: 75000),
      enableDebugLogs: !environment.isProduction && kDebugMode,
      enableSocketRealtime: true,
    );
  }

  /// Derives the server root origin from a `/api/v1`-suffixed base URL.
  static String deriveOriginFromApiBaseUrl(String baseUrl) {
    final normalized = _stripTrailingSlash(baseUrl.trim());
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return normalized.replaceFirst(RegExp(r'/api/v\d+$'), '');
    }
    return uri.hasPort
        ? '${uri.scheme}://${uri.host}:${uri.port}'
        : '${uri.scheme}://${uri.host}';
  }

  static String _resolveApiBaseUrl({
    required AppEnvironment environment,
    required String override,
    required bool isAndroid,
  }) {
    if (override.trim().isNotEmpty) {
      return _stripTrailingSlash(override.trim());
    }
    return switch (environment) {
      AppEnvironment.development => isAndroid
          ? 'http://10.0.2.2:3000/api/v1'
          : 'http://localhost:3000/api/v1',
      AppEnvironment.staging => _stagingApiBaseUrl,
      AppEnvironment.production => _prodApiBaseUrl,
    };
  }

  static String _stripTrailingSlash(String value) {
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }
}
