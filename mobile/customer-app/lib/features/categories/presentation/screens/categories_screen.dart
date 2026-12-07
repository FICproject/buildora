import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/network_error_banner.dart';
import '../../../../common/widgets/search_field.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/category_entities.dart';
import '../providers/category_providers.dart';
import '../widgets/category_widgets.dart';

/// Mobile-first BUILDORA 60 Categories directory supporting Main Categories,
/// active Child Categories, Product Type counts, and lightweight hierarchy search.
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(categorySearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCategorySlug(String slug) {
    context.push('/categories/${Uri.encodeComponent(slug)}');
  }

  void _openListingForMain(MainCategoryNode main) {
    final listing = CategoryListingContext(
      level: CategoryHierarchyLevel.main,
      categoryId: main.id,
      categorySlug: main.slug,
      categoryName: main.name,
      mainCategoryId: main.id,
      mainCategorySlug: main.slug,
      mainCategoryName: main.name,
      productCount: main.productCount,
    );
    context.push(listing.buildRouteLocation(), extra: listing);
  }

  void _handleSearchHitTap(CategorySearchHit hit) {
    switch (hit.level) {
      case CategoryHierarchyLevel.main:
        ref
            .read(categoriesControllerProvider.notifier)
            .selectMainCategory(hit.id);
        _openCategorySlug(hit.slug);
        break;
      case CategoryHierarchyLevel.child:
        _openCategorySlug(hit.slug);
        break;
      case CategoryHierarchyLevel.productType:
        final listing = CategoryListingContext(
          level: CategoryHierarchyLevel.productType,
          categoryId: hit.childCategoryId ?? hit.id,
          categorySlug: hit.childCategorySlug ?? hit.slug,
          categoryName: hit.name,
          mainCategoryId: hit.mainCategoryId,
          mainCategorySlug: hit.mainCategorySlug,
          mainCategoryName: hit.mainCategoryName,
          parentCategoryId: hit.childCategoryId,
          parentCategorySlug: hit.childCategorySlug,
          parentCategoryName: hit.childCategoryName,
          productTypeId: hit.productTypeId ?? hit.id,
          productTypeSlug: hit.productTypeSlug ?? hit.slug,
          productTypeName: hit.name,
          productCount: hit.productCount,
        );
        context.push(listing.buildRouteLocation(), extra: listing);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(categoriesControllerProvider);
    final mainCategories = ref.watch(mainCategoriesProvider);
    final selectedMain = ref.watch(selectedCategoryProvider);
    final childCategories = ref.watch(childCategoriesProvider);
    final searchQuery = ref.watch(categorySearchQueryProvider);
    final searchHits = ref.watch(categorySearchProvider);

    if (_searchController.text != searchQuery) {
      _searchController.value = TextEditingValue(
        text: searchQuery,
        selection: TextSelection.collapsed(offset: searchQuery.length),
      );
    }

    return Scaffold(
      key: const Key('categories_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Categories'),
            if (mainCategories.isNotEmpty)
              Text(
                '${mainCategories.length} main departments • ${state.taxonomy?.childCategories.length ?? 0} categories',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh categories',
            onPressed: state.isLoading || state.isRefreshing
                ? null
                : () => ref
                    .read(categoriesControllerProvider.notifier)
                    .load(forceRefresh: true),
            icon: state.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surfaceWhite,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BuildoraSearchField(
                  controller: _searchController,
                  hintText: 'Search categories & product types...',
                  onChanged: (value) => ref
                      .read(categoriesControllerProvider.notifier)
                      .updateSearchQuery(value),
                  onClear: () => ref
                      .read(categoriesControllerProvider.notifier)
                      .clearSearch(),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: _CategoryQuickDestinationTile(
                        key: const Key('categories_nav_new_launches'),
                        label: 'New Launches',
                        icon: Icons.rocket_launch_outlined,
                        backgroundColor: AppColors.brandBlue50,
                        borderColor:
                            AppColors.brandBlue500.withValues(alpha: 0.25),
                        foregroundColor: AppColors.brandBlue900,
                        iconColor: AppColors.brandBlue700,
                        onTap: () => context.push(RouteNames.newLaunches),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _CategoryQuickDestinationTile(
                        key: const Key('categories_nav_deals'),
                        label: 'Deals',
                        icon: Icons.local_offer_outlined,
                        backgroundColor: AppColors.brandOrange50,
                        borderColor:
                            AppColors.brandOrange500.withValues(alpha: 0.35),
                        foregroundColor: AppColors.brandOrange700,
                        iconColor: AppColors.brandOrange600,
                        onTap: () => context.push(RouteNames.deals),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          if (state.errorMessage != null && mainCategories.isNotEmpty)
            BuildoraNetworkBanner(
              message: 'Could not refresh categories. Showing cached data.',
              onRetry: () => ref
                  .read(categoriesControllerProvider.notifier)
                  .load(forceRefresh: true),
            ),
          Expanded(
            child: _buildBody(
              context: context,
              state: state,
              mainCategories: mainCategories,
              selectedMain: selectedMain,
              childCategories: childCategories,
              searchHits: searchHits,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required CategoriesState state,
    required List<MainCategoryNode> mainCategories,
    required MainCategoryNode? selectedMain,
    required List<ChildCategoryNode> childCategories,
    required List<CategorySearchHit> searchHits,
  }) {
    if (state.isLoading && mainCategories.isEmpty) {
      return const CategoriesShimmerSkeleton();
    }

    if (state.errorMessage != null && mainCategories.isEmpty) {
      return BuildoraErrorState(
        message: 'Unable to load category hierarchy right now.',
        onRetry: () => ref
            .read(categoriesControllerProvider.notifier)
            .load(forceRefresh: true),
      );
    }

    if (mainCategories.isEmpty) {
      return BuildoraEmptyState(
        icon: Icons.category_outlined,
        title: 'No Active Categories',
        subtitle:
            'Categories are currently being updated. Pull or tap to refresh.',
        actionLabel: 'Refresh',
        onAction: () => ref
            .read(categoriesControllerProvider.notifier)
            .load(forceRefresh: true),
      );
    }

    if (state.hasSearchQuery) {
      return CategorySearchResultsView(
        query: state.searchQuery.trim(),
        hits: searchHits,
        onSelectHit: _handleSearchHitTap,
        onClear: () =>
            ref.read(categoriesControllerProvider.notifier).clearSearch(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompactPhone = width < 360;
        final gridCrossAxisCount = width >= 720 ? 3 : 2;
        final detailPanel = _SelectedMainCategoryPanel(
          selectedMain: selectedMain,
          childCategories: childCategories,
          crossAxisCount: gridCrossAxisCount,
          onRefresh: () => ref
              .read(categoriesControllerProvider.notifier)
              .load(forceRefresh: true),
          onOpenMainLanding: selectedMain == null
              ? null
              : () => _openCategorySlug(selectedMain.slug),
          onBrowseMainProducts: selectedMain == null
              ? null
              : () => _openListingForMain(selectedMain),
          onOpenChild: (child) => _openCategorySlug(child.slug),
        );

        if (isCompactPhone) {
          return Column(
            children: [
              MainCategoryChipStrip(
                categories: mainCategories,
                selectedId: selectedMain?.id,
                onSelect: (m) => ref
                    .read(categoriesControllerProvider.notifier)
                    .selectMainCategory(m.id),
              ),
              const Divider(height: 1, color: AppColors.border),
              Expanded(child: detailPanel),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MainCategoryRail(
              categories: mainCategories,
              selectedId: selectedMain?.id,
              width: width >= 720 ? 124 : 96,
              onSelect: (m) => ref
                  .read(categoriesControllerProvider.notifier)
                  .selectMainCategory(m.id),
            ),
            Expanded(child: detailPanel),
          ],
        );
      },
    );
  }
}

class _SelectedMainCategoryPanel extends StatelessWidget {
  final MainCategoryNode? selectedMain;
  final List<ChildCategoryNode> childCategories;
  final int crossAxisCount;
  final Future<void> Function() onRefresh;
  final VoidCallback? onOpenMainLanding;
  final VoidCallback? onBrowseMainProducts;
  final ValueChanged<ChildCategoryNode> onOpenChild;

  const _SelectedMainCategoryPanel({
    required this.selectedMain,
    required this.childCategories,
    required this.crossAxisCount,
    required this.onRefresh,
    required this.onOpenMainLanding,
    required this.onBrowseMainProducts,
    required this.onOpenChild,
  });

  @override
  Widget build(BuildContext context) {
    final main = selectedMain;
    if (main == null) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.brandBlue800,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.brandBlue900, AppColors.brandBlue700],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: AppRadius.lgAll,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            main.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        if (main.hasProducts)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${main.productCount} items',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        InkWell(
                          key: Key('main_cat_explore_${main.slug}'),
                          onTap: onOpenMainLanding,
                          borderRadius: AppRadius.smAll,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Explore ${childCategories.length} categories',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: AppColors.brandOrange500,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: AppColors.brandOrange500,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (main.hasProducts)
                          InkWell(
                            key: Key('main_cat_browse_products_${main.slug}'),
                            onTap: onBrowseMainProducts,
                            borderRadius: AppRadius.smAll,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '•  View All Products',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (childCategories.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: BuildoraEmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'No Sub-Categories Yet',
                subtitle: 'Check back soon for active sub-categories here.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 0.88,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final child = childCategories[index];
                    return ChildCategoryGridCard(
                      category: child,
                      animationIndex: index,
                      onTap: () => onOpenChild(child),
                    );
                  },
                  childCount: childCategories.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryQuickDestinationTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _CategoryQuickDestinationTile({
    super.key,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: AppRadius.mdAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foregroundColor,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: iconColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
