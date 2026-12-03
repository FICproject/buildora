import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/network_error_banner.dart';
import '../../../../core/network/connectivity_provider.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../providers/home_providers.dart';
import '../widgets/home_banner_carousel.dart';
import '../widgets/home_category_sections.dart';
import '../widgets/home_cms_sections.dart';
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

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(homeProvider.notifier).loadInitial();
    });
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
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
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
                        child: HomeBannerCarousel(
                          slice: homeState.banners,
                          onRetry: notifier.retryBanners,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // 2. Quick Category Navigation Strip
                      ResponsiveContainer(
                        child: QuickCategoryStrip(
                            slice: homeState.quickCategories),
                      ),
                      if (homeState.quickCategories.data.isNotEmpty ||
                          homeState.quickCategories.isLoading)
                        const SizedBox(height: AppSpacing.xl),

                      // 3. Explore Categories Grid
                      ResponsiveContainer(
                        child: ExploreCategoriesSection(
                          slice: homeState.exploreCategories,
                          onRetry: notifier.retryCategories,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // 4. New Launch Highlights (`NEW_LAUNCH`) & New Launches Collections
                      if (homeState.cmsContent.newLaunches.isNotEmpty) ...[
                        ResponsiveContainer(
                          child: HomeCmsNewLaunchHighlights(
                            highlights: homeState.cmsContent.newLaunches,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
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

                      // 5. Featured Products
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

                      // 6. Popular Products (Best Sellers)
                      ResponsiveContainer(
                        child: HomeProductSection(
                          title: 'Popular Products',
                          subtitle: 'Most ordered by contractors and builders',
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

                      // 7. Featured Deal Blocks (`DEAL`), Promotional Offers & Deals
                      if (homeState.cmsContent.deals.isNotEmpty) ...[
                        ResponsiveContainer(
                          child: HomeCmsDealBlocksSection(
                            deals: homeState.cmsContent.deals,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                      ResponsiveContainer(
                        child: PromotionalOffersSection(
                          offersSlice: homeState.dealOffers,
                        ),
                      ),
                      if (homeState.dealOffers.data.isNotEmpty)
                        const SizedBox(height: AppSpacing.xl),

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
                        const SizedBox(height: AppSpacing.xxl),
                      ],

                      // 8. Admin Custom Homepage Sections (`HOMEPAGE_SECTION`)
                      if (homeState.cmsContent.sections.isNotEmpty)
                        ResponsiveContainer(
                          child: HomeCmsCustomSections(
                            sections: homeState.cmsContent.sections,
                          ),
                        ),
                    ],

                    // 8. Branded Navigation Footer Area
                    ResponsiveContainer(
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: AppRadius.xlAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BUILDORA 60 • Build Smart. Deliver Fast.',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: AppColors.brandBlue900,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Vendor-direct fulfilment with genuine supplier inventory and GST tax invoices.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                BuildoraButton(
                                  label: 'Full Catalogue',
                                  fullWidth: false,
                                  variant: BuildoraButtonVariant.outline,
                                  height: 40,
                                  onPressed: () =>
                                      context.push(RouteNames.productListing),
                                ),
                                BuildoraTextButton(
                                  label: 'Need Help? Support',
                                  onPressed: () =>
                                      context.push(RouteNames.support),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
