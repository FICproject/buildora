import '../auth/auth_state.dart';
import '../startup/startup_state.dart';
import 'route_names.dart';

/// Pure route redirect resolver mirroring `apps/vendor-web` `ProtectedRoute.tsx`
/// plus first-time onboarding & startup splash gating.
abstract final class RouteGuards {
  /// Returns the target redirect path for the current [startupState], [authState],
  /// [onboardingCompleted] flag, and [location], or `null` when navigation should proceed.
  static String? resolveRedirect({
    required StartupState startupState,
    required AuthState authState,
    required bool onboardingCompleted,
    required String location,
  }) {
    final normalizedPath = _normalizePath(location);

    if (!startupState.isReady || authState.status == AuthStatus.unknown) {
      return normalizedPath == RoutePaths.splash ? null : RoutePaths.splash;
    }

    if (!authState.isAuthenticated || authState.vendor == null) {
      if (!onboardingCompleted) {
        return normalizedPath == RoutePaths.welcomeOnboarding
            ? null
            : RoutePaths.welcomeOnboarding;
      }

      if (RoutePaths.publicAuthPaths.contains(normalizedPath)) {
        return null;
      }
      return RoutePaths.login;
    }

    final vendor = authState.vendor!;
    final homePath = homePathForStatus(vendor.accountStatus);

    if (normalizedPath == '/' ||
        normalizedPath == RoutePaths.splash ||
        normalizedPath == RoutePaths.welcomeOnboarding) {
      return homePath;
    }

    if (RoutePaths.publicAuthPaths.contains(normalizedPath)) {
      if (normalizedPath == RoutePaths.register &&
          (vendor.accountStatus.isDraft ||
              vendor.accountStatus == VendorAccountStatus.needsChanges)) {
        return null;
      }
      return homePath;
    }

    if (!vendor.accountStatus.isOperational) {
      final canAccessKycWizard = vendor.accountStatus.isDraft ||
          vendor.accountStatus == VendorAccountStatus.needsChanges ||
          vendor.accountStatus == VendorAccountStatus.rejected;
      if (canAccessKycWizard &&
          RoutePaths.kycFlowPaths.contains(normalizedPath)) {
        return null;
      }
      if (vendor.accountStatus.isDraft &&
          normalizedPath == RoutePaths.applicationStatus) {
        return null;
      }
      if (vendor.accountStatus == VendorAccountStatus.needsChanges &&
          normalizedPath == RoutePaths.register) {
        return null;
      }
      return normalizedPath == homePath ? null : homePath;
    }

    // Approved vendors should not land back on rejection/restriction/status hold or KYC setup screens.
    if (RoutePaths.statusGatePaths.contains(normalizedPath) ||
        RoutePaths.kycFlowPaths.contains(normalizedPath)) {
      return RoutePaths.dashboard;
    }

    return null;
  }

  /// Resolves the canonical landing route for each [VendorAccountStatus].
  static String homePathForStatus(VendorAccountStatus status) {
    return switch (status) {
      VendorAccountStatus.approved => RoutePaths.dashboard,
      VendorAccountStatus.rejected => RoutePaths.rejectionDetails,
      VendorAccountStatus.suspended ||
      VendorAccountStatus.disabled =>
        RoutePaths.accountRestricted,
      VendorAccountStatus.draft => RoutePaths.register,
      VendorAccountStatus.pendingReview ||
      VendorAccountStatus.needsChanges =>
        RoutePaths.applicationStatus,
    };
  }

  static String _normalizePath(String location) {
    final parsed = Uri.tryParse(location);
    if (parsed == null || parsed.path.isEmpty) {
      return '/';
    }
    return parsed.path;
  }
}
