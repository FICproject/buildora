import '../../core/auth/auth_state.dart';
import 'route_paths.dart';

/// Centralized GoRouter redirect guard enforcing Delivery Partner auth & account status gates.
///
/// Never bypasses authentication with fake logged-in users.
class RouteGuards {
  RouteGuards._();

  static const Set<String> publicPaths = <String>{
    RoutePaths.splash,
    RoutePaths.onboarding,
    RoutePaths.login,
    RoutePaths.register,
    RoutePaths.otpVerification,
  };

  static const Set<String> authEntryPaths = <String>{
    RoutePaths.login,
    RoutePaths.register,
    RoutePaths.otpVerification,
  };

  static const Set<String> protectedPaths = <String>{
    RoutePaths.accountStatus,
    RoutePaths.kyc,
    RoutePaths.kycStatus,
    RoutePaths.dashboard,
    RoutePaths.deliveryRequests,
    RoutePaths.deliveryRequestDetail,
    RoutePaths.activeDelivery,
    RoutePaths.pickup,
    RoutePaths.deliveryCompletion,
    RoutePaths.history,
    RoutePaths.earnings,
    RoutePaths.notifications,
    RoutePaths.profile,
    RoutePaths.profilePersonalInfo,
    RoutePaths.profileEdit,
    RoutePaths.profileVehicle,
    RoutePaths.profileBankAccount,
    RoutePaths.profileSecurity,
    RoutePaths.settings,
    RoutePaths.support,
  };

  static String? evaluateRedirect({
    required String matchedPath,
    required AuthSessionState authState,
    required bool onboardingCompleted,
  }) {
    final isPublic = publicPaths.contains(matchedPath);
    final isProtected = protectedPaths.contains(matchedPath);

    // Suspended accounts cannot perform KYC edits or operational deliveries.
    if (authState.status == AuthStatus.suspended) {
      if (authEntryPaths.contains(matchedPath) ||
          (isProtected &&
              matchedPath != RoutePaths.accountStatus &&
              matchedPath != RoutePaths.kycStatus &&
              matchedPath != RoutePaths.profileSecurity &&
              matchedPath != RoutePaths.settings &&
              matchedPath != RoutePaths.support)) {
        return RoutePaths.accountStatus;
      }
      return null;
    }

    // Rejected partners land on status/rejection view and may navigate to `/kyc` to correct & resubmit.
    if (authState.status == AuthStatus.rejected) {
      if (authEntryPaths.contains(matchedPath) ||
          (isProtected &&
              matchedPath != RoutePaths.accountStatus &&
              matchedPath != RoutePaths.kycStatus &&
              matchedPath != RoutePaths.kyc &&
              matchedPath != RoutePaths.profileSecurity &&
              matchedPath != RoutePaths.settings &&
              matchedPath != RoutePaths.support)) {
        return RoutePaths.accountStatus;
      }
      return null;
    }

    // Submitted / Under Review partners are locked out of operational & edit wizard routes.
    if (authState.status == AuthStatus.pendingVerification &&
        authState.accountStatus == 'PENDING_VERIFICATION') {
      if (authEntryPaths.contains(matchedPath) ||
          (isProtected &&
              matchedPath != RoutePaths.accountStatus &&
              matchedPath != RoutePaths.kycStatus &&
              matchedPath != RoutePaths.profile &&
              matchedPath != RoutePaths.profilePersonalInfo &&
              matchedPath != RoutePaths.profileVehicle &&
              matchedPath != RoutePaths.profileBankAccount &&
              matchedPath != RoutePaths.profileSecurity &&
              matchedPath != RoutePaths.settings &&
              matchedPath != RoutePaths.support)) {
        return RoutePaths.accountStatus;
      }
      return null;
    }

    // Registered partners awaiting KYC submission or resubmission go to `/kyc` or `/kyc-status`.
    if (authState.status == AuthStatus.pendingVerification) {
      if (isProtected &&
          matchedPath != RoutePaths.kyc &&
          matchedPath != RoutePaths.kycStatus &&
          matchedPath != RoutePaths.profile &&
          matchedPath != RoutePaths.profilePersonalInfo &&
          matchedPath != RoutePaths.profileEdit &&
          matchedPath != RoutePaths.profileVehicle &&
          matchedPath != RoutePaths.profileBankAccount &&
          matchedPath != RoutePaths.profileSecurity &&
          matchedPath != RoutePaths.settings &&
          matchedPath != RoutePaths.support) {
        return RoutePaths.kyc;
      }
      if (authEntryPaths.contains(matchedPath)) {
        return RoutePaths.kyc;
      }
      return null;
    }

    if (!authState.isAuthenticated && isProtected) {
      return RoutePaths.login;
    }

    // Authenticated ACTIVE/APPROVED Delivery Partners visiting auth, KYC edit, or status gates go to Dashboard/Status.
    if (authState.isAuthenticated &&
        (authEntryPaths.contains(matchedPath) ||
            matchedPath == RoutePaths.accountStatus)) {
      return RoutePaths.dashboard;
    }
    if (authState.isAuthenticated && matchedPath == RoutePaths.kyc) {
      return RoutePaths.kycStatus;
    }

    if (!isPublic && !isProtected) {
      return null; // Let GoRouter `errorBuilder` handle unknown paths cleanly.
    }
    return null;
  }
}
