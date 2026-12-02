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
import '../core/network/connectivity_provider.dart';
import '../features/addresses/domain/entities/address_entities.dart';
import '../features/addresses/presentation/screens/address_form_screen.dart';
import '../features/addresses/presentation/screens/addresses_screen.dart';
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/otp_verification_screen.dart';
import '../features/auth/presentation/screens/registration_screen.dart';
import '../features/cart/presentation/screens/cart_screen.dart';
import '../features/categories/domain/entities/category_entities.dart';
import '../features/categories/presentation/screens/categories_screen.dart';
import '../features/categories/presentation/screens/category_detail_screen.dart';
import '../features/checkout/presentation/screens/checkout_screen.dart';
import '../features/deals/presentation/screens/deals_screen.dart';
import '../features/deals/presentation/screens/offer_detail_screen.dart';
import '../features/filters/presentation/providers/filter_providers.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/membership/presentation/providers/membership_providers.dart';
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
import '../features/orders/presentation/screens/order_details_screen.dart';
import '../features/orders/presentation/screens/orders_screen.dart';
import '../features/payments/presentation/screens/payment_screen.dart';
import '../features/products/presentation/screens/product_details_screen.dart';
import '../features/profile/presentation/screens/change_phone_screen.dart';
import '../features/profile/presentation/screens/customer_profile_screen.dart';
import '../features/profile/presentation/screens/edit_profile_screen.dart';
import '../features/profile/presentation/screens/legal_policy_screen.dart';
import '../features/profile/presentation/screens/settings_screen.dart';
import '../features/search/presentation/screens/search_results_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
import '../features/support/presentation/screens/help_centre_screen.dart';
import '../features/support/presentation/screens/support_home_screen.dart';
import '../features/support/presentation/screens/support_ticket_create_screen.dart';
import '../features/support/presentation/screens/support_ticket_detail_screen.dart';
import '../features/support/presentation/screens/support_tickets_screen.dart';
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

/// Centralized GoRouter configuration covering all BUILDORA 60 Customer Mobile routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final enforceGuards = ref.watch(enforceRouteGuardsProvider);
  final initialLocation = ref.watch(initialLocationProvider);

  final router = GoRouter(
    initialLocation: initialLocation,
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
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.onboarding,
        pageBuilder: (context, state) => BuildoraPageTransitions.smoothFadePage(
          key: state.pageKey,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.login,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          child: LoginScreen(redirectFrom: state.uri.queryParameters['from']),
        ),
      ),
      GoRoute(
        path: RouteNames.otp,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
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
          child: const RegistrationScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShellScaffold(navigationShell: navigationShell),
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
                routes: [
                  GoRoute(
                    path: ':slug',
                    builder: (_, state) => CategoryDetailScreen(
                      slugOrId: state.pathParameters['slug'] ?? '',
                    ),
                  ),
                ],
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
                routes: [
                  GoRoute(
                    path: ':orderId',
                    builder: (_, state) => OrderDetailsScreen(
                      orderIdOrNumber: state.pathParameters['orderId'] ?? '',
                    ),
                    routes: [
                      GoRoute(
                        path: 'track',
                        builder: (_, state) => OrderTrackingScreen(
                          orderIdOrNumber:
                              state.pathParameters['orderId'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.account,
                builder: (_, __) => const _AccountSessionScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.search,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
          child: SearchScreen(initialQuery: state.uri.queryParameters['q']),
        ),
      ),
      GoRoute(
        path: RouteNames.cart,
        pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
          key: state.pageKey,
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
            child: SearchResultsScreen(scope: scope),
          );
        },
        routes: [
          GoRoute(
            path: ':slug',
            pageBuilder: (_, state) => BuildoraPageTransitions.fadeSlidePage(
              key: state.pageKey,
              child: ProductDetailsScreen(
                idOrSlug: state.pathParameters['slug'] ?? '',
              ),
            ),
          ),
        ],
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
            ),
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
        path: RouteNames.settings,
        builder: (_, __) => const SettingsScreen(),
      ),
      GoRoute(
        path: RouteNames.legalPolicy,
        builder: (_, state) => LegalPolicyScreen(
          policyType: state.pathParameters['type'] ?? 'privacy',
        ),
      ),
    ],
  );

  ref.listen(authFoundationProvider, (_, __) => router.refresh());
  ref.listen(otpVerificationProvider.select((s) => s.isVerifying),
      (_, __) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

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

class _AccountSessionScreen extends ConsumerWidget {
  const _AccountSessionScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authFoundationProvider);

    return Scaffold(
      appBar: AppBar(title: const BuildoraLogo()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ResponsiveContainer(
            maxWidth: 480,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: auth.isAuthenticated
                        ? AppColors.brandBlue50
                        : AppColors.surfaceSubtle,
                    child: Icon(
                      auth.isAuthenticated
                          ? Icons.verified_user_rounded
                          : Icons.person_outline_rounded,
                      size: 30,
                      color: auth.isAuthenticated
                          ? AppColors.brandBlue900
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    auth.isAuthenticated
                        ? (auth.displayName?.isNotEmpty == true
                            ? auth.displayName!
                            : 'Verified BUILDORA Customer')
                        : 'Sign In to Your Account',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    auth.isAuthenticated
                        ? 'Your mobile session is active and tokens are encrypted.'
                        : 'Browse freely as a guest or sign in to manage orders, wallet & addresses.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (auth.isAuthenticated) ...[
                    BuildoraOutlinedButton(
                      label: 'Sign Out',
                      leadingIcon: Icons.logout_rounded,
                      onPressed: () async {
                        final confirmed =
                            await BuildoraFeedback.showConfirmDialog(
                          context: context,
                          title: 'Sign Out',
                          message:
                              'Are you sure you want to sign out of BUILDORA 60?',
                          confirmLabel: 'Sign Out',
                          destructive: true,
                        );
                        if (!confirmed || !context.mounted) return;
                        await ref
                            .read(authFoundationProvider.notifier)
                            .logout();
                        ref.read(authDraftProvider.notifier).resetAll();
                        if (!context.mounted) return;
                        BuildoraFeedback.showSnackbar(
                          context,
                          message: 'Signed out successfully.',
                          tone: BuildoraFeedbackTone.info,
                        );
                        context.go(RouteNames.home);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        ActionChip(
                          key: const Key('account_profile_shortcut'),
                          avatar: const Icon(
                            Icons.badge_outlined,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('My Profile'),
                          onPressed: () => context.push(RouteNames.profile),
                        ),
                        ActionChip(
                          key: const Key('account_membership_shortcut'),
                          avatar: const Icon(
                            Icons.workspace_premium_outlined,
                            size: 16,
                            color: AppColors.brandOrange600,
                          ),
                          label: Consumer(
                            builder: (_, cRef, __) {
                              final mem = cRef.watch(membershipStatusProvider);
                              return Text(
                                mem.isActive && mem.planName != null
                                    ? mem.planName!
                                    : 'Membership',
                              );
                            },
                          ),
                          onPressed: () => context.push(RouteNames.membership),
                        ),
                        ActionChip(
                          key: const Key('account_wallet_shortcut'),
                          avatar: const Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('Buildora Cash'),
                          onPressed: () => context.push(RouteNames.wallet),
                        ),
                        ActionChip(
                          key: const Key('account_addresses_shortcut'),
                          avatar: const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('Addresses'),
                          onPressed: () => context.push(RouteNames.addresses),
                        ),
                        ActionChip(
                          key: const Key('account_wishlist_shortcut'),
                          avatar: const Icon(
                            Icons.favorite_border_rounded,
                            size: 16,
                            color: AppColors.brandOrange600,
                          ),
                          label: const Text('Wishlist'),
                          onPressed: () => context.push(RouteNames.wishlist),
                        ),
                        ActionChip(
                          key: const Key('account_deals_shortcut'),
                          avatar: const Icon(
                            Icons.local_offer_outlined,
                            size: 16,
                            color: AppColors.actionGreen,
                          ),
                          label: const Text('Deals'),
                          onPressed: () => context.push(RouteNames.deals),
                        ),
                        ActionChip(
                          key: const Key('account_notifications_shortcut'),
                          avatar: const Icon(
                            Icons.notifications_none_rounded,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('Notifications'),
                          onPressed: () =>
                              context.push(RouteNames.notifications),
                        ),
                        ActionChip(
                          key: const Key('account_notification_prefs_shortcut'),
                          avatar: const Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('Alert Preferences'),
                          onPressed: () =>
                              context.push(RouteNames.notificationPreferences),
                        ),
                        ActionChip(
                          key: const Key('account_support_shortcut'),
                          avatar: const Icon(
                            Icons.support_agent_rounded,
                            size: 16,
                            color: AppColors.brandOrange600,
                          ),
                          label: const Text('Support & Help'),
                          onPressed: () => context.push(RouteNames.support),
                        ),
                        ActionChip(
                          key: const Key('account_settings_shortcut'),
                          avatar: const Icon(
                            Icons.settings_outlined,
                            size: 16,
                            color: AppColors.brandBlue900,
                          ),
                          label: const Text('Settings & Privacy'),
                          onPressed: () => context.push(RouteNames.settings),
                        ),
                      ],
                    ),
                  ] else ...[
                    BuildoraPrimaryButton(
                      label: 'Login with Mobile OTP',
                      leadingIcon: Icons.smartphone_rounded,
                      onPressed: () => context.push(RouteNames.login),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    BuildoraOutlinedButton(
                      label: 'Create Account',
                      onPressed: () => context.push(RouteNames.register),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        ActionChip(
                          key: const Key('guest_support_shortcut'),
                          avatar: const Icon(
                            Icons.support_agent_rounded,
                            size: 16,
                            color: AppColors.brandOrange600,
                          ),
                          label: const Text('Support & FAQs'),
                          onPressed: () => context.push(RouteNames.support),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
