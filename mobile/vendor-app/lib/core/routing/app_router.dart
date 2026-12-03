import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_providers.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/vendor_login_screen.dart';
import '../../features/auth/presentation/screens/vendor_register_screen.dart';
import '../../features/auth/presentation/screens/vendor_status_screens.dart';
import '../../features/dashboard/presentation/screens/vendor_dashboard_screen.dart';
import '../../features/inventory/presentation/screens/vendor_inventory_detail_screen.dart';
import '../../features/inventory/presentation/screens/vendor_inventory_screen.dart';
import '../../features/inventory/presentation/screens/vendor_stock_history_screen.dart';
import '../../features/inventory/presentation/screens/vendor_warehouse_stock_screen.dart';
import '../../features/kyc/presentation/screens/kyc_intro_screen.dart';
import '../../features/kyc/presentation/screens/kyc_wizard_screen.dart';
import '../../features/kyc/presentation/screens/registration_review_screen.dart';
import '../../features/onboarding/domain/onboarding_state.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/products/presentation/screens/vendor_product_detail_screen.dart';
import '../../features/products/presentation/screens/vendor_product_wizard_screen.dart';
import '../../features/products/presentation/screens/vendor_products_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouse_detail_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouse_form_screen.dart';
import '../../features/warehouses/presentation/screens/vendor_warehouses_screen.dart';
import '../../shared/widgets/placeholder_feature_screen.dart';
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
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Vendor Onboarding Checklist',
          routePath: RoutePaths.onboarding,
          plannedPhase: 'Phase 4 · Post-Approval Setup',
        ),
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
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Orders',
          routePath: RoutePaths.orders,
          plannedPhase: 'Phase 9 · Order Management',
        ),
      ),
      GoRoute(
        path: RoutePaths.orderDetail,
        name: RouteNames.orderDetail,
        builder: (_, GoRouterState state) {
          final orderId = state.pathParameters['orderId'] ?? '';
          return PlaceholderFeatureScreen(
            title: 'Order $orderId',
            routePath: state.uri.path,
            plannedPhase: 'Phase 9 · Order Detail',
          );
        },
      ),
      GoRoute(
        path: RoutePaths.pricingOffers,
        name: RouteNames.pricingOffers,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Pricing & Offers',
          routePath: RoutePaths.pricingOffers,
          plannedPhase: 'Phase 6 · Pricing',
        ),
      ),
      GoRoute(
        path: RoutePaths.newLaunches,
        name: RoutePaths.newLaunches,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'New Launches',
          routePath: RoutePaths.newLaunches,
          plannedPhase: 'Phase 6 · New Launches',
        ),
      ),
      GoRoute(
        path: RoutePaths.delivery,
        name: RoutePaths.delivery,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Delivery & Pickup',
          routePath: RoutePaths.delivery,
          plannedPhase: 'Phase 10 · Logistics',
        ),
      ),
      GoRoute(
        path: RoutePaths.returns,
        name: RouteNames.returns,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Returns & Exchanges',
          routePath: RoutePaths.returns,
          plannedPhase: 'Phase 11 · Returns',
        ),
      ),
      GoRoute(
        path: RoutePaths.earnings,
        name: RouteNames.earnings,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Earnings & Settlements',
          routePath: RoutePaths.earnings,
          plannedPhase: 'Phase 11 · Finance & Payouts',
        ),
      ),
      GoRoute(
        path: RoutePaths.invoices,
        name: RouteNames.invoices,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Invoices',
          routePath: RoutePaths.invoices,
          plannedPhase: 'Phase 11 · Finance & Payouts',
        ),
      ),
      GoRoute(
        path: RoutePaths.reports,
        name: RouteNames.reports,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Reports',
          routePath: RoutePaths.reports,
          plannedPhase: 'Phase 12 · Reports',
        ),
      ),
      GoRoute(
        path: RoutePaths.customers,
        name: RouteNames.customers,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Customers',
          routePath: RoutePaths.customers,
          plannedPhase: 'Phase 15 · Customers',
        ),
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Notifications',
          routePath: RoutePaths.notifications,
          plannedPhase: 'Phase 13 · Notifications',
        ),
      ),
      GoRoute(
        path: RoutePaths.businessProfile,
        name: RouteNames.businessProfile,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Business Profile & KYC',
          routePath: RoutePaths.businessProfile,
          plannedPhase: 'Phase 14 · Profile',
        ),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Settings',
          routePath: RoutePaths.settings,
          plannedPhase: 'Phase 14 · Settings',
        ),
      ),
      GoRoute(
        path: RoutePaths.support,
        name: RouteNames.support,
        builder: (_, __) => const PlaceholderFeatureScreen(
          title: 'Support & Help Center',
          routePath: RoutePaths.support,
          plannedPhase: 'Phase 15 · Support',
        ),
      ),
    ],
  );
});
