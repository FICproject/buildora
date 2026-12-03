import 'package:flutter/foundation.dart';
import 'environment.dart';

/// Environment configuration for the BUILDORA 60 Customer Mobile App.
///
/// Supports `development`, `staging`, and `production` via `--dart-define`:
/// - `ENV=development|staging|production`
/// - `API_URL=https://buildora-vl8k.onrender.com/api/v1`
/// - `STAGING_API_URL=https://...`
/// - `TENANT_ID=tenant-buildora-blr`
/// - `FIREBASE_CONFIGURED=true|false`
class AppConfig {
  final AppEnvironment env;
  final String apiBaseUrl;
  final String tenantId;
  final String appName;
  final bool firebaseConfigured;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;

  const AppConfig({
    required this.env,
    required this.apiBaseUrl,
    required this.tenantId,
    required this.appName,
    this.firebaseConfigured = false,
    this.connectTimeout = const Duration(seconds: 12),
    this.receiveTimeout = const Duration(seconds: 25),
    this.sendTimeout = const Duration(seconds: 15),
  });

  String get environment => env.name;
  bool get enableDebugLogs => env.enableDebugLogs && !kReleaseMode;
  bool get isHttpsConfigured =>
      apiBaseUrl.trim().toLowerCase().startsWith('https://');

  factory AppConfig.fromEnvironment({
    String? envOverride,
    String? apiUrlOverride,
    String? tenantIdOverride,
  }) {
    const definedEnv = String.fromEnvironment('ENV');
    const definedUrl = String.fromEnvironment('API_URL');
    const definedStagingUrl = String.fromEnvironment('STAGING_API_URL');
    const definedTenant = String.fromEnvironment('TENANT_ID');
    const definedFirebase = bool.fromEnvironment('FIREBASE_CONFIGURED');

    // When launching on physical hardware or from an IDE without `--dart-define=ENV`,
    // avoid falling into Android Emulator loopback (`10.0.2.2:3000`) which always times out;
    // explicit `--dart-define=ENV=development` or `API_URL=...` still targets local backend.
    final rawEnv = envOverride ??
        (definedEnv.isNotEmpty
            ? definedEnv
            : (kReleaseMode
                ? 'production'
                : (definedUrl.isNotEmpty ? 'development' : 'staging')));
    final resolvedEnv = AppEnvironment.parse(rawEnv);

    final defaultDevUrl =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? 'http://10.0.2.2:3000/api/v1'
            : 'http://localhost:3000/api/v1';

    const prodUrl = 'https://buildora-vl8k.onrender.com/api/v1';
    final fallbackStaging =
        definedStagingUrl.isNotEmpty ? definedStagingUrl : prodUrl;

    final resolvedUrl = (apiUrlOverride != null && apiUrlOverride.isNotEmpty)
        ? apiUrlOverride
        : definedUrl.isNotEmpty
            ? definedUrl
            : switch (resolvedEnv) {
                AppEnvironment.development => defaultDevUrl,
                AppEnvironment.staging => fallbackStaging,
                AppEnvironment.production => prodUrl,
              };

    final resolvedTenant = (tenantIdOverride != null &&
            tenantIdOverride.isNotEmpty)
        ? tenantIdOverride
        : (definedTenant.isNotEmpty ? definedTenant : 'tenant-buildora-blr');

    return AppConfig(
      env: resolvedEnv,
      apiBaseUrl: resolvedUrl,
      tenantId: resolvedTenant,
      appName: 'BUILDORA 60',
      firebaseConfigured: definedFirebase,
    );
  }

  /// Socket.IO origin derived by stripping trailing `/api/v1`.
  String get socketOrigin => apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
}
