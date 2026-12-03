import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/config/app_config.dart';
import '../../app/config/environment.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/auth/auth_session.dart';
import '../../core/auth/auth_state.dart';
import '../../core/auth/token_storage.dart';
import '../../core/network/network_info.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/socket/socket_config.dart';
import '../../core/socket/socket_service.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/storage/secure_storage_service.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final environmentProvider = Provider<AppEnvironment>((ref) {
  return ref.watch(appConfigProvider).env;
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in AppBootstrap');
});

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage(ref.watch(secureStorageProvider));
});

final localStorageProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService(ref.watch(sharedPreferencesProvider));
});

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final pref = ref.watch(localStorageProvider).explicitThemeModePreference;
    return switch (pref) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      'light' || null || _ => ThemeMode
          .light, // High-contrast daylight theme default for outdoor delivery usage
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    final label = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    await ref.read(localStorageProvider).setThemeModePreference(label);
    state = mode;
  }
}

final localeCodeProvider = NotifierProvider<LocaleCodeNotifier, String>(
  LocaleCodeNotifier.new,
);

class LocaleCodeNotifier extends Notifier<String> {
  static const List<String> supportedLocales = <String>['en'];

  @override
  String build() {
    final saved = ref.watch(localStorageProvider).localeCode.trim();
    return supportedLocales.contains(saved) ? saved : 'en';
  }

  Future<void> setLocaleCode(String code) async {
    if (!supportedLocales.contains(code)) return;
    await ref.read(localStorageProvider).setLocaleCode(code);
    state = code;
  }
}

class AppVersionInfo {
  final String version;
  final String buildNumber;

  const AppVersionInfo({required this.version, required this.buildNumber});
}

final packageVersionInfoProvider = FutureProvider<AppVersionInfo>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) {
      return AppVersionInfo(
        version: info.version,
        buildNumber: info.buildNumber.isNotEmpty ? info.buildNumber : '1',
      );
    }
  } catch (_) {}
  final fallback = ref.read(appVersionProvider).split('+');
  return AppVersionInfo(
    version: fallback.first,
    buildNumber: fallback.length > 1 ? fallback[1] : '1',
  );
});

final networkInfoProvider = Provider<NetworkInfo>((ref) {
  return NetworkInfo();
});

final connectivityStreamProvider = StreamProvider<bool>((ref) async* {
  final info = ref.watch(networkInfoProvider);
  try {
    yield await info.isConnected;
    yield* info.onConnectivityChanged;
  } catch (_) {
    yield true;
  }
});

final authSessionProvider =
    NotifierProvider<AuthSessionNotifier, AuthSessionState>(
  AuthSessionNotifier.new,
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);

  // Separate lightweight client used exclusively for `/delivery-partner/auth/refresh`
  // so token refresh requests never recursively trigger `DeliveryAuthInterceptor`.
  final refreshDio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      headers: <String, dynamic>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'x-tenant-id': config.tenantId,
      },
    ),
  );

  return ApiClient(
    config: config,
    tokenStorage: tokenStorage,
    refreshHandler: (refreshToken) async {
      try {
        final res = await refreshDio.post<dynamic>(
          ApiEndpoints.authRefresh,
          data: {'refreshToken': refreshToken},
        );
        final body = res.data;
        if (body is Map<String, dynamic> &&
            body['role'] == 'DELIVERY_PARTNER' &&
            body['token'] is String &&
            (body['token'] as String).isNotEmpty) {
          final nextToken = body['token'] as String;
          ref.read(socketServiceProvider).updateAuthToken(nextToken);
          return nextToken;
        }
        return null;
      } catch (_) {
        return null;
      }
    },
    onSessionExpired: () {
      ref.read(authSessionProvider.notifier).markSessionExpired();
    },
  );
});

final socketServiceProvider = Provider<SocketService>((ref) {
  final config = ref.watch(appConfigProvider);
  final service = SocketService(SocketConfig.fromAppConfig(config));
  ref.onDispose(service.dispose);
  return service;
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(ref.watch(appConfigProvider));
});

final appVersionProvider = Provider<String>((ref) => '0.1.0+1');

/// Registered async cleanup hooks executed before logout revokes/clears session tokens.
final beforeLogoutHooksProvider =
    Provider<List<Future<void> Function()>>((ref) => []);
