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
///
/// Each Home section sits in its own permanently keyed, independently watched Sliver
/// so asynchronous updates never shift sliver indices or rebuild sibling sections.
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
    final notifier = ref.read(homeProvider.notifier);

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
              const _HomeTopBarSliver(key: ValueKey('home_sliver_top_bar')),
              _HomeSearchSliver(
                key: const ValueKey('home_sliver_search_bar'),
                onOpenSearch: _openSearch,
              ),
              const _HomeOfflineBannerSliver(
                key: ValueKey('home_sliver_offline_banner'),
              ),
              const _HomeGlobalErrorSliver(
                key: ValueKey('home_sliver_global_error'),
              ),
              const SliverToBoxAdapter(
                key: ValueKey('home_sliver_top_gap'),
                child: SizedBox(height: AppSpacing.md),
              ),
              const _HomeAnnouncementSliver(
                key: ValueKey('home_sliver_announcements'),
              ),
              const _HomeHeroBannerSliver(
                key: ValueKey('home_sliver_hero_banner'),
              ),
              const _HomeQuickCategoriesSliver(
                key: ValueKey('home_sliver_quick_categories'),
              ),
              const _HomeDealOfDaySliver(
                key: ValueKey('home_sliver_deal_of_day'),
              ),
              const _HomeExploreCategoriesSliver(
                key: ValueKey('home_sliver_explore_categories'),
              ),
              const _HomeNewLaunchesSliver(
                key: ValueKey('home_sliver_new_launches'),
              ),
              const _HomeDealOffersSliver(
                key: ValueKey('home_sliver_deal_offers'),
              ),
              const _HomeFeaturedProductsSliver(
                key: ValueKey('home_sliver_featured_products'),
              ),
              const _HomeBestSellersSliver(
                key: ValueKey('home_sliver_best_sellers'),
              ),
              const _HomeKnowledgeSliver(
                key: ValueKey('home_sliver_knowledge_hub'),
              ),
              const _HomeDealsProductsSliver(
                key: ValueKey('home_sliver_deals_products'),
              ),
              const _HomeDiscoveryHeaderSliver(
                key: ValueKey('home_sliver_discovery_header'),
              ),
              const _HomeDiscoveryGridSliver(
                key: ValueKey('home_sliver_discovery_grid'),
              ),
              const _HomeDiscoveryFooterSliver(
                key: ValueKey('home_sliver_discovery_footer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTopBarSliver extends ConsumerWidget {
  const _HomeTopBarSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(homeProvider.select((s) => s.deliveryLocation));
    final unread =
        ref.watch(homeProvider.select((s) => s.unreadNotificationCount));
    return SliverToBoxAdapter(
      child: HomeTopAppBar(
        location: location,
        unreadNotificationCount: unread,
      ),
    );
  }
}

class _HomeSearchSliver extends ConsumerWidget {
  final void Function([String? query]) onOpenSearch;

  const _HomeSearchSliver({
    super.key,
    required this.onOpenSearch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentSearches =
        ref.watch(homeProvider.select((s) => s.recentSearches));
    return SliverToBoxAdapter(
      child: HomeSearchHeader(
        recentSearches: recentSearches,
        onSearchSubmit: (q) => onOpenSearch(q),
        onSearchTap: () => onOpenSearch(),
      ),
    );
  }
}

class _HomeOfflineBannerSliver extends ConsumerWidget {
  const _HomeOfflineBannerSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(isOfflineProvider);
    if (!isOffline) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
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
            ref.read(homeProvider.notifier).refreshAll();
          },
        ),
      ),
    );
  }
}

class _HomeGlobalErrorSliver extends ConsumerWidget {
  const _HomeGlobalErrorSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final globalError =
        ref.watch(homeProvider.select((s) => s.globalNetworkError));
    final isRefreshing = ref.watch(homeProvider.select((s) => s.isRefreshing));
    final isOffline = ref.watch(isOfflineProvider);
    if (globalError == null || isOffline) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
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
              const Icon(Icons.cloud_off_rounded, color: AppColors.error),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  globalError,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              TextButton(
                onPressed: isRefreshing
                    ? null
                    : ref.read(homeProvider.notifier).refreshAll,
                child: const Text('Retry All'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeAnnouncementSliver extends ConsumerWidget {
  const _HomeAnnouncementSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final announcements = ref.watch(
      homeProvider.select((s) => s.cmsContent.announcements),
    );
    final dismissedIds = ref.watch(
      homeProvider.select((s) => s.dismissedAnnouncementIds),
    );
    final hasVisible = announcements.any((a) => !dismissedIds.contains(a.id));
    if (!hasVisible) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.md),
        child: HomeAnnouncementBar(
          announcements: announcements,
          dismissedIds: dismissedIds,
          onDismiss: ref.read(homeProvider.notifier).dismissAnnouncement,
        ),
      ),
    );
  }
}

class _HomeHeroBannerSliver extends ConsumerWidget {
  const _HomeHeroBannerSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final banners = ref.watch(homeProvider.select((s) => s.banners));
    final deliveryCity =
        ref.watch(homeProvider.select((s) => s.deliveryLocation.city));
    final shell = ref.watch(appShellProvider);

    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.lg),
        child: HomeBannerCarousel(
          slice: banners,
          onRetry: ref.read(homeProvider.notifier).retryBanners,
          etaMinutes: shell.etaMinutes,
          isServiceable: shell.isServiceable,
          storeCity: deliveryCity.isNotEmpty ? deliveryCity : shell.city,
        ),
      ),
    );
  }
}

class _HomeQuickCategoriesSliver extends ConsumerWidget {
  const _HomeQuickCategoriesSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.quickCategories));
    final showSpacing = slice.data.isNotEmpty || slice.isLoading;

    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: showSpacing ? AppSpacing.xl : 0),
        child: QuickCategoryStrip(slice: slice),
      ),
    );
  }
}

class _HomeDealOfDaySliver extends ConsumerWidget {
  const _HomeDealOfDaySliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final products =
        ref.watch(homeProvider.select((s) => s.dealOfTheDayProducts));
    final dealEndsAt =
        ref.watch(homeProvider.select((s) => s.dealOfTheDayEndsAt));
    final now = DateTime.now();
    if (!products.any((p) => p.isActiveDealAt(now))) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.xl),
        child: HomeDealOfTheDaySection(
          products: products,
          dealEndsAt: dealEndsAt,
          onProductTap: context.openProductDetail,
          onDealExpired: ref.read(homeProvider.notifier).refreshExpiredDeals,
        ),
      ),
    );
  }
}

class _HomeExploreCategoriesSliver extends ConsumerWidget {
  const _HomeExploreCategoriesSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.exploreCategories));
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.xxl),
        child: ExploreCategoriesSection(
          slice: slice,
          onRetry: ref.read(homeProvider.notifier).retryCategories,
        ),
      ),
    );
  }
}

class _HomeNewLaunchesSliver extends ConsumerWidget {
  const _HomeNewLaunchesSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.newLaunches));
    final selectedIdx =
        ref.watch(homeProvider.select((s) => s.selectedCollectionIndex));
    final notifier = ref.read(homeProvider.notifier);

    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.xxl),
        child: NewLaunchesSection(
          slice: slice,
          selectedIndex: selectedIdx,
          onSelectCollection: notifier.selectNewLaunchCollection,
          onRetry: notifier.retryNewLaunches,
          onProductTap: context.openProductDetail,
        ),
      ),
    );
  }
}

class _HomeDealOffersSliver extends ConsumerWidget {
  const _HomeDealOffersSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final offersSlice = ref.watch(homeProvider.select((s) => s.dealOffers));
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(
          bottom: offersSlice.data.isNotEmpty ? AppSpacing.xl : 0,
        ),
        child: PromotionalOffersSection(offersSlice: offersSlice),
      ),
    );
  }
}

class _HomeFeaturedProductsSliver extends ConsumerWidget {
  const _HomeFeaturedProductsSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.featuredProducts));
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.xxl),
        child: HomeProductSection(
          key: const Key('home_section_featured'),
          title: 'Featured Products',
          subtitle: 'Certified building materials for active jobsites',
          onViewAll: () => context.push(RouteNames.productListing),
          slice: slice,
          onRetry: ref.read(homeProvider.notifier).retryProducts,
          onProductTap: context.openProductDetail,
          hideWhenEmpty: false,
        ),
      ),
    );
  }
}

class _HomeBestSellersSliver extends ConsumerWidget {
  const _HomeBestSellersSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.popularProducts));
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(
          bottom: slice.data.isNotEmpty ? AppSpacing.xxl : 0,
        ),
        child: HomeProductSection(
          key: const Key('home_section_popular'),
          title: 'Best Sellers',
          subtitle: null,
          onViewAll: () => context.push(RouteNames.productListing),
          slice: slice,
          onRetry: ref.read(homeProvider.notifier).retryProducts,
          onProductTap: context.openProductDetail,
          hideWhenEmpty: true,
        ),
      ),
    );
  }
}

class _HomeKnowledgeSliver extends ConsumerWidget {
  const _HomeKnowledgeSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return const SliverToBoxAdapter(
      child: ResponsiveContainer(
        child: HomeKnowledgeSection(),
      ),
    );
  }
}

class _HomeDealsProductsSliver extends ConsumerWidget {
  const _HomeDealsProductsSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final slice = ref.watch(homeProvider.select((s) => s.dealProducts));
    if (slice.data.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.xl),
        child: HomeProductSection(
          key: const Key('home_section_deals'),
          title: 'Deals & Site Savings',
          subtitle: 'Verified discounted catalogue items',
          actionLabel: 'See All Deals',
          onViewAll: () => context.push(RouteNames.deals),
          slice: slice,
          onRetry: ref.read(homeProvider.notifier).retryDeals,
          onProductTap: context.openProductDetail,
          hideWhenEmpty: true,
        ),
      ),
    );
  }
}

class _HomeDiscoveryHeaderSliver extends ConsumerWidget {
  const _HomeDiscoveryHeaderSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = ref.watch(
      homeProvider.select(
        (s) =>
            s.globalNetworkError == null &&
            (s.discoveryProducts.isNotEmpty ||
                s.isDiscoveryLoading ||
                s.discoveryError != null),
      ),
    );
    if (!show) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final totalCount =
        ref.watch(homeProvider.select((s) => s.discoveryProducts.length));
    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: HomeDiscoveryFeedHeader(totalCount: totalCount),
        ),
      ),
    );
  }
}

class _HomeDiscoveryGridSliver extends ConsumerWidget {
  const _HomeDiscoveryGridSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGlobalError = ref.watch(
      homeProvider.select((s) => s.globalNetworkError != null),
    );
    if (hasGlobalError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final products =
        ref.watch(homeProvider.select((s) => s.discoveryProducts));
    if (products.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return HomeDiscoveryFeedSliverGrid(products: products);
  }
}

class _HomeDiscoveryFooterSliver extends ConsumerWidget {
  const _HomeDiscoveryFooterSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = ref.watch(
      homeProvider.select(
        (s) =>
            s.globalNetworkError == null &&
            (s.discoveryProducts.isNotEmpty ||
                s.isDiscoveryLoading ||
                s.discoveryError != null),
      ),
    );
    if (!show) {
      return const SliverToBoxAdapter(
        child: SizedBox(height: AppSpacing.lg),
      );
    }
    final isInitialLoading =
        ref.watch(homeProvider.select((s) => s.isDiscoveryLoading));
    final isLoadingMore =
        ref.watch(homeProvider.select((s) => s.isDiscoveryLoadingMore));
    final hasMore =
        ref.watch(homeProvider.select((s) => s.discoveryHasMore));
    final hasProducts =
        ref.watch(homeProvider.select((s) => s.discoveryProducts.isNotEmpty));
    final errorMessage =
        ref.watch(homeProvider.select((s) => s.discoveryError));

    return SliverToBoxAdapter(
      child: ResponsiveContainer(
        padding: EdgeInsets.symmetric(
          horizontal: AppDimensions.horizontalPadding(context),
        ).copyWith(bottom: AppSpacing.lg),
        child: HomeDiscoveryFeedFooter(
          isInitialLoading: isInitialLoading,
          isLoadingMore: isLoadingMore,
          hasMore: hasMore,
          hasProducts: hasProducts,
          errorMessage: errorMessage,
          onRetry: () => ref
              .read(homeProvider.notifier)
              .loadMoreDiscoveryProducts(retry: true),
        ),
      ),
    );
  }
}
