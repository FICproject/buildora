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
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/otp_verification_screen.dart';
import '../features/auth/presentation/screens/registration_screen.dart';
import '../features/cart/presentation/screens/cart_screen.dart';
import '../features/categories/domain/entities/category_entities.dart';
import '../features/categories/presentation/screens/categories_screen.dart';
import '../features/categories/presentation/screens/category_detail_screen.dart';
import '../features/filters/presentation/providers/filter_providers.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../features/products/presentation/screens/product_details_screen.dart';
import '../features/search/presentation/screens/search_results_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/splash/presentation/screens/splash_screen.dart';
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
        subtitle: 'The requested route (${state.uri.path}) could not be opened.',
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
                builder: (_, __) => const _ModulePlaceholderScreen(
                  title: 'Orders',
                  phaseLabel: 'Phase 12',
                  description: 'Customer order history & Vendor Direct Fulfilment.',
                ),
                routes: [
                  GoRoute(
                    path: ':orderId',
                    builder: (_, state) => _ModulePlaceholderScreen(
                      title: 'Order #${state.pathParameters['orderId']}',
                      phaseLabel: 'Phase 12',
                      description: 'Vendor split details, GST PDF & returns.',
                    ),
                    routes: [
                      GoRoute(
                        path: 'track',
                        builder: (_, state) => _ModulePlaceholderScreen(
                          title: 'Track Order #${state.pathParameters['orderId']}',
                          phaseLabel: 'Phase 12',
                          description: '11-stage live tracker, OTP handover & Socket.IO.',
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
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Deals & Offers',
          phaseLabel: 'Phase 13',
          description: 'Active storefront coupons & promoted items.',
        ),
      ),
      GoRoute(
        path: RouteNames.newLaunches,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'New Launches',
          phaseLabel: 'Phase 13',
          description: 'New launch campaigns & product showcases.',
        ),
        routes: [
          GoRoute(
            path: ':slug',
            builder: (_, state) => _ModulePlaceholderScreen(
              title: 'New Launch: ${state.pathParameters['slug']}',
              phaseLabel: 'Phase 13',
              description: 'Curated promotional collection showcase.',
            ),
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.addresses,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Address Management',
          phaseLabel: 'Phase 9',
          description: 'Saved delivery addresses & serviceability checks.',
        ),
      ),
      GoRoute(
        path: RouteNames.checkout,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Checkout',
          phaseLabel: 'Phase 9',
          description: 'Authoritative checkout validation, delivery speed & Wallet.',
        ),
      ),
      GoRoute(
        path: RouteNames.payment,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Payment',
          phaseLabel: 'Phase 10',
          description: 'Razorpay checkout & backend signature verification.',
        ),
      ),
      GoRoute(
        path: RouteNames.wallet,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Buildora Cash Wallet',
          phaseLabel: 'Phase 11',
          description: 'Wallet balance, Razorpay top-up & ledger.',
        ),
      ),
      GoRoute(
        path: RouteNames.membership,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Membership & Rewards',
          phaseLabel: 'Phase 13',
          description: 'Customer reward points & membership perks.',
        ),
      ),
      GoRoute(
        path: RouteNames.notifications,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Notifications',
          phaseLabel: 'Phase 14',
          description: 'Real-time order, wallet & FCM notifications.',
        ),
      ),
      GoRoute(
        path: RouteNames.support,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Customer Support',
          phaseLabel: 'Phase 14',
          description: 'Support tickets, FAQs & direct hotline.',
        ),
      ),
      GoRoute(
        path: RouteNames.profile,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Customer Profile',
          phaseLabel: 'Phase 15',
          description: 'Personal details, GSTIN & dual-OTP phone update.',
        ),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (_, __) => const _ModulePlaceholderScreen(
          title: 'Settings',
          phaseLabel: 'Phase 15',
          description: 'Notification preferences, legal policies & logout.',
        ),
      ),
    ],
  );

  ref.listen(authFoundationProvider, (_, __) => router.refresh());
  ref.listen(otpVerificationProvider.select((s) => s.isVerifying), (_, __) => router.refresh());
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
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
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
                        message: 'BUILDORA 60 design system & feedback verified.',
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
                      StatusBadge(label: '60 MIN DELIVERY', tone: StatusBadgeTone.info),
                      StatusBadge(label: 'VERIFIED', tone: StatusBadgeTone.success),
                      StatusBadge(label: 'BULK TIERS', tone: StatusBadgeTone.orange),
                      StatusBadge(label: 'PENDING', tone: StatusBadgeTone.warning),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BuildoraTextButton(
                    label: _showShimmerPreview
                        ? 'Hide Shimmer Placeholder Preview'
                        : 'Preview Shimmer Placeholder',
                    onPressed: () {
                      setState(() => _showShimmerPreview = !_showShimmerPreview);
                    },
                  ),
                  if (_showShimmerPreview) const ShimmerBox(height: 18, width: 220),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModulePlaceholderScreen extends StatelessWidget {
  final String title;
  final String phaseLabel;
  final String description;

  const _ModulePlaceholderScreen({
    required this.title,
    required this.phaseLabel,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge(label: phaseLabel, tone: StatusBadgeTone.info),
                const SizedBox(height: AppSpacing.md),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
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
        child: Center(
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
                  if (auth.isAuthenticated)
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
                        await ref.read(authFoundationProvider.notifier).logout();
                        ref.read(authDraftProvider.notifier).resetAll();
                        if (!context.mounted) return;
                        BuildoraFeedback.showSnackbar(
                          context,
                          message: 'Signed out successfully.',
                          tone: BuildoraFeedbackTone.info,
                        );
                        context.go(RouteNames.home);
                      },
                    )
                  else ...[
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
