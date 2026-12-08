import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/network_error_banner.dart';
import '../../../../core/network/connectivity_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/home_providers.dart';
import '../widgets/home_banner_carousel.dart';
import '../widgets/home_category_sections.dart';
import '../widgets/home_cms_sections.dart';
import '../widgets/home_deal_of_the_day_section.dart';
import '../widgets/home_discovery_feed_section.dart';
import '../widgets/home_knowledge_section.dart';
import '../widgets/home_new_launches_and_offers.dart';
import '../widgets/home_product_section.dart';
import '../widgets/home_top_bar.dart';

/// Production mobile-first BUILDORA 60 Home Screen integrating live Customer Website
/// banners, categories, New Launches collections, deals, and product showcases.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(homeProvider.notifier).loadInitial();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 360) {
      unawaited(ref.read(homeProvider.notifier).loadMoreDiscoveryProducts());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(homeProvider.notifier).recoverOnResume());
    }
  }

  void _openSearch([String? query]) {
    if (query != null && query.trim().isNotEmpty) {
      ref.read(homeProvider.notifier).recordSearchTerm(query);
      context.push(
        '${RouteNames.search}?q=${Uri.encodeQueryComponent(query.trim())}',
      );
      return;
    }
    context.push(RouteNames.search);
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(homeProvider);
    final notifier = ref.read(homeProvider.notifier);
    final isOffline = ref.watch(isOfflineProvider);

    return Scaffold(
      key: const Key('home_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.brandOrange500,
          onRefresh: notifier.refreshAll,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Sticky App Bar + Delivery Location
              SliverToBoxAdapter(
                child: HomeTopAppBar(
                  location: homeState.deliveryLocation,
                  unreadNotificationCount: homeState.unreadNotificationCount,
                ),
              ),

              // Search Input + Recent Searches
              SliverToBoxAdapter(
                child: HomeSearchHeader(
                  recentSearches: homeState.recentSearches,
                  onSearchSubmit: (q) => _openSearch(q),
                  onSearchTap: () => _openSearch(),
                ),
              ),

              if (isOffline)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      0,
                    ),
                    child: BuildoraNetworkBanner(
                      onRetry: () {
                        ref.invalidate(connectivityStreamProvider);
                        notifier.refreshAll();
                      },
                    ),
                  ),
                ),

              if (homeState.globalNetworkError != null && !isOffline)
                SliverToBoxAdapter(
                  child: ResponsiveContainer(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      0,
                    ),
                    child: Container(
                      key: const Key('home_global_error_banner'),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.errorBg,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.cloud_off_rounded,
                              color: AppColors.error),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              homeState.globalNetworkError!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          TextButton(
                            onPressed: homeState.isRefreshing
                                ? null
                                : notifier.refreshAll,
                            child: const Text('Retry All'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Main Home Sections inside ResponsiveContainer
              SliverPadding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.lg,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Avoid repeating identical timeout cards when a unified top banner is shown.
                    if (homeState.globalNetworkError == null) ...[
                      // 0. Admin Top Announcement Bar (`ANNOUNCEMENT`)
                      if (homeState.cmsContent.announcements.any(
                        (a) =>
                            !homeState.dismissedAnnouncementIds.contains(a.id),
                      )) ...[
                        ResponsiveContainer(
                          child: HomeAnnouncementBar(
                            announcements: homeState.cmsContent.announcements,
                            dismissedIds: homeState.dismissedAnnouncementIds,
                            onDismiss: notifier.dismissAnnouncement,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 1. Promotional Banner Carousel
                      ResponsiveContainer(
                        child: Consumer(
                          builder: (_, cRef, __) {
                            final shell = cRef.watch(appShellProvider);
                            return HomeBannerCarousel(
                              slice: homeState.banners,
                              onRetry: notifier.retryBanners,
                              etaMinutes: shell.etaMinutes,
                              isServiceable: shell.isServiceable,
                              storeCity: homeState.deliveryLocation.city.isNotEmpty
                                  ? homeState.deliveryLocation.city
                                  : shell.city,
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 2. Quick Category Navigation Strip
                      ResponsiveContainer(
                        child: QuickCategoryStrip(
                            slice: homeState.quickCategories),
                      ),
                      if (homeState.quickCategories.data.isNotEmpty ||
                          homeState.quickCategories.isLoading)
                        const SizedBox(height: AppSpacing.xl),

                      // 3. Deal of the Day (above Explore Categories; hidden with zero blank space if inactive/empty)
                      if (homeState.dealOfTheDayProducts.any(
                        (p) => p.isActiveDealAt(DateTime.now()),
                      )) ...[
                        ResponsiveContainer(
                          child: HomeDealOfTheDaySection(
                            products: homeState.dealOfTheDayProducts,
                            dealEndsAt: homeState.dealOfTheDayEndsAt,
                            onProductTap: context.openProductDetail,
                            onDealExpired: notifier.refreshExpiredDeals,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],

                      // 4. Explore Categories Grid
                      ResponsiveContainer(
                        child: ExploreCategoriesSection(
                          slice: homeState.exploreCategories,
                          onRetry: notifier.retryCategories,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // 5. New Launches Collections (orphaned NEW_LAUNCH CMS highlights omitted)
                      ResponsiveContainer(
                        child: NewLaunchesSection(
                          slice: homeState.newLaunches,
                          selectedIndex: homeState.selectedCollectionIndex,
                          onSelectCollection:
                              notifier.selectNewLaunchCollection,
                          onRetry: notifier.retryNewLaunches,
                          onProductTap: context.openProductDetail,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // 6. Active Promotional Offers
                      ResponsiveContainer(
                        child: PromotionalOffersSection(
                          offersSlice: homeState.dealOffers,
                        ),
                      ),
                      if (homeState.dealOffers.data.isNotEmpty)
                        const SizedBox(height: AppSpacing.xl),

                      // 7. Featured Products & Best Sellers
                      ResponsiveContainer(
                        child: HomeProductSection(
                          title: 'Featured Products',
                          subtitle:
                              'Certified building materials for active jobsites',
                          onViewAll: () =>
                              context.push(RouteNames.productListing),
                          slice: homeState.featuredProducts,
                          onRetry: notifier.retryProducts,
                          onProductTap: context.openProductDetail,
                          hideWhenEmpty: false,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      ResponsiveContainer(
                        child: HomeProductSection(
                          title: 'Best Sellers',
                          subtitle: null,
                          onViewAll: () =>
                              context.push(RouteNames.productListing),
                          slice: homeState.popularProducts,
                          onRetry: notifier.retryProducts,
                          onProductTap: context.openProductDetail,
                          hideWhenEmpty: true,
                        ),
                      ),
                      if (homeState.popularProducts.data.isNotEmpty)
                        const SizedBox(height: AppSpacing.xxl),

                      // 7.5 Knowledge Hub & Construction Tips
                      const ResponsiveContainer(
                        child: HomeKnowledgeSection(),
                      ),

                      // 8. Deals & Site Savings
                      if (homeState.dealProducts.data.isNotEmpty) ...[
                        ResponsiveContainer(
                          child: HomeProductSection(
                            title: 'Deals & Site Savings',
                            subtitle: 'Verified discounted catalogue items',
                            actionLabel: 'See All Deals',
                            onViewAll: () => context.push(RouteNames.deals),
                            slice: homeState.dealProducts,
                            onRetry: notifier.retryDeals,
                            onProductTap: context.openProductDetail,
                            hideWhenEmpty: true,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                    ],
                  ]),
                ),
              ),

              // 8. Continuous Randomized Product Discovery Feed (replaces old footer card)
              if (homeState.globalNetworkError == null &&
                  (homeState.discoveryProducts.isNotEmpty ||
                      homeState.isDiscoveryLoading ||
                      homeState.discoveryError != null)) ...[
                SliverToBoxAdapter(
                  child: ResponsiveContainer(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: HomeDiscoveryFeedHeader(
                        totalCount: homeState.discoveryProducts.length,
                      ),
                    ),
                  ),
                ),
                if (homeState.discoveryProducts.isNotEmpty)
                  HomeDiscoveryFeedSliverGrid(
                    products: homeState.discoveryProducts,
                  ),
                SliverToBoxAdapter(
                  child: ResponsiveContainer(
                    child: HomeDiscoveryFeedFooter(
                      isInitialLoading: homeState.isDiscoveryLoading,
                      isLoadingMore: homeState.isDiscoveryLoadingMore,
                      hasMore: homeState.discoveryHasMore,
                      hasProducts: homeState.discoveryProducts.isNotEmpty,
                      errorMessage: homeState.discoveryError,
                      onRetry: () =>
                          notifier.loadMoreDiscoveryProducts(retry: true),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
