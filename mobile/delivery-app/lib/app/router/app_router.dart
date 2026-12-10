import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/app_error_view.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../features/authentication/presentation/screens/account_status_screen.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/otp_verification_screen.dart';
import '../../features/authentication/presentation/screens/registration_screen.dart';
import '../../features/customer_delivery/presentation/screens/delivery_completion_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/delivery_requests/presentation/screens/delivery_request_detail_screen.dart';
import '../../features/delivery_requests/presentation/screens/delivery_requests_screen.dart';
import '../../features/delivery_requests/presentation/widgets/incoming_delivery_popup.dart';
import '../../features/earnings/presentation/screens/earnings_dashboard_screen.dart';
import '../../features/earnings/presentation/screens/settlement_detail_screen.dart';
import '../../features/earnings/presentation/screens/settlement_history_screen.dart';
import '../../features/history/presentation/screens/delivery_history_detail_screen.dart';
import '../../features/history/presentation/screens/delivery_history_screen.dart';
import '../../features/kyc/presentation/screens/kyc_status_screen.dart';
import '../../features/kyc/presentation/screens/kyc_wizard_screen.dart';
import '../../features/live_tracking/presentation/screens/live_map_screen.dart';
import '../../features/notifications/presentation/screens/notification_preferences_screen.dart';
import '../../features/notifications/presentation/screens/notifications_centre_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/pickup/presentation/screens/pickup_screen.dart';
import '../../features/profile/presentation/screens/app_settings_screen.dart';
import '../../features/profile/presentation/screens/bank_account_details_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/personal_information_screen.dart';
import '../../features/profile/presentation/screens/privacy_security_screen.dart';
import '../../features/profile/presentation/screens/profile_dashboard_screen.dart';
import '../../features/profile/presentation/screens/vehicle_details_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/support/presentation/screens/create_support_ticket_screen.dart';
import '../../features/support/presentation/screens/help_centre_screen.dart';
import '../../features/support/presentation/screens/support_home_screen.dart';
import '../../features/support/presentation/screens/support_ticket_detail_screen.dart';
import '../../shared/providers/core_providers.dart';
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
          return IncomingDeliveryPopupListener(
            child: Scaffold(
              body: navigationShell,
              bottomNavigationBar: AppBottomNavFoundation(
                currentIndex: navigationShell.currentIndex,
                onDestinationSelected: (idx) => navigationShell.goBranch(
                  idx,
                  initialLocation: idx == navigationShell.currentIndex,
                ),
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
                builder: (context, state) => const EarningsDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.history,
                name: RouteNames.history,
                builder: (context, state) => const DeliveryHistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                name: RouteNames.profile,
                builder: (context, state) => const ProfileDashboardScreen(),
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
        builder: (context, state) => LiveMapScreen(
          vendorOrderId: state.uri.queryParameters['id'],
        ),
      ),
      GoRoute(
        path: RoutePaths.pickup,
        name: RouteNames.pickup,
        builder: (context, state) => PickupScreen(
          vendorOrderId: state.uri.queryParameters['id'],
        ),
      ),
      GoRoute(
        path: RoutePaths.deliveryCompletion,
        name: RouteNames.deliveryCompletion,
        builder: (context, state) => DeliveryCompletionScreen(
          vendorOrderId: state.uri.queryParameters['id'],
        ),
      ),
      GoRoute(
        path: RoutePaths.historyDetail,
        name: RouteNames.historyDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return DeliveryHistoryDetailScreen(historyId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.settlementHistory,
        name: RouteNames.settlementHistory,
        builder: (context, state) => const SettlementHistoryScreen(),
      ),
      GoRoute(
        path: RoutePaths.settlementDetail,
        name: RouteNames.settlementDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return SettlementDetailScreen(settlementId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        builder: (context, state) => const NotificationsCentreScreen(),
      ),
      GoRoute(
        path: RoutePaths.notificationPreferences,
        name: RouteNames.notificationPreferences,
        builder: (context, state) => const NotificationPreferencesScreen(),
      ),
      GoRoute(
        path: RoutePaths.profilePersonalInfo,
        name: RouteNames.profilePersonalInfo,
        builder: (context, state) => const PersonalInformationScreen(),
      ),
      GoRoute(
        path: RoutePaths.profileEdit,
        name: RouteNames.profileEdit,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: RoutePaths.profileVehicle,
        name: RouteNames.profileVehicle,
        builder: (context, state) => const VehicleDetailsScreen(),
      ),
      GoRoute(
        path: RoutePaths.profileBankAccount,
        name: RouteNames.profileBankAccount,
        builder: (context, state) => const BankAccountDetailsScreen(),
      ),
      GoRoute(
        path: RoutePaths.profileSecurity,
        name: RouteNames.profileSecurity,
        builder: (context, state) => const PrivacySecurityScreen(),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (context, state) => const AppSettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.support,
        name: RouteNames.support,
        builder: (context, state) => const SupportHomeScreen(),
      ),
      GoRoute(
        path: RoutePaths.helpCentre,
        name: RouteNames.helpCentre,
        builder: (context, state) => const HelpCentreScreen(),
      ),
      GoRoute(
        path: RoutePaths.createSupportTicket,
        name: RouteNames.createSupportTicket,
        builder: (context, state) => const CreateSupportTicketScreen(),
      ),
      GoRoute(
        path: RoutePaths.supportTicketDetail,
        name: RouteNames.supportTicketDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return SupportTicketDetailScreen(ticketId: id);
        },
      ),
    ],
  );
});
