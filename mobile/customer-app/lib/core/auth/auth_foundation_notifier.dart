import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/core_providers.dart';
import '../api/api_endpoints.dart';
import '../logging/app_logger.dart';
import '../notifications/customer_push_notification_provider.dart';
import '../realtime/order_socket_provider.dart';
import 'auth_state.dart';

/// Phase 1 authentication foundation managing token storage, session restoration
/// via `/api/v1/auth/session`, and secure logout via `/api/v1/auth/logout`.
class AuthFoundationNotifier extends Notifier<AuthFoundationState> {
  @override
  AuthFoundationState build() => const AuthFoundationState();

  /// Restores cached local credentials synchronously/without network latency so
  /// startup never blocks behind slow `/auth/session` roundtrips.
  Future<bool> hydrateLocalSession() async {
    final storage = ref.read(secureStorageProvider);
    final accessToken = await storage.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      state = const AuthFoundationState(status: AuthStatus.unauthenticated);
      ref.read(appShellProvider.notifier).setAuthenticated(false);
      return false;
    }

    String? customerId;
    String? displayName;
    try {
      final rawUser = await storage.getUserJson();
      if (rawUser != null && rawUser.isNotEmpty) {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map<String, dynamic>) {
          customerId = decoded['id']?.toString();
          displayName = decoded['name']?.toString();
        }
      }
    } catch (_) {
      // Optional metadata read; missing mock stub or corrupt JSON falls back cleanly.
    }

    state = AuthFoundationState(
      status: AuthStatus.authenticated,
      customerId: customerId,
      displayName: displayName,
    );
    ref.read(appShellProvider.notifier).setAuthenticated(true);
    return true;
  }

  /// Checks stored tokens and validates active session against backend `/auth/session`.
  Future<void> restoreSession() async {
    final storage = ref.read(secureStorageProvider);
    final accessToken = await storage.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      state = const AuthFoundationState(status: AuthStatus.unauthenticated);
      ref.read(appShellProvider.notifier).setAuthenticated(false);
      return;
    }

    if (!ref.mounted) return;
    state = state.copyWith(isBusy: true);
    try {
      final api = ref.read(apiClientProvider);
      var raw = await api.get<dynamic>(
        ApiEndpoints.session,
        unwrap: false,
      );
      if (!ref.mounted) return;

      // `/auth/session` returns HTTP 200 `{ authenticated: false }` when expired;
      // attempt token refresh before signing out unless account is suspended.
      if (raw is Map<String, dynamic> &&
          raw['authenticated'] != true &&
          raw['suspended'] != true) {
        final refreshToken = await storage.getRefreshToken();
        if (!ref.mounted) return;
        if (refreshToken != null && refreshToken.isNotEmpty) {
          try {
            final refreshRes = await api.post<dynamic>(
              ApiEndpoints.refreshToken,
              data: <String, dynamic>{'refreshToken': refreshToken},
              unwrap: false,
            );
            if (!ref.mounted) return;
            final newToken = (refreshRes is Map<String, dynamic>)
                ? (refreshRes['token'] ??
                        (refreshRes['data'] as Map?)?['token'])
                    ?.toString()
                : null;
            if (newToken != null && newToken.isNotEmpty) {
              await storage.saveAccessToken(newToken);
              if (!ref.mounted) return;
              raw = await api.get<dynamic>(
                ApiEndpoints.session,
                unwrap: false,
              );
              if (!ref.mounted) return;
            }
          } catch (_) {
            // Refresh token invalid/expired; fall through cleanly to clearSession.
          }
        }
      }

      if (raw is Map<String, dynamic> && raw['authenticated'] == true) {
        final user = raw['user'] as Map<String, dynamic>?;
        final latestToken = await storage.getAccessToken() ?? accessToken;
        if (!ref.mounted) return;
        await storage.saveSessionTokens(
          accessToken: latestToken,
          userJson: user != null ? jsonEncode(user) : null,
        );
        if (!ref.mounted) return;
        state = AuthFoundationState(
          status: AuthStatus.authenticated,
          customerId: user?['id']?.toString(),
          displayName: user?['name']?.toString(),
        );
        ref.read(appShellProvider.notifier).setAuthenticated(true);
        return;
      }

      await storage.clearSession();
      if (!ref.mounted) return;
      state = const AuthFoundationState(status: AuthStatus.unauthenticated);
      ref.read(appShellProvider.notifier).setAuthenticated(false);
    } catch (e) {
      AppLogger.warn(
          'Auth', 'Session restore deferred or expired', e.toString());
      if (!ref.mounted) return;
      // Keep cached token if only network failed; clear if unauthorized was already triggered
      final tokenAfter = await storage.getAccessToken();
      if (!ref.mounted) return;
      if (tokenAfter == null || tokenAfter.isEmpty) {
        state = const AuthFoundationState(status: AuthStatus.sessionExpired);
        ref.read(appShellProvider.notifier).setAuthenticated(false);
      } else {
        state = const AuthFoundationState(status: AuthStatus.authenticated);
        ref.read(appShellProvider.notifier).setAuthenticated(true);
      }
    }
  }

  Future<void> saveAuthenticatedSession({
    required String accessToken,
    String? refreshToken,
    Map<String, dynamic>? user,
  }) async {
    final storage = ref.read(secureStorageProvider);
    await storage.saveSessionTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userJson: user != null ? jsonEncode(user) : null,
    );
    state = AuthFoundationState(
      status: AuthStatus.authenticated,
      customerId: user?['id']?.toString(),
      displayName: user?['name']?.toString(),
    );
    ref.read(appShellProvider.notifier).setAuthenticated(true);
  }

  Future<void> logout() async {
    final storage = ref.read(secureStorageProvider);
    final refreshToken = await storage.getRefreshToken();
    try {
      await ref
          .read(customerPushNotificationServiceProvider)
          .deregisterOnLogout();
    } catch (_) {
      // Non-blocking push token deregistration
    }
    try {
      ref.read(orderSocketProvider.notifier).disconnect();
    } catch (_) {
      // Safe disconnect if socket provider has not attached
    }
    try {
      await ref.read(apiClientProvider).post<dynamic>(
            ApiEndpoints.logout,
            data: refreshToken != null
                ? {'refreshToken': refreshToken}
                : const {},
            unwrap: false,
          );
    } catch (_) {
      // Logout cleanup proceeds locally even if network fails
    } finally {
      final cache = ref.read(localCacheProvider);
      await storage.clearSession();
      await cache.clearGuestCart();
      await cache.clearSelectedAddressId();
      state = const AuthFoundationState(status: AuthStatus.unauthenticated);
      final shell = ref.read(appShellProvider.notifier);
      shell.setCartCount(0);
      shell.setUnreadNotifications(0);
      shell.setAuthenticated(false);
    }
  }

  void updateDisplayName(String displayName) {
    final clean = displayName.trim();
    if (clean.isEmpty || !state.isAuthenticated) return;
    state = state.copyWith(displayName: clean);
  }

  void markSessionExpired() {
    state = const AuthFoundationState(status: AuthStatus.sessionExpired);
    ref.read(appShellProvider.notifier).setAuthenticated(false);
  }
}

final authFoundationProvider =
    NotifierProvider<AuthFoundationNotifier, AuthFoundationState>(
  AuthFoundationNotifier.new,
);
