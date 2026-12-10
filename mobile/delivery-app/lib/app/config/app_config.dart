import 'package:flutter/foundation.dart';
import 'environment.dart';

/// Centralized compile-time environment configuration for BUILDORA 60 Delivery Partner.
///
/// Configured via `--dart-define`:
/// - `APP_ENV` (`development` | `staging` | `production`)
/// - `API_BASE_URL` (overrides default base API URL, including `/api/v1`)
/// - `STAGING_API_BASE_URL` (staging override)
/// - `TENANT_ID` (defaults to `tenant-buildora-blr`)
/// - `FIREBASE_CONFIGURED` (`true` | `false`, defaults to `false` until native configs are added)
/// - `ENABLE_DEBUG_LOGS` (`true` | `false`, disabled automatically in production unless explicitly tested)
class AppConfig {
  final AppEnvironment env;
  final String appName;
  final String apiBaseUrl;
  final String tenantId;
  final bool firebaseConfigured;
  final bool enableDebugLogs;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;

  const AppConfig({
    required this.env,
    required this.appName,
    required this.apiBaseUrl,
    required this.tenantId,
    required this.firebaseConfigured,
    required this.enableDebugLogs,
    this.connectTimeout = const Duration(seconds: 35),
    this.receiveTimeout = const Duration(seconds: 45),
    this.sendTimeout = const Duration(seconds: 30),
  });

  /// Socket.IO base origin derived by stripping trailing `/api/v1` from [apiBaseUrl].
  String get socketBaseUrl =>
      apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');

  /// Socket.IO `/realtime` namespace endpoint verified on NestJS `RealtimeGateway`.
  String get socketNamespaceUrl => '$socketBaseUrl/realtime';

  factory AppConfig.fromEnvironment({bool? isAndroidOverride}) {
    // When launching on physical hardware or from an IDE without `--dart-define=APP_ENV`,
    // avoid falling into Android Emulator loopback (`10.0.2.2:3000`) which always times out;
    // explicit `--dart-define=APP_ENV=development` or `API_BASE_URL=...` still targets local backend.
    const rawEnvDefined = String.fromEnvironment('APP_ENV', defaultValue: '');
    const rawApiUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    const rawStagingUrl =
        String.fromEnvironment('STAGING_API_BASE_URL', defaultValue: '');
    const rawTenantId = String.fromEnvironment('TENANT_ID',
        defaultValue: 'tenant-buildora-blr');
    const rawFirebase =
        String.fromEnvironment('FIREBASE_CONFIGURED', defaultValue: 'false');
    const rawDebugLogs =
        String.fromEnvironment('ENABLE_DEBUG_LOGS', defaultValue: '');

    final rawEnv = rawEnvDefined.isNotEmpty
        ? rawEnvDefined
        : (kReleaseMode
            ? 'production'
            : (rawApiUrl.isNotEmpty ? 'development' : 'staging'));
    final env = AppEnvironment.fromString(rawEnv);
    final isAndroid = isAndroidOverride ??
        (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

    // Verified backend URLs from Phase 0 audit (`render.yaml` & `customer-app`).
    final defaultDevUrl = isAndroid
        ? 'http://10.0.2.2:3000/api/v1'
        : 'http://localhost:3000/api/v1';
    const defaultProdUrl = 'https://buildora-vl8k.onrender.com/api/v1';

    String resolvedUrl;
    if (rawApiUrl.trim().isNotEmpty) {
      resolvedUrl = _normalizeApiUrl(rawApiUrl.trim());
    } else if (env == AppEnvironment.production) {
      resolvedUrl = defaultProdUrl;
    } else if (env == AppEnvironment.staging) {
      resolvedUrl = rawStagingUrl.trim().isNotEmpty
          ? _normalizeApiUrl(rawStagingUrl.trim())
          : defaultProdUrl;
    } else {
      resolvedUrl = defaultDevUrl;
    }

    // Safety guard: production builds must never silently target local dev hosts.
    if (env == AppEnvironment.production && _isLocalDevHost(resolvedUrl)) {
      resolvedUrl = defaultProdUrl;
    }

    final enableLogs = rawDebugLogs.isNotEmpty
        ? rawDebugLogs.toLowerCase() == 'true'
        : env != AppEnvironment.production;

    return AppConfig(
      env: env,
      appName: 'BUILDORA 60 Delivery Partner',
      apiBaseUrl: resolvedUrl,
      tenantId: rawTenantId.trim().isEmpty
          ? 'tenant-buildora-blr'
          : rawTenantId.trim(),
      firebaseConfigured: rawFirebase.toLowerCase() == 'true',
      enableDebugLogs: enableLogs,
    );
  }

  static String _normalizeApiUrl(String url) {
    final trimmed = url.replaceAll(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/api/v1')) return trimmed;
    return '$trimmed/api/v1';
  }

  static bool _isLocalDevHost(String url) {
    final lower = url.toLowerCase();
    return lower.contains('localhost') ||
        lower.contains('127.0.0.1') ||
        lower.contains('10.0.2.2');
  }
}
