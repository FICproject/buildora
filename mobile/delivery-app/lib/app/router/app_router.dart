import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/app_error_view.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../features/authentication/presentation/screens/account_status_screen.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/otp_verification_screen.dart';
import '../../features/authentication/presentation/screens/registration_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/delivery_requests/presentation/screens/delivery_request_detail_screen.dart';
import '../../features/delivery_requests/presentation/screens/delivery_requests_screen.dart';
import '../../features/kyc/presentation/screens/kyc_status_screen.dart';
import '../../features/kyc/presentation/screens/kyc_wizard_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/module_placeholder_screen.dart';
import 'route_guards.dart';
import 'route_names.dart';
import 'route_paths.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRefresh = ValueNotifier<int>(0);
  ref.listen(authSessionProvider, (_, __) {
    authRefresh.value++;
  });
  ref.onDispose(authRefresh.dispose);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: authRefresh,
    redirect: (context, state) {
      final authState = ref.read(authSessionProvider);
      final onboardingDone =
          ref.read(localStorageProvider).hasCompletedOnboarding;
      return RouteGuards.evaluateRedirect(
        matchedPath: state.matchedLocation,
        authState: authState,
        onboardingCompleted: onboardingDone,
      );
    },
    errorBuilder: (context, state) => AppScaffold(
      appBar: const AppHeader(title: 'Route Not Found'),
      body: AppErrorView(
        title: 'Unknown Route',
        message: 'No screen matches "${state.uri.path}".',
        retryLabel: 'Return to Splash',
        onRetry: () => context.go(RoutePaths.splash),
      ),
    ),
    routes: <RouteBase>[
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        builder: (context, state) => const RegistrationScreen(),
      ),
      GoRoute(
        path: RoutePaths.otpVerification,
        name: RouteNames.otpVerification,
        builder: (context, state) => const OtpVerificationScreen(),
      ),
      GoRoute(
        path: RoutePaths.accountStatus,
        name: RouteNames.accountStatus,
        builder: (context, state) => const AccountStatusScreen(),
      ),
      GoRoute(
        path: RoutePaths.kyc,
        name: RouteNames.kyc,
        builder: (context, state) => const KycWizardScreen(),
      ),
      GoRoute(
        path: RoutePaths.kycStatus,
        name: RouteNames.kycStatus,
        builder: (context, state) => const KycStatusScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return Scaffold(
            body: navigationShell,
            bottomNavigationBar: AppBottomNavFoundation(
              currentIndex: navigationShell.currentIndex,
              onDestinationSelected: (idx) => navigationShell.goBranch(
                idx,
                initialLocation: idx == navigationShell.currentIndex,
              ),
            ),
          );
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.dashboard,
                name: RouteNames.dashboard,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.deliveryRequests,
                name: RouteNames.deliveryRequests,
                builder: (context, state) => const DeliveryRequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.earnings,
                name: RouteNames.earnings,
                builder: (context, state) => const ModulePlaceholderScreen(
                  title: 'Earnings & Settlements',
                  subtitle:
                      'Trip payout ledger and settlement tracking will be built in Phase 11.',
                  phaseLabel: 'Phase 11 Placeholder',
                  icon: Icons.account_balance_wallet_outlined,
                  backendDependencyNote:
                      'Backend Dependency (Phase 0): `DeliveryEarningLedgerModel` pending Phase 11.',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.history,
                name: RouteNames.history,
                builder: (context, state) => const ModulePlaceholderScreen(
                  title: 'Delivery History',
                  subtitle:
                      'Completed, cancelled, failed, and rejected assignment logs will be built in Phase 10.',
                  phaseLabel: 'Phase 10 Placeholder',
                  icon: Icons.history_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                name: RouteNames.profile,
                builder: (context, state) => const ModulePlaceholderScreen(
                  title: 'Partner Profile',
                  subtitle:
                      'Personal profile, vehicle info, and verification badge will be built in Phase 13.',
                  phaseLabel: 'Phase 13 Placeholder',
                  icon: Icons.person_outline_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.deliveryRequestDetail,
        name: RouteNames.deliveryRequestDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return DeliveryRequestDetailScreen(requestId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.activeDelivery,
        name: RouteNames.activeDelivery,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Active Delivery Operations',
          subtitle:
              'Unified active delivery workspace will be built across Phases 7–9.',
          phaseLabel: 'Phases 7–9 Placeholder',
          icon: Icons.route_outlined,
        ),
      ),
      GoRoute(
        path: RoutePaths.pickup,
        name: RouteNames.pickup,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Vendor Warehouse Pickup',
          subtitle:
              'Vendor location verification and package checklist will be built in Phase 7.',
          phaseLabel: 'Phase 7 Placeholder',
          icon: Icons.warehouse_outlined,
        ),
      ),
      GoRoute(
        path: RoutePaths.deliveryCompletion,
        name: RouteNames.deliveryCompletion,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Customer Site Delivery & POD',
          subtitle:
              '4-digit delivery OTP and Proof of Delivery workflow will be built in Phase 8.',
          phaseLabel: 'Phase 8 Placeholder',
          icon: Icons.fact_check_outlined,
        ),
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Notifications',
          subtitle: 'Delivery partner alerts center will be built in Phase 12.',
          phaseLabel: 'Phase 12 Placeholder',
          icon: Icons.notifications_none_rounded,
        ),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Settings & Preferences',
          subtitle:
              'Theme, availability, notification preferences, and security settings will be built in Phase 13.',
          phaseLabel: 'Phase 13 Placeholder',
          icon: Icons.settings_outlined,
        ),
      ),
      GoRoute(
        path: RoutePaths.support,
        name: RouteNames.support,
        builder: (context, state) => const ModulePlaceholderScreen(
          title: 'Support & Issue Reporting',
          subtitle:
              'Order-linked delivery incident reporting will be built in Phase 12.',
          phaseLabel: 'Phase 12 Placeholder',
          icon: Icons.support_agent_outlined,
        ),
      ),
    ],
  );
});
