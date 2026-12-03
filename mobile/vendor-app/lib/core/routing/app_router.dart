import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_providers.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/vendor_login_screen.dart';
import '../../features/auth/presentation/screens/vendor_register_screen.dart';
import '../../features/auth/presentation/screens/vendor_status_screens.dart';
import '../../features/commerce/presentation/screens/vendor_customers_screen.dart';
import '../../features/commerce/presentation/screens/vendor_invoices_screen.dart';
import '../../features/commerce/presentation/screens/vendor_new_launches_screen.dart';
import '../../features/commerce/presentation/screens/vendor_pricing_offers_screen.dart';
import '../../features/commerce/presentation/screens/vendor_returns_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_dashboard_screen.dart';
import '../../features/earnings/presentation/screens/vendor_earnings_screen.dart';
import '../../features/earnings/presentation/screens/vendor_settlement_detail_screen.dart';
import '../../features/inventory/presentation/screens/vendor_inventory_detail_screen.dart';
import '../../features/inventory/presentation/screens/vendor_inventory_screen.dart';
import '../../features/inventory/presentation/screens/vendor_stock_history_screen.dart';
import '../../features/inventory/presentation/screens/vendor_warehouse_stock_screen.dart';
import '../../features/kyc/presentation/screens/kyc_intro_screen.dart';
import '../../features/kyc/presentation/screens/kyc_wizard_screen.dart';
import '../../features/kyc/presentation/screens/registration_review_screen.dart';
import '../../features/notifications/presentation/screens/vendor_notification_detail_screen.dart';
import '../../features/notifications/presentation/screens/vendor_notification_preferences_screen.dart';
import '../../features/notifications/presentation/screens/vendor_notifications_screen.dart';
import '../../features/onboarding/domain/onboarding_state.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/orders/presentation/screens/vendor_fulfilment_screen.dart';
import '../../features/orders/presentation/screens/vendor_order_detail_screen.dart';
import '../../features/orders/presentation/screens/vendor_order_preparation_screen.dart';
import '../../features/orders/presentation/screens/vendor_orders_screen.dart';
import '../../features/products/presentation/screens/vendor_product_detail_screen.dart';
import '../../features/products/presentation/screens/vendor_product_wizard_screen.dart';
import '../../features/products/presentation/screens/vendor_products_screen.dart';
import '../../features/profile/presentation/screens/vendor_kyc_documents_screen.dart';
import '../../features/profile/presentation/screens/vendor_profile_edit_screen.dart';
import '../../features/profile/presentation/screens/vendor_profile_hub_screen.dart';
import '../../features/reports/presentation/screens/vendor_reports_screen.dart';
import '../../features/settings/presentation/screens/vendor_security_settings_screen.dart';
import '../../features/settings/presentation/screens/vendor_settings_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/support/presentation/screens/vendor_create_ticket_screen.dart';
import '../../features/support/presentation/screens/vendor_help_faqs_screen.dart';
import '../../features/support/presentation/screens/vendor_support_centre_screen.dart';
import '../../features/support/presentation/screens/vendor_ticket_detail_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouse_detail_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouse_form_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouses_screen.dart';
import '../../shared/widgets/route_error_screen.dart';
import '../auth/auth_state.dart';
import '../startup/startup_state.dart';
import 'route_guards.dart';
import 'route_names.dart';

/// Notifies [GoRouter] when startup, onboarding, or auth session state updates.
class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(Ref ref) {
    ref.listen<StartupState>(
      startupProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<OnboardingState>(
      onboardingProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<AuthState>(
      authSessionProvider,
      (_, __) => notifyListeners(),
    );
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    debugLogDiagnostics: false,
    refreshListenable: refreshNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final startupState = ref.read(startupProvider);
      final onboardingState = ref.read(onboardingProvider);
      final authState = ref.read(authSessionProvider);
      return RouteGuards.resolveRedirect(
        startupState: startupState,
        authState: authState,
        onboardingCompleted: onboardingState.isCompleted,
        location: state.uri.path,
      );
    },
    errorBuilder: (BuildContext context, GoRouterState state) {
      return RouteErrorScreen(location: state.uri.toString());
    },
    routes: <RouteBase>[
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePaths.welcomeOnboarding,
        name: RouteNames.welcomeOnboarding,
        builder: (_, __) => const VendorIntroOnboardingScreen(),
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (_, __) => const VendorLoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        builder: (_, __) => const VendorRegisterScreen(),
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        builder: (_, GoRouterState state) => ForgotPasswordScreen(
          initialIdentifier: state.uri.queryParameters['identifier'],
        ),
      ),
      GoRoute(
        path: RoutePaths.kycIntro,
        name: RouteNames.kycIntro,
        builder: (_, __) => const KycIntroScreen(),
      ),
      GoRoute(
        path: RoutePaths.kycWizard,
        name: RouteNames.kycWizard,
        builder: (_, GoRouterState state) => KycWizardScreen(
          initialStep: int.tryParse(state.uri.queryParameters['step'] ?? ''),
          returnTo: state.uri.queryParameters['returnTo'],
        ),
      ),
      GoRoute(
        path: RoutePaths.registrationReview,
        name: RouteNames.registrationReview,
        builder: (_, __) => const RegistrationReviewScreen(),
      ),
      GoRoute(
        path: RoutePaths.applicationStatus,
        name: RouteNames.applicationStatus,
        builder: (_, __) => const ApplicationStatusScreen(),
      ),
      GoRoute(
        path: RoutePaths.rejectionDetails,
        name: RouteNames.rejectionDetails,
        builder: (_, __) => const RejectionDetailsScreen(),
      ),
      GoRoute(
        path: RoutePaths.accountRestricted,
        name: RouteNames.accountRestricted,
        builder: (_, __) => const AccountRestrictedScreen(),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        name: RouteNames.onboarding,
        builder: (_, __) => const VendorProfileHubScreen(),
      ),
      GoRoute(
        path: RoutePaths.dashboard,
        name: RouteNames.dashboard,
        builder: (_, __) => const VendorDashboardScreen(),
      ),
      GoRoute(
        path: RoutePaths.products,
        name: RouteNames.products,
        builder: (_, GoRouterState state) {
          final qp = state.uri.queryParameters;
          return VendorProductsScreen(
            initialStatusParam: qp['status'],
            initialSearchParam: qp['search'] ?? qp['brand'],
            initialCategoryParam: qp['category'],
            openCreateOnMount: qp['action'] == 'new',
          );
        },
      ),
      GoRoute(
        path: RoutePaths.productCreate,
        name: RouteNames.productCreate,
        builder: (_, __) => const VendorProductWizardScreen(),
      ),
      GoRoute(
        path: RoutePaths.productDetail,
        name: RouteNames.productDetail,
        builder: (_, GoRouterState state) {
          final productId = state.pathParameters['productId'] ?? '';
          return VendorProductDetailScreen(productId: productId);
        },
      ),
      GoRoute(
        path: RoutePaths.productEdit,
        name: RouteNames.productEdit,
        builder: (_, GoRouterState state) {
          final productId = state.pathParameters['productId'] ?? '';
          return VendorProductWizardScreen(productId: productId);
        },
      ),
      GoRoute(
        path: RoutePaths.inventory,
        name: RouteNames.inventory,
        builder: (_, GoRouterState state) {
          final qp = state.uri.queryParameters;
          return VendorInventoryScreen(
            initialStatusParam: qp['status'],
            initialWarehouseIdParam: qp['warehouseId'],
            initialSearchParam: qp['search'],
          );
        },
      ),
      GoRoute(
        path: RoutePaths.inventoryWarehouses,
        name: RouteNames.inventoryWarehouses,
        builder: (_, __) => const VendorWarehouseStockScreen(),
      ),
      GoRoute(
        path: RoutePaths.inventoryMovements,
        name: RouteNames.inventoryMovements,
        builder: (_, GoRouterState state) => VendorStockHistoryScreen(
          productId: state.uri.queryParameters['productId'],
        ),
      ),
      GoRoute(
        path: RoutePaths.inventoryDetail,
        name: RouteNames.inventoryDetail,
        builder: (_, GoRouterState state) {
          final productId = state.pathParameters['productId'] ?? '';
          return VendorInventoryDetailScreen(productId: productId);
        },
      ),
      GoRoute(
        path: RoutePaths.warehouses,
        name: RouteNames.warehouses,
        builder: (_, GoRouterState state) {
          final qp = state.uri.queryParameters;
          return VendorWarehousesScreen(
            initialStatusParam: qp['status'],
            initialSearchParam: qp['search'],
          );
        },
      ),
      GoRoute(
        path: RoutePaths.warehouseCreate,
        name: RouteNames.warehouseCreate,
        builder: (_, __) => const VendorWarehouseFormScreen(),
      ),
      GoRoute(
        path: RoutePaths.warehouseDetail,
        name: RouteNames.warehouseDetail,
        builder: (_, GoRouterState state) {
          final whId = state.pathParameters['warehouseId'] ?? '';
          return VendorWarehouseDetailScreen(warehouseId: whId);
        },
      ),
      GoRoute(
        path: RoutePaths.warehouseEdit,
        name: RouteNames.warehouseEdit,
        builder: (_, GoRouterState state) {
          final whId = state.pathParameters['warehouseId'] ?? '';
          return VendorWarehouseFormScreen(warehouseId: whId);
        },
      ),
      GoRoute(
        path: RoutePaths.orders,
        name: RouteNames.orders,
        builder: (_, GoRouterState state) {
          final qp = state.uri.queryParameters;
          return VendorOrdersScreen(
            initialStatusParam: qp['status'],
            initialSearchParam: qp['search'],
          );
        },
      ),
      GoRoute(
        path: RoutePaths.orderDetail,
        name: RouteNames.orderDetail,
        builder: (_, GoRouterState state) {
          final orderId = state.pathParameters['orderId'] ?? '';
          return VendorOrderDetailScreen(orderId: orderId);
        },
      ),
      GoRoute(
        path: RoutePaths.orderPrepare,
        name: RouteNames.orderPrepare,
        builder: (_, GoRouterState state) {
          final orderId = state.pathParameters['orderId'] ?? '';
          return VendorOrderPreparationScreen(orderId: orderId);
        },
      ),
      GoRoute(
        path: RoutePaths.pricingOffers,
        name: RouteNames.pricingOffers,
        builder: (_, __) => const VendorPricingOffersScreen(),
      ),
      GoRoute(
        path: RoutePaths.newLaunches,
        name: RoutePaths.newLaunches,
        builder: (_, __) => const VendorNewLaunchesScreen(),
      ),
      GoRoute(
        path: RoutePaths.delivery,
        name: RouteNames.delivery,
        builder: (_, GoRouterState state) => VendorFulfilmentScreen(
          initialStatusParam: state.uri.queryParameters['status'],
        ),
      ),
      GoRoute(
        path: RoutePaths.returns,
        name: RouteNames.returns,
        builder: (_, __) => const VendorReturnsScreen(),
      ),
      GoRoute(
        path: RoutePaths.earnings,
        name: RouteNames.earnings,
        builder: (_, __) => const VendorEarningsScreen(),
      ),
      GoRoute(
        path: RoutePaths.settlementDetail,
        name: RouteNames.settlementDetail,
        builder: (_, GoRouterState state) {
          final id = state.pathParameters['settlementId'] ?? '';
          return VendorSettlementDetailScreen(settlementId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.invoices,
        name: RouteNames.invoices,
        builder: (_, __) => const VendorInvoicesScreen(),
      ),
      GoRoute(
        path: RoutePaths.reports,
        name: RouteNames.reports,
        builder: (_, GoRouterState state) => VendorReportsScreen(
          initialTabParam: state.uri.queryParameters['tab'],
        ),
      ),
      GoRoute(
        path: RoutePaths.customers,
        name: RouteNames.customers,
        builder: (_, __) => const VendorCustomersScreen(),
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        builder: (_, __) => const VendorNotificationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.notificationPreferences,
        name: RouteNames.notificationPreferences,
        builder: (_, __) => const VendorNotificationPreferencesScreen(),
      ),
      GoRoute(
        path: RoutePaths.notificationDetail,
        name: RouteNames.notificationDetail,
        builder: (_, GoRouterState state) {
          final id = state.pathParameters['notificationId'] ?? '';
          return VendorNotificationDetailScreen(notificationId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.businessProfile,
        name: RouteNames.businessProfile,
        builder: (_, __) => const VendorProfileHubScreen(),
      ),
      GoRoute(
        path: RoutePaths.businessProfileEdit,
        name: RouteNames.businessProfileEdit,
        builder: (_, __) => const VendorProfileEditScreen(),
      ),
      GoRoute(
        path: RoutePaths.businessProfileKyc,
        name: RouteNames.businessProfileKyc,
        builder: (_, __) => const VendorKycDocumentsScreen(),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (_, __) => const VendorSettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.securitySettings,
        name: RouteNames.securitySettings,
        builder: (_, __) => const VendorSecuritySettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.support,
        name: RouteNames.support,
        builder: (_, __) => const VendorSupportCentreScreen(),
      ),
      GoRoute(
        path: RoutePaths.supportFaqs,
        name: RouteNames.supportFaqs,
        builder: (_, __) => const VendorHelpFaqsScreen(),
      ),
      GoRoute(
        path: RoutePaths.supportCreateTicket,
        name: RouteNames.supportCreateTicket,
        builder: (_, __) => const VendorCreateTicketScreen(),
      ),
      GoRoute(
        path: RoutePaths.supportTicketDetail,
        name: RouteNames.supportTicketDetail,
        builder: (_, GoRouterState state) {
          final ticketId = state.pathParameters['ticketId'] ?? '';
          return VendorTicketDetailScreen(ticketId: ticketId);
        },
      ),
    ],
  );
});
