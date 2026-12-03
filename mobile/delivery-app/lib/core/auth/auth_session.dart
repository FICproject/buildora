import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/authentication/data/models/auth_models.dart';
import '../../features/authentication/domain/entities/delivery_partner_user.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../shared/providers/core_providers.dart';
import '../errors/app_exception.dart';
import '../utils/logger.dart';
import 'auth_state.dart';

/// Phase 3 authenticated Delivery Partner session controller.
///
/// Validates stored tokens against `/api/v1/delivery-partner/auth/session`,
/// enforces strict `DELIVERY_PARTNER` role isolation, synchronizes live backend
/// account statuses, and wipes encrypted session storage cleanly on logout/expiry.
class AuthSessionNotifier extends Notifier<AuthSessionState> {
  @override
  AuthSessionState build() => const AuthSessionState();

  void applyAuthenticatedPartner(DeliveryPartnerUser partner) {
    if (!partner.isDeliveryPartnerRole || partner.id.isEmpty) {
      state = const AuthSessionState(status: AuthStatus.unauthenticated);
      return;
    }

    final reason = partner.status == DeliveryPartnerAccountStatus.suspended
        ? partner.suspensionReason
        : partner.rejectionReason;

    state = AuthSessionState(
      status: partner.toAuthStatus(),
      partnerId: partner.id,
      displayName: partner.fullName,
      phone: partner.phone,
      role: partner.role,
      accountStatus: partner.accountStatusCode,
      kycStatus: partner.kycStatus,
      statusReason: reason,
    );
  }

  void syncKycOutcome({
    required String accountStatus,
    required String kycStatus,
    String? statusReason,
  }) {
    final parsed = parseDeliveryPartnerStatus(accountStatus);
    final authStatus = switch (parsed) {
      DeliveryPartnerAccountStatus.approved ||
      DeliveryPartnerAccountStatus.active =>
        AuthStatus.authenticated,
      DeliveryPartnerAccountStatus.kycPending ||
      DeliveryPartnerAccountStatus.pendingVerification =>
        AuthStatus.pendingVerification,
      DeliveryPartnerAccountStatus.rejected => AuthStatus.rejected,
      DeliveryPartnerAccountStatus.inactive ||
      DeliveryPartnerAccountStatus.suspended =>
        AuthStatus.suspended,
    };
    state = state.copyWith(
      status: authStatus,
      accountStatus: accountStatus,
      kycStatus: kycStatus,
      statusReason: statusReason,
    );
  }

  Future<void> restoreSession() async {
    state = state.copyWith(isBusy: true);
    try {
      final tokenStorage = ref.read(tokenStorageProvider);
      final token = await tokenStorage.getAccessToken();
      if (token == null || token.isEmpty) {
        state = const AuthSessionState(status: AuthStatus.unauthenticated);
        return;
      }

      // First verify cached snapshot does not hold a non-DELIVERY_PARTNER role.
      DeliveryPartnerUser? cachedPartner;
      final profileJson = await tokenStorage.getSessionProfileJson();
      if (profileJson != null && profileJson.isNotEmpty) {
        final decoded = jsonDecode(profileJson);
        if (decoded is Map<String, dynamic>) {
          cachedPartner = DeliveryPartnerUserModel.fromJson(decoded);
          if (!cachedPartner.isDeliveryPartnerRole ||
              cachedPartner.id.isEmpty) {
            await tokenStorage.clearSession();
            state = const AuthSessionState(status: AuthStatus.unauthenticated);
            return;
          }
        }
      }

      try {
        final liveSession =
            await ref.read(authRepositoryProvider).fetchSession();
        if (!liveSession.authenticated ||
            liveSession.partner == null ||
            !liveSession.partner!.isDeliveryPartnerRole) {
          // Try explicit refresh if refresh token exists before clearing session
          final refreshToken = await tokenStorage.getRefreshToken();
          if (refreshToken != null && refreshToken.isNotEmpty) {
            final newAccess = await ref
                .read(authRepositoryProvider)
                .refreshAccessToken(refreshToken);
            if (newAccess != null && newAccess.isNotEmpty) {
              final retried =
                  await ref.read(authRepositoryProvider).fetchSession();
              if (retried.authenticated &&
                  retried.partner != null &&
                  retried.partner!.isDeliveryPartnerRole) {
                applyAuthenticatedPartner(retried.partner!);
                return;
              }
            }
          }
          await tokenStorage.clearSession();
          state = const AuthSessionState(status: AuthStatus.unauthenticated);
          return;
        }

        applyAuthenticatedPartner(liveSession.partner!);
      } on UnauthorizedException {
        await tokenStorage.clearSession();
        state = const AuthSessionState(status: AuthStatus.unauthenticated);
      } on ForbiddenException catch (e) {
        await tokenStorage.clearSession();
        state = AuthSessionState(
          status: AuthStatus.suspended,
          statusReason: e.message,
          accountStatus: 'SUSPENDED',
        );
      } on AppException catch (e) {
        // Offline / transient network unavailability: keep valid cached partner role only.
        if (cachedPartner != null &&
            cachedPartner.isDeliveryPartnerRole &&
            (e is NetworkException || e is TimeoutException)) {
          applyAuthenticatedPartner(cachedPartner);
        } else {
          state = const AuthSessionState(status: AuthStatus.unauthenticated);
        }
      }
    } catch (e, st) {
      AppLogger.error('AuthSession', 'Session restore failed cleanly', e, st);
      state = const AuthSessionState(status: AuthStatus.unauthenticated);
    }
  }

  void markSessionExpired() {
    try {
      ref.read(socketServiceProvider).clearSession();
    } catch (_) {}
    state = const AuthSessionState(status: AuthStatus.unauthenticated);
  }

  Future<void> logout() async {
    state = state.copyWith(isBusy: true);
    final hooks = List<Future<void> Function()>.from(
      ref.read(beforeLogoutHooksProvider),
    );
    for (final hook in hooks) {
      try {
        await hook();
      } catch (e) {
        AppLogger.warn('AuthSession', 'Pre-logout hook failed', e);
      }
    }
    try {
      await ref.read(authRepositoryProvider).logout();
    } catch (e) {
      AppLogger.warn('AuthSession', 'Remote logout error (cleared locally)', e);
    }
    await signOutLocally();
  }

  Future<void> signOutLocally() async {
    try {
      ref.read(socketServiceProvider).clearSession();
    } catch (_) {}
    try {
      await ref.read(tokenStorageProvider).clearSession();
    } catch (e) {
      AppLogger.warn('AuthSession', 'Error clearing tokens during signOut', e);
    }
    state = const AuthSessionState(status: AuthStatus.unauthenticated);
  }
}
