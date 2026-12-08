import 'package:go_router/go_router.dart';
import '../core/auth/auth_state.dart';
import 'route_names.dart';

/// Authentication & session route guard foundation for BUILDORA 60 Mobile.
class AppRouteGuards {
  AppRouteGuards._();

  static const List<String> _protectedPrefixes = [
    RouteNames.addresses,
    RouteNames.checkout,
    RouteNames.payment,
    RouteNames.wallet,
    RouteNames.membershipHistory,
    RouteNames.accountOverview,
    RouteNames.notifications,
    RouteNames.supportTickets,
    RouteNames.supportNewTicket,
    RouteNames.profile,
    RouteNames.settings,
  ];

  static const Set<String> _authRoutes = {
    RouteNames.login,
    RouteNames.register,
    RouteNames.otp,
  };

  static bool requiresAuth(String location) {
    if (location.startsWith('${RouteNames.orders}/')) {
      return true;
    }
    return _protectedPrefixes.any(
      (prefix) => location == prefix || location.startsWith('$prefix/'),
    );
  }

  /// Redirects unauthenticated users (or active OTP verification) away from
  /// protected routes to `/login?from=...`, while bouncing already-signed-in users
  /// away from `/login`, `/register`, and `/otp`.
  static String? handleRedirect({
    required AuthFoundationState authState,
    required GoRouterState routerState,
    bool enforceAuth = true,
    bool isOtpVerificationInProgress = false,
    bool holdOtpSuccessScreen = false,
  }) {
    if (!enforceAuth) return null;

    final loc = routerState.matchedLocation;

    // Prevent navigation away from active OTP verification / success checkmark
    if (isOtpVerificationInProgress || holdOtpSuccessScreen) {
      if (requiresAuth(loc)) return RouteNames.otp;
      return null;
    }

    if (!authState.isAuthenticated && requiresAuth(loc)) {
      final encoded = Uri.encodeComponent(routerState.uri.toString());
      return '${RouteNames.login}?from=$encoded';
    }

    if (authState.isAuthenticated && _authRoutes.contains(loc)) {
      final fromParam = routerState.uri.queryParameters['from'];
      if (fromParam != null &&
          fromParam.startsWith('/') &&
          !_authRoutes.contains(fromParam)) {
        return fromParam;
      }
      return RouteNames.home;
    }

    return null;
  }
}
