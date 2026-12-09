import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../common/widgets/app_buttons.dart';
import '../common/widgets/app_feedback.dart';
import '../common/widgets/app_text_field.dart';
import '../common/widgets/buildora_logo.dart';
import '../common/widgets/empty_error_states.dart';
import '../common/widgets/main_shell_scaffold.dart';
import '../common/widgets/network_error_banner.dart';
import '../common/widgets/search_field.dart';
import '../common/widgets/section_header.dart';
import '../common/widgets/shimmer_loading.dart';
import '../common/widgets/status_badge.dart';
import '../core/animations/app_animations.dart';
import '../core/auth/auth_foundation_notifier.dart';
import '../core/auth/auth_state.dart';
import '../core/logging/app_logger.dart';
import '../core/network/connectivity_provider.dart';
import '../features/account/presentation/screens/customer_account_dashboard_screen.dart';
import '../features/account/presentation/screens/customer_account_overview_screen.dart';
import '../features/addresses/domain/entities/address_entities.dart';
import '../features/addresses/presentation/screens/address_form_screen.dart';
import '../features/addresses/presentation/screens/addresses_screen.dart';
import '../features/addresses/presentation/screens/serviceability_zones_screen.dart';
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/otp_verification_screen.dart';
import '../features/auth/presentation/screens/registration_screen.dart';
import '../features/brands/presentation/screens/brands_screen.dart';
import '../features/cart/presentation/screens/cart_screen.dart';
import '../features/categories/domain/entities/category_entities.dart';
import '../features/categories/presentation/screens/categories_screen.dart';
import '../features/categories/presentation/screens/category_detail_screen.dart';
import '../features/checkout/presentation/screens/checkout_screen.dart';
import '../features/compare/presentation/screens/compare_screen.dart';
import '../features/deals/presentation/screens/deals_screen.dart';
import '../features/deals/presentation/screens/offer_detail_screen.dart';
import '../features/filters/presentation/providers/filter_providers.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/membership/presentation/screens/membership_benefits_screen.dart';
import '../features/membership/presentation/screens/membership_history_screen.dart';
import '../features/membership/presentation/screens/membership_plans_comparison_screen.dart';
import '../features/membership/presentation/screens/membership_screen.dart';
import '../features/membership/presentation/screens/membership_transaction_detail_screen.dart';
import '../features/new_launches/presentation/screens/new_launch_collection_screen.dart';
import '../features/new_launches/presentation/screens/new_launches_screen.dart';
import '../features/notifications/presentation/screens/notification_preferences_screen.dart';
import '../features/notifications/presentation/screens/notifications_screen.dart';
import '../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../features/order_materials/presentation/screens/order_materials_screen.dart';
import '../features/orders/presentation/screens/order_details_screen.dart';
import '../features/orders/presentation/screens/orders_screen.dart';
import '../features/payments/presentation/screens/payment_screen.dart';
import '../features/products/presentation/screens/product_details_screen.dart';
import '../features/projects/presentation/screens/projects_screen.dart';
import '../features/profile/presentation/screens/change_phone_screen.dart';
import '../features/profile/presentation/screens/customer_profile_screen.dart';
import '../features/profile/presentation/screens/edit_profile_screen.dart';
import '../features/profile/presentation/screens/legal_policy_screen.dart';
import '../features/profile/presentation/screens/settings_screen.dart';
import '../features/search/presentation/screens/search_results_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
import '../features/support/presentation/screens/about_screen.dart';
import '../features/support/presentation/screens/help_centre_screen.dart';
import '../features/support/presentation/screens/support_home_screen.dart';
import '../features/support/presentation/screens/support_ticket_create_screen.dart';
import '../features/support/presentation/screens/support_ticket_detail_screen.dart';
import '../features/support/presentation/screens/support_tickets_screen.dart';
import '../features/tools/presentation/screens/home_construction_calculator_screen.dart';
import '../features/tools/presentation/screens/material_estimator_screen.dart';
import '../features/tracking/presentation/screens/order_tracking_screen.dart';
import '../features/wallet/presentation/screens/wallet_screen.dart';
import '../features/wallet/presentation/screens/wallet_topup_screen.dart';
import '../features/wallet/presentation/screens/wallet_transaction_detail_screen.dart';
import '../features/wallet/presentation/screens/wallet_transactions_screen.dart';
import '../features/wishlist/presentation/screens/wishlist_screen.dart';
import '../providers/core_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_spacing.dart';
import 'route_guards.dart';
import 'route_names.dart';

/// Controls whether route guards block protected routes (enabled by default; can be bypassed in widget layout tests if desired).
final enforceRouteGuardsProvider = Provider<bool>((ref) => true);

/// Initial route launched on app startup (`RouteNames.splash`). Overridable in isolated widget tests.
final initialLocationProvider = Provider<String>((ref) => RouteNames.splash);

class _RouterAuthRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// Centralized GoRouter configuration covering all BUILDORA 60 Customer Mobile routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final enforceGuards = ref.watch(enforceRouteGuardsProvider);
  final initialLocation = ref.watch(initialLocationProvider);
  final authRefreshNotifier = _RouterAuthRefreshNotifier();
  ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
    if (prev?.status != next.status || prev?.customerId != next.customerId) {
      authRefreshNotifier.notify();
    }
  });
  ref.onDispose(authRefreshNotifier.dispose);

  final router = GoRouter(
    initialLocation: initialLocation,
    refreshListenable: authRefreshNotifier,
    observers: [_BuildoraRouteObserver()],
    redirect: (context, state) {
      final otpState = ref.read(otpVerificationProvider);
      return AppRouteGuards.handleRedirect(
        authState: ref.read(authFoundationProvider),
        routerState: state,
        enforceAuth: enforceGuards,
        isOtpVerificationInProgress: otpState.isVerifying,
        holdOtpSuccessScreen: otpState.isVerified,
      );
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const BuildoraLogo()),
      body: BuildoraEmptyState(
        icon: Icons.explore_off_outlined,
        title: 'Page Not Found',
        subtitle:
            'The requested route (${state.uri.path}) could not be opened.',
        actionLabel: 'Back to Home',
        onAction: () => context.go(RouteNames.home),
      ),
    ),
    routes: [
      GoRoute(
        path: RouteNames.splash,
        pageBuilder: (context, state) => BuildoraPageTransitions.smoothFadePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.onboarding,
        pageBuilder: (context, state) => BuildoraPageTransitions.smoothFadePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.login,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: LoginScreen(redirectFrom: state.uri.queryParameters['from']),
        ),
      ),
      GoRoute(
        path: RouteNames.otp,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: const OtpVerificationScreen(),
        ),
      ),
      GoRoute(
        path: '/verify-otp',
        redirect: (_, __) => RouteNames.otp,
      ),
      GoRoute(
        path: '/home',
        redirect: (_, __) => RouteNames.home,
      ),
      GoRoute(
        path: RouteNames.register,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: const RegistrationScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, navigationShell) => NoTransitionPage<void>(
          key: state.pageKey,
          child: MainShellScaffold(navigationShell: navigationShell),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.home,
                builder: (_, __) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.categories,
                builder: (_, __) => const CategoriesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.wishlist,
                builder: (_, __) => const WishlistScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.orders,
                builder: (_, __) => const OrdersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.account,
                builder: (_, __) => const CustomerAccountDashboardScreen(),
              ),
            ],
          ),
        ],
      ),
      // Keep category split-pane and order detail subroutes top-level outside
      // StatefulShellRoute so pushing them from Home/Search/Account/Orders
      // never clones StatefulShellRoute with duplicate _ShellRoutePageKey.
      GoRoute(
        path: RouteNames.categoryProducts,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: CategoryDetailScreen(
            slugOrId: state.pathParameters['slug'] ?? '',
          ),
        ),
        routes: [
          GoRoute(
            path: ':childSlug',
            pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
              key: state.pageKey,
              name: state.uri.toString(),
              child: CategoryDetailScreen(
                slugOrId: state.pathParameters['slug'] ?? '',
                initialChildSlugOrId: state.pathParameters['childSlug'],
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.orderDetails,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: OrderDetailsScreen(
            orderIdOrNumber: state.pathParameters['orderId'] ?? '',
          ),
        ),
        routes: [
          GoRoute(
            path: 'track',
            pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
              key: state.pageKey,
              name: state.uri.toString(),
              child: OrderTrackingScreen(
                orderIdOrNumber: state.pathParameters['orderId'] ?? '',
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.search,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: SearchScreen(initialQuery: state.uri.queryParameters['q']),
        ),
      ),
      GoRoute(
        path: RouteNames.cart,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          name: state.uri.toString(),
          child: const CartScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.productListing,
        pageBuilder: (_, state) {
          final listingContext = CategoryListingContext.resolveFromRoute(
            uri: state.uri,
            extra: state.extra,
          );
          final qp = state.uri.queryParameters;
          final scope = listingContext != null
              ? CatalogScopeKey(
                  mainCategorySlug:
                      listingContext.level == CategoryHierarchyLevel.main
                          ? (listingContext.mainCategorySlug ??
                              listingContext.categorySlug)
                          : listingContext.mainCategorySlug,
                  categorySlug:
                      listingContext.level == CategoryHierarchyLevel.main
                          ? null
                          : listingContext.categorySlug,
                  productTypeSlug: listingContext.productTypeSlug,
                  initialBrand: qp['brand'],
                  searchQuery: qp['search'],
                  displayTitle: listingContext.categoryName,
                )
              : CatalogScopeKey(
                  mainCategorySlug: qp['mainCategory'],
                  categorySlug: qp['category'],
                  productTypeSlug: qp['productType'] ?? qp['subcategory'],
                  initialBrand: qp['brand'],
                  searchQuery: qp['search'],
                  newLaunchOnly: qp['newLaunch'] == 'true',
                  displayTitle: qp['name'],
                );

          return BuildoraPageTransitions.fadeSlidePage(
            key: state.pageKey,
            name: state.uri.toString(),
            child: SearchResultsScreen(scope: scope),
          );
        },
        routes: [
          GoRoute(
            path: ':slug',
            pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
              key: state.pageKey,
              name: state.uri.toString(),
              child: ProductDetailsScreen(
                idOrSlug: state.pathParameters['slug'] ?? '',
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.compare,
        builder: (_, __) => const CompareScreen(),
      ),
      GoRoute(
        path: RouteNames.brands,
        builder: (_, __) => const BrandsScreen(),
        routes: [
          GoRoute(
            path: ':slug',
            builder: (_, state) => BrandsScreen(
              brandSlug: state.pathParameters['slug'],
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.orderMaterials,
        builder: (_, __) => const OrderMaterialsScreen(),
        routes: [
          GoRoute(
            path: ':mainSlug',
            builder: (_, state) => OrderMaterialsScreen(
              mainSlug: state.pathParameters['mainSlug'],
            ),
            routes: [
              GoRoute(
                path: ':childSlug',
                builder: (_, state) => OrderMaterialsScreen(
                  mainSlug: state.pathParameters['mainSlug'],
                  childSlug: state.pathParameters['childSlug'],
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.serviceability,
        builder: (_, __) => const ServiceabilityZonesScreen(),
      ),
      GoRoute(
        path: RouteNames.offers,
        redirect: (_, __) => RouteNames.deals,
      ),
      GoRoute(
        path: RouteNames.deals,
        builder: (_, __) => const DealsScreen(),
        routes: [
          GoRoute(
            path: ':idOrCode',
            builder: (_, state) => OfferDetailScreen(
              idOrCode: state.pathParameters['idOrCode'] ?? '',
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.newLaunches,
        builder: (_, __) => const NewLaunchesScreen(),
        routes: [
          GoRoute(
            path: ':slug',
            builder: (_, state) => NewLaunchCollectionScreen(
              slug: state.pathParameters['slug'] ?? '',
              initialChildSlug: state.uri.queryParameters['child'],
            ),
            routes: [
              GoRoute(
                path: ':childSlug',
                builder: (_, state) => NewLaunchCollectionScreen(
                  slug: state.pathParameters['slug'] ?? '',
                  initialChildSlug: state.pathParameters['childSlug'],
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.addresses,
        builder: (_, state) => AddressesScreen(
          selectionMode: state.uri.queryParameters['select'] == '1',
        ),
        routes: [
          GoRoute(
            path: 'new',
            builder: (_, __) => const AddressFormScreen(),
          ),
          GoRoute(
            path: 'edit/:id',
            builder: (_, state) => AddressFormScreen(
              addressId: state.pathParameters['id'],
              editingAddress: state.extra is CustomerAddress
                  ? state.extra as CustomerAddress
                  : null,
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.checkout,
        builder: (_, __) => const CheckoutScreen(),
      ),
      GoRoute(
        path: RouteNames.payment,
        builder: (_, state) => PaymentScreen(
          orderId: state.uri.queryParameters['orderId'],
        ),
      ),
      GoRoute(
        path: RouteNames.wallet,
        builder: (_, __) => const WalletScreen(),
        routes: [
          GoRoute(
            path: 'topup',
            builder: (_, __) => const WalletTopUpScreen(),
          ),
          GoRoute(
            path: 'transactions',
            builder: (_, __) => const WalletTransactionsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => WalletTransactionDetailScreen(
                  transactionId: state.pathParameters['id'] ?? '',
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.membership,
        builder: (_, __) => const MembershipScreen(),
        routes: [
          GoRoute(
            path: 'plans',
            builder: (_, __) => const MembershipPlansComparisonScreen(),
          ),
          GoRoute(
            path: 'benefits',
            builder: (_, __) => const MembershipBenefitsScreen(),
          ),
          GoRoute(
            path: 'history',
            builder: (_, __) => const MembershipHistoryScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => MembershipTransactionDetailScreen(
                  transactionId: state.pathParameters['id'] ?? '',
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.notifications,
        builder: (_, __) => const NotificationsScreen(),
        routes: [
          GoRoute(
            path: 'preferences',
            builder: (_, __) => const NotificationPreferencesScreen(),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.profile,
        builder: (_, __) => const CustomerProfileScreen(),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, __) => const EditProfileScreen(),
          ),
          GoRoute(
            path: 'change-phone',
            builder: (_, __) => const ChangePhoneScreen(),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.support,
        builder: (_, __) => const SupportHomeScreen(),
        routes: [
          GoRoute(
            path: 'tickets',
            builder: (_, __) => const SupportTicketsScreen(),
            routes: [
              GoRoute(
                path: ':ticketId',
                builder: (_, state) => SupportTicketDetailScreen(
                  ticketIdOrNumber: state.pathParameters['ticketId'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'new',
            builder: (_, state) => SupportTicketCreateScreen(
              initialOrderId: state.uri.queryParameters['orderId'],
              initialProductId: state.uri.queryParameters['productId'],
              initialCategory: state.uri.queryParameters['category'],
              initialPaymentId: state.uri.queryParameters['paymentId'],
              initialMembershipTxId:
                  state.uri.queryParameters['membershipTransactionId'],
            ),
          ),
          GoRoute(
            path: 'help',
            builder: (_, __) => const HelpCentreScreen(),
          ),
          GoRoute(
            path: 'faqs',
            builder: (_, __) => const HelpCentreScreen(),
          ),
          GoRoute(
            path: 'guides',
            builder: (_, __) => const KnowledgeHubScreen(),
            routes: [
              GoRoute(
                path: ':slug',
                builder: (_, state) => KnowledgeHubScreen(
                  articleSlug: state.pathParameters['slug'],
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.accountOverview,
        builder: (_, __) => const CustomerAccountOverviewScreen(),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (_, __) => const SettingsScreen(),
      ),
      GoRoute(
        path: RouteNames.about,
        builder: (_, __) => const AboutScreen(),
      ),
      GoRoute(
        path: RouteNames.projects,
        builder: (_, __) => const ProjectsScreen(),
      ),
      GoRoute(
        path: RouteNames.accountProjects,
        redirect: (_, __) => RouteNames.projects,
      ),
      GoRoute(
        path: RouteNames.materialEstimator,
        builder: (_, __) => const MaterialEstimatorScreen(),
      ),
      GoRoute(
        path: RouteNames.homeConstructionCalculator,
        builder: (_, __) => const HomeConstructionCalculatorScreen(),
      ),
      GoRoute(
        path: RouteNames.legalPolicy,
        builder: (_, state) => LegalPolicyScreen(
          policyType: state.pathParameters['type'] ?? 'privacy',
        ),
      ),
    ],
  );

  ref.listen<AuthFoundationState>(
    authFoundationProvider,
    (prev, next) {
      if (prev?.status != next.status ||
          prev?.isAuthenticated != next.isAuthenticated) {
        router.refresh();
      }
    },
  );
  ref.listen<bool>(
    otpVerificationProvider.select((s) => s.isVerifying),
    (prev, next) {
      if (prev != next) {
        router.refresh();
      }
    },
  );
  ref.onDispose(router.dispose);
  return router;
});

class _BuildoraRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLogger.debug(
      'Router',
      'push ${previousRoute?.settings.name ?? '-'} -> ${route.settings.name ?? route.runtimeType}',
    );
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLogger.debug(
      'Router',
      'pop ${route.settings.name ?? route.runtimeType} -> ${previousRoute?.settings.name ?? '-'}',
    );
  }
}

/// Initial Phase 1 Foundation Verification Screen validating branding, theme,
/// environment config, API config, responsive layout, and reusable UI components.
class PhaseOneFoundationScreen extends ConsumerStatefulWidget {
  const PhaseOneFoundationScreen({super.key});

  @override
  ConsumerState<PhaseOneFoundationScreen> createState() =>
      _PhaseOneFoundationScreenState();
}

class _PhaseOneFoundationScreenState
    extends ConsumerState<PhaseOneFoundationScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _pincodeController = TextEditingController();
  bool _showShimmerPreview = false;

  @override
  void dispose() {
    _searchController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final shell = ref.watch(appShellProvider);
    final isOffline = ref.watch(isOfflineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const BuildoraLogo(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: StatusBadge(
              label: '${shell.pincode} • 60m',
              tone: StatusBadgeTone.info,
              icon: Icons.location_on_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: ResponsiveContainer(
            child: BuildoraFadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isOffline) ...[
                    BuildoraNetworkBanner(
                      onRetry: () => ref.invalidate(connectivityStreamProvider),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Environment & Bootstrap Hero Card
                  BuildoraSlideIn(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.brandBlue900,
                            AppColors.brandBlue700,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: AppRadius.xlAll,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusBadge(
                            label: 'ENV: ${config.env.label.toUpperCase()}',
                            tone: StatusBadgeTone.orange,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'BUILDORA 60 Customer App',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(color: Colors.white),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'API: ${config.apiBaseUrl}\nTenant: ${config.tenantId} • Firebase Configured: ${config.firebaseConfigured ? 'Yes' : 'Optional/Deferred'}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Search & Inputs Preview
                  BuildoraSectionHeader(
                    title: 'Design System & Components',
                    subtitle: 'Phase 1 verified reusable UI kit',
                    actionLabel: 'Categories',
                    onActionTap: () => context.go(RouteNames.categories),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraSearchField(
                    controller: _searchController,
                    hintText: 'Search field component...',
                    onSubmitted: (_) {},
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextField(
                    label: 'Delivery Pincode Validator Preview',
                    hint: 'Enter 6-digit pincode (e.g. 560072)',
                    controller: _pincodeController,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Action Buttons Row
                  BuildoraPrimaryButton(
                    label: 'Primary Button (Show Snackbar)',
                    onPressed: () {
                      BuildoraFeedback.showSnackbar(
                        context,
                        message:
                            'BUILDORA 60 design system & feedback verified.',
                        tone: BuildoraFeedbackTone.success,
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: BuildoraSecondaryButton(
                          label: 'Bottom Sheet',
                          onPressed: () {
                            BuildoraFeedback.showBottomSheet<void>(
                              context: context,
                              title: 'Phase 1 Architecture',
                              child: Text(
                                'Dio + Riverpod + GoRouter + SecureStorage + Material 3 foundation ready.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: BuildoraOutlinedButton(
                          label: 'Confirm Dialog',
                          onPressed: () {
                            BuildoraFeedback.showConfirmDialog(
                              context: context,
                              title: 'Architecture Check',
                              message:
                                  'All core services initialized without blocking startup.',
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Center(
                    child: BuildoraTextButton(
                      label: 'Test Unknown Route Handler ->',
                      onPressed: () => context.go('/unknown-phase1-check'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Status Badges & Shimmer Row
                  const Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      StatusBadge(
                          label: '60 MIN DELIVERY', tone: StatusBadgeTone.info),
                      StatusBadge(
                          label: 'VERIFIED', tone: StatusBadgeTone.success),
                      StatusBadge(
                          label: 'BULK TIERS', tone: StatusBadgeTone.orange),
                      StatusBadge(
                          label: 'PENDING', tone: StatusBadgeTone.warning),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextButton(
                    label: _showShimmerPreview
                        ? 'Hide Shimmer Placeholder Preview'
                        : 'Preview Shimmer Placeholder',
                    onPressed: () {
                      setState(
                          () => _showShimmerPreview = !_showShimmerPreview);
                    },
                  ),
                  if (_showShimmerPreview)
                    const ShimmerBox(height: 18, width: 220),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
