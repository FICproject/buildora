import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth/auth_repository.dart';
import '../core/auth/auth_state.dart';
import '../core/config/app_config.dart';
import '../core/constants/api_endpoints.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/app_exception.dart';
import '../core/network/api_client.dart';
import '../core/network/network_info.dart';
import '../core/notifications/firebase_push_service.dart';
import '../core/socket/socket_events.dart';
import '../core/socket/socket_service.dart';
import '../core/startup/startup_state.dart';
import '../core/storage/file_upload_models.dart';
import '../core/storage/preferences_service.dart';
import '../core/storage/secure_storage_service.dart';
import '../core/utils/app_logger.dart';
import '../features/kyc/data/kyc_file_picker.dart';
import '../features/kyc/data/kyc_repository.dart';
import '../features/onboarding/domain/onboarding_state.dart';

/// Root compile-time runtime configuration provider.
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

/// Structured safe logger provider.
final appLoggerProvider = Provider<AppLogger>((ref) {
  final config = ref.watch(appConfigProvider);
  return AppLogger(enabled: config.enableDebugLogs);
});

/// `SharedPreferences` instance injected during `bootstrap()`.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden during bootstrap()',
  );
});

/// Non-sensitive local preferences provider.
final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return PreferencesService(prefs);
});

/// Encrypted token storage provider (`FlutterSecureStorage`).
final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService.createDefault();
});

/// Device network connectivity service provider.
final networkInfoProvider = Provider<NetworkInfo>((ref) {
  return ConnectivityNetworkInfo(Connectivity());
});

/// Live connectivity state stream (`true` when online).
final connectivityStatusProvider = StreamProvider<bool>((ref) {
  final networkInfo = ref.watch(networkInfoProvider);
  return networkInfo.onConnectivityChanged;
});

/// Theme mode controller persisted in `PreferencesService`.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    try {
      final prefs = ref.watch(preferencesServiceProvider);
      return switch (prefs.getThemeModeName()) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
    } catch (_) {
      return ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = ref.read(preferencesServiceProvider);
    await prefs.setThemeModeName(mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Manages persistent first-time onboarding status cleanly separate from auth.
class OnboardingNotifier extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState.initial();

  /// Loads onboarding completion flag from [PreferencesService].
  Future<bool> loadStatus() async {
    try {
      final prefs = ref.read(preferencesServiceProvider);
      final completed = prefs.getOnboardingCompleted();
      state = OnboardingState(
        isCompleted: completed,
        isLoaded: true,
      );
      return completed;
    } catch (error) {
      ref.read(appLoggerProvider).warn(
            'Onboarding',
            'Failed to read onboarding preference safely: $error',
          );
      throw const AppException(
        kind: AppErrorKind.storage,
        message: 'Unable to read local onboarding preferences.',
      );
    }
  }

  /// Marks onboarding complete and persists to `SharedPreferences`.
  Future<bool> completeOnboarding() async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final prefs = ref.read(preferencesServiceProvider);
      final saved = await prefs.setOnboardingCompleted(true);
      if (!saved) {
        state = state.copyWith(
          isSaving: false,
          errorMessage: 'Could not save onboarding progress. Please try again.',
        );
        return false;
      }
      state = const OnboardingState(
        isCompleted: true,
        isLoaded: true,
        isSaving: false,
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Unable to save onboarding preference on this device.',
      );
      return false;
    }
  }

  /// Explicitly resets onboarding status so the 3-screen introduction can be shown again.
  Future<void> resetOnboarding() async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final prefs = ref.read(preferencesServiceProvider);
      await prefs.resetOnboarding();
      state = const OnboardingState(
        isCompleted: false,
        isLoaded: true,
        isSaving: false,
      );
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Unable to reset onboarding preference.',
      );
    }
  }
}

final onboardingProvider =
    NotifierProvider<OnboardingNotifier, OnboardingState>(
  OnboardingNotifier.new,
);

/// Centralized `ApiClient` provider wired with refresh and session-expiry handling.
final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final secureStorage = ref.watch(secureStorageServiceProvider);
  final preferences = ref.watch(preferencesServiceProvider);
  final logger = ref.watch(appLoggerProvider);

  return ApiClient(
    config: config,
    secureStorage: secureStorage,
    preferences: preferences,
    logger: logger,
    onSessionExpired: () =>
        ref.read(authSessionProvider.notifier).handleSessionExpired(),
  );
});

/// Centralized file/image upload validation & multipart service provider.
final fileUploadServiceProvider = Provider<VendorFileUploadService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return VendorFileUploadService(apiClient);
});

/// Socket.IO `/realtime` service provider with automatic lifecycle cleanup.
final socketServiceProvider = Provider<SocketService>((ref) {
  final config = ref.watch(appConfigProvider);
  final logger = ref.watch(appLoggerProvider);
  final service = SocketService(config: config, logger: logger);
  ref.onDispose(service.dispose);
  return service;
});

/// Live Socket.IO connection status stream.
final socketStatusProvider = StreamProvider<SocketConnectionStatus>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.statusStream;
});

/// Non-blocking Firebase Push abstraction provider.
final pushNotificationServiceProvider =
    Provider<PushNotificationService>((ref) {
  final logger = ref.watch(appLoggerProvider);
  return UnconfiguredFirebasePushService(logger);
});

/// Auth repository contract provider.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(
    apiClient: ref.watch(apiClientProvider),
    secureStorage: ref.watch(secureStorageServiceProvider),
    preferences: ref.watch(preferencesServiceProvider),
    config: ref.watch(appConfigProvider),
  );
});

/// KYC repository contract provider.
final kycRepositoryProvider = Provider<KycRepository>((ref) {
  return RemoteKycRepository(
    apiClient: ref.watch(apiClientProvider),
    secureStorage: ref.watch(secureStorageServiceProvider),
    preferences: ref.watch(preferencesServiceProvider),
    config: ref.watch(appConfigProvider),
  );
});

/// File picker service provider for business logos and KYC documents.
final kycFilePickerProvider = Provider<KycFilePickerService>((ref) {
  return PlatformKycFilePickerService();
});

/// Reactive authentication & session lifecycle state controller.
class AuthSessionNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState.unknown();

  /// Restores any existing encrypted session on app startup and connects `/realtime`.
  ///
  /// Throws [AppException] with [AppErrorKind.storage] if `SecureStorage` fails
  /// unexpectedly so startup can present a retryable recovery UI.
  Future<void> initializeSession() async {
    final authRepository = ref.read(authRepositoryProvider);
    final logger = ref.read(appLoggerProvider);

    final bool hasTokens;
    try {
      hasTokens = await authRepository.hasStoredSessionTokens();
    } catch (error) {
      logger.error('AuthSession', 'SecureStorage read failure', err: error);
      throw const AppException(
        kind: AppErrorKind.storage,
        message: 'Unable to access secure credential storage.',
      );
    }

    if (!hasTokens) {
      state = const AuthState.unauthenticated();
      return;
    }

    try {
      final accessToken =
          await ref.read(secureStorageServiceProvider).readAccessToken();
      if (accessToken != null &&
          accessToken.isNotEmpty &&
          !VendorJwtInspector.isValidVendorTokenClaims(accessToken)) {
        await authRepository.clearLocalSession();
        ref.read(socketServiceProvider).disconnect();
        state = const AuthState.unauthenticated(
          errorMessage: 'Unauthorized role or invalid session token.',
        );
        return;
      }

      final vendor = await authRepository.fetchCurrentVendor().timeout(
            const Duration(seconds: 12),
          );
      if (vendor.vendorId.isEmpty) {
        await authRepository.clearLocalSession();
        ref.read(socketServiceProvider).disconnect();
        state = const AuthState.unauthenticated(
          errorMessage: 'Invalid vendor profile returned by server.',
        );
        return;
      }
      state = AuthState.authenticated(vendor);

      final freshAccessToken =
          await ref.read(secureStorageServiceProvider).readAccessToken();
      if (freshAccessToken != null && freshAccessToken.isNotEmpty) {
        ref.read(socketServiceProvider).connect(
              accessToken: freshAccessToken,
              tenantId: vendor.tenantId,
            );
        unawaited(_registerDevicePushTokenSafely());
      }
    } catch (error, stackTrace) {
      logger.warn(
        'AuthSession',
        'Session restore fell back to unauthenticated: $error',
      );
      logger.debug('AuthSession', 'Stack trace captured', <String, Object?>{
        'hasStackTrace': stackTrace.toString().isNotEmpty,
      });
      await authRepository.clearLocalSession();
      ref.read(socketServiceProvider).disconnect();
      state = const AuthState.unauthenticated();
    }
  }

  /// Marks an authenticated session directly (used by Phase 3 login and tests).
  Future<void> setAuthenticatedVendor(VendorSessionSummary vendor) async {
    state = AuthState.authenticated(vendor);
    final accessToken =
        await ref.read(secureStorageServiceProvider).readAccessToken();
    if (accessToken != null && accessToken.isNotEmpty) {
      ref.read(socketServiceProvider).connect(
            accessToken: accessToken,
            tenantId: vendor.tenantId,
          );
      unawaited(_registerDevicePushTokenSafely());
    }
  }

  /// Transitions session directly to unauthenticated without a server call.
  Future<void> handleSessionExpired() async {
    ref.read(socketServiceProvider).disconnect();
    unawaited(_deregisterDevicePushTokenSafely());
    unawaited(ref.read(authRepositoryProvider).clearLocalSession());
    state = const AuthState.unauthenticated(
      errorMessage: 'Session expired. Please sign in again.',
    );
  }

  /// Re-fetches `/vendor/auth/me` to refresh backend status and registration prefill.
  Future<VendorSessionSummary?> refreshVendorProfile() async {
    try {
      final vendor =
          await ref.read(authRepositoryProvider).fetchCurrentVendor();
      if (vendor.vendorId.isEmpty) {
        await authRepositorySignOutFallback();
        return null;
      }
      state = AuthState.authenticated(vendor);
      return vendor;
    } on AppException catch (error) {
      if (error.requiresReauth || error.kind == AppErrorKind.forbidden) {
        await authRepositorySignOutFallback();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> authRepositorySignOutFallback() async {
    await ref.read(authRepositoryProvider).clearLocalSession();
    ref.read(socketServiceProvider).disconnect();
    state = const AuthState.unauthenticated();
  }

  /// Signs out cleanly, revoking server session and clearing secure tokens.
  Future<void> signOut() async {
    ref.read(socketServiceProvider).disconnect();
    await _deregisterDevicePushTokenSafely();
    try {
      await ref.read(authRepositoryProvider).logout();
    } catch (_) {
      // `logout()` always clears local tokens in its finally block.
    }
    state = const AuthState.unauthenticated();
  }

  Future<void> _registerDevicePushTokenSafely() async {
    try {
      final push = ref.read(pushNotificationServiceProvider);
      final token = await push.getDeviceToken();
      if (token == null || token.trim().length < 10) return;
      final platform = Platform.isIOS ? 'IOS' : 'ANDROID';
      await ref.read(apiClientProvider).rawDio.post<dynamic>(
        ApiEndpoints.notificationsDeviceToken,
        options: Options(
          headers: <String, String>{
            'X-Portal': AppConstants.portalHeaderValue,
          },
        ),
        data: <String, dynamic>{
          'token': token.trim(),
          'platform': platform,
        },
      );
    } catch (_) {
      // Non-blocking when Firebase push is unconfigured or offline.
    }
  }

  Future<void> _deregisterDevicePushTokenSafely() async {
    try {
      final push = ref.read(pushNotificationServiceProvider);
      final token = await push.getDeviceToken();
      if (token != null && token.trim().length >= 10) {
        await ref.read(apiClientProvider).rawDio.delete<dynamic>(
          ApiEndpoints.notificationsDeviceToken,
          options: Options(
            headers: <String, String>{
              'X-Portal': AppConstants.portalHeaderValue,
            },
          ),
          queryParameters: <String, dynamic>{'token': token.trim()},
        );
      }
      await push.clearTokenOnLogout();
    } catch (_) {
      // Best-effort token cleanup on logout/session expiry.
    }
  }
}

final authSessionProvider = NotifierProvider<AuthSessionNotifier, AuthState>(
  AuthSessionNotifier.new,
);

/// Coordinates Splash startup initialization, dependency checks, and routing readiness.
class StartupNotifier extends Notifier<StartupState> {
  bool _depsFinished = false;
  bool _visualAnimationFinished = false;

  @override
  StartupState build() => const StartupState.idle();

  /// Executes bounded startup initialization (config, prefs, onboarding, push, warmup, auth).
  Future<void> initialize({
    bool runWarmup = true,
    bool requireAnimationBeat = false,
  }) async {
    if (state.status == StartupStatus.initializing || state.isReady) {
      return;
    }

    _depsFinished = false;
    if (!requireAnimationBeat) {
      _visualAnimationFinished = true;
    }

    state = const StartupState.initializing();
    final logger = ref.read(appLoggerProvider);

    try {
      // 1. Validate runtime environment config
      final config = ref.read(appConfigProvider);
      logger
          .info('Startup', 'Initializing ${config.appName}', <String, Object?>{
        'environment': config.environment.displayName,
        'tenantId': config.defaultTenantId,
      });

      // 2. Load onboarding completion status from SharedPreferences
      await ref.read(onboardingProvider.notifier).loadStatus();

      // 3. Initialize safe push stub (non-blocking if unconfigured)
      await ref.read(pushNotificationServiceProvider).initializeSafely();

      // 4. Fire non-blocking Render backend health warmup
      if (runWarmup) {
        unawaited(ref.read(apiClientProvider).warmupHealth());
      }

      // 5. Check SecureStorage & restore/verify existing vendor session
      await ref.read(authSessionProvider.notifier).initializeSession();

      _depsFinished = true;
      _completeIfReady();
    } on AppException catch (error) {
      state = StartupState.error(errorMessage: error.message);
    } catch (_) {
      state = const StartupState.error(
        errorMessage:
            'Unable to finish app initialization. Please retry to continue.',
      );
    }
  }

  /// Marks the Splash fade/scale animation complete so GoRouter can advance.
  void markVisualAnimationCompleted() {
    _visualAnimationFinished = true;
    _completeIfReady();
  }

  /// Allows recovery into Login if storage/init hit a non-blocking obstacle.
  void continueUnauthenticated() {
    ref.read(authSessionProvider.notifier).handleSessionExpired();
    _depsFinished = true;
    _visualAnimationFinished = true;
    state = const StartupState.ready();
  }

  void _completeIfReady() {
    if (_depsFinished && _visualAnimationFinished && !state.hasError) {
      state = const StartupState.ready();
    }
  }
}

final startupProvider = NotifierProvider<StartupNotifier, StartupState>(
  StartupNotifier.new,
);
