import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/bottom_sticky_cart_bar.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/network_error_banner.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../filters/presentation/providers/filter_providers.dart';
import '../../../filters/presentation/widgets/active_filter_chips_bar.dart';
import '../../../filters/presentation/widgets/filter_bottom_sheet.dart';
import '../../../filters/presentation/widgets/sort_bottom_sheet.dart';
import '../../../home/presentation/widgets/home_top_bar.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';

/// Unified mobile Search Results & Category Product Listing screen powered by
/// dynamic Admin filter configuration, backend sorting, and infinite pagination.
class SearchResultsScreen extends ConsumerStatefulWidget {
  final CatalogScopeKey scope;

  const SearchResultsScreen({
    super.key,
    required this.scope,
  });

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      ref.read(catalogListingProvider(widget.scope).notifier).loadNextPage();
    }
  }

  String _resolvedHeaderTitle(CatalogListingState state) {
    final search = (state.filters.searchQuery ?? '').trim();
    if (search.isNotEmpty) return 'Results for "$search"';
    final explicit = (widget.scope.displayTitle ?? '').trim();
    if (explicit.isNotEmpty) return explicit;
    if ((state.filters.categorySlug ?? '').isNotEmpty) {
      return state.filters.categorySlug!;
    }
    return 'All Materials';
  }

  void _openFilterSheet(CatalogListingState state) {
    FilterBottomSheet.show(
      context,
      initialFilters: state.filters,
      filterConfig: state.filterConfig,
      isLoadingFilters: state.isLoadingFilters,
      filtersError: state.filtersError,
      onRetryLoadFilters: () => ref
          .read(catalogListingProvider(widget.scope).notifier)
          .loadInitial(forceRefresh: true),
      onApply: (updated) => ref
          .read(catalogListingProvider(widget.scope).notifier)
          .applyFilters(updated),
    );
  }

  void _openSortSheet(CatalogListingState state) {
    SortBottomSheet.show(
      context,
      selectedOption: state.filters.sortBy,
      onSelect: (option) => ref
          .read(catalogListingProvider(widget.scope).notifier)
          .updateSort(option),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(catalogListingProvider(widget.scope));
    final notifier = ref.read(catalogListingProvider(widget.scope).notifier);
    final shell = ref.watch(appShellProvider);
    final chips = state.activeChips;
    final activeSearch = (state.filters.searchQuery ?? '').trim();

    ref.listen<(String, String)>(
      appShellProvider.select((s) => (s.pincode, s.city)),
      (prev, next) {
        if (prev != next) {
          notifier.loadInitial(forceRefresh: true);
        }
      },
    );

    return Scaffold(
      key: const Key('search_results_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RouteNames.home);
            }
          },
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _resolvedHeaderTitle(state),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (!state.isLoadingProducts && state.productsError == null)
              Text(
                '${state.pagination.total} ${state.pagination.total == 1 ? 'material' : 'materials'}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('results_edit_search_button'),
            tooltip: 'Search materials',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push(
              Uri(
                path: RouteNames.search,
                queryParameters:
                    activeSearch.isNotEmpty ? {'q': activeSearch} : null,
              ).toString(),
            ),
          ),
          const CartBadgeActionButton(
            buttonKey: Key('results_cart_shortcut_button'),
          ),
          IconButton(
            tooltip: 'Refresh results',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => notifier.loadInitial(forceRefresh: true),
          ),
        ],
      ),
      body: Column(
        children: [
          _ActionToolbar(
            activeFilterCount: state.filters.activeFilterCount,
            sortOption: state.filters.sortBy,
            asapOnly: state.filters.asapOnly,
            inStockOnly: state.filters.inStockOnly,
            isLoadingFilters: state.isLoadingFilters,
            onTapFilters: () => _openFilterSheet(state),
            onTapSort: () => _openSortSheet(state),
            onToggleAsap: (selected) => notifier.applyFilters(
              state.filters.copyWith(asapOnly: selected),
            ),
            onToggleInStock: (selected) => notifier.applyFilters(
              state.filters.copyWith(inStockOnly: selected),
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Container(
            key: const Key('results_location_bar'),
            color: AppColors.brandBlue50.withValues(alpha: 0.6),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 6,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 15,
                  color: AppColors.brandOrange600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Delivering to ${shell.city} • ${shell.pincode}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandBlue900,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                InkWell(
                  key: const Key('results_change_location_btn'),
                  onTap: () async {
                    final changed =
                        await showBuildoraLocationSelector(context, ref);
                    if (changed && mounted) {
                      notifier.loadInitial(forceRefresh: true);
                    }
                  },
                  child: Text(
                    'Change',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.brandBlue700,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          ActiveFilterChipsBar(
            chips: chips,
            onRemoveChip: notifier.removeFilterChip,
            onClearAll: notifier.clearAllFilters,
          ),
          if (state.filtersError != null)
            BuildoraNetworkBanner(
              message: 'Could not refresh category filters.',
              onRetry: () => notifier.loadInitial(forceRefresh: true),
            ),
          Expanded(
            child: _buildBody(context, state, notifier),
          ),
        ],
      ),
      bottomNavigationBar: const BottomStickyCartBar(),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CatalogListingState state,
    CatalogListingController notifier,
  ) {
    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= AppDimensions.largeTabletMinWidth
            ? 4
            : width >= AppDimensions.tabletMinWidth
                ? 3
                : 2;
        final cardWidth = (width -
                AppSpacing.md * 2 -
                (crossAxisCount - 1) * AppSpacing.sm) /
            crossAxisCount;
        final cardExtent = BuildoraProductCard.preferredGridExtent(
          cardWidth: cardWidth,
          textScale: MediaQuery.textScalerOf(context).scale(1.0),
        );

        if (state.isLoadingProducts && state.products.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisExtent: cardExtent,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => const ProductCardSkeleton(),
            ),
          );
        }

        if (state.productsError != null && state.products.isEmpty) {
          return BuildoraErrorState(
            message: 'Unable to load products right now.',
            onRetry: () => notifier.loadInitial(forceRefresh: true),
          );
        }

        if (state.products.isEmpty) {
          final hasFilters = state.filters.hasAnyFilter;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BuildoraEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: hasFilters
                        ? 'No Matching Filter Results'
                        : 'No Products Found',
                    subtitle: hasFilters
                        ? 'Try removing one or more filters or expanding your price range.'
                        : 'No active products matched your current query or category.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (hasFilters)
                    SizedBox(
                      width: 200,
                      child: BuildoraPrimaryButton(
                        key: const Key('empty_results_clear_filters'),
                        label: 'Clear All Filters',
                        onPressed: notifier.clearAllFilters,
                      ),
                    )
                  else
                    SizedBox(
                      width: 200,
                      child: BuildoraOutlinedButton(
                        label: 'Search Again',
                        onPressed: () => context.push(RouteNames.search),
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        final pag = state.pagination;
        return RefreshIndicator(
          onRefresh: () => notifier.loadInitial(forceRefresh: true),
          color: AppColors.brandBlue800,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisExtent: cardExtent,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final product = state.products[index];
                      final variantId = product.defaultVariantId;
                      final cartQty = product.hasMultipleVariants
                          ? cartState.totalQuantityForProduct(product.id)
                          : cartState.quantityFor(product.id, variantId);
                      final isCartLoading =
                          cartState.isLineBusy(product.id, variantId);
                      final effectiveStock = product.isEffectivelyOutOfStock
                          ? 0
                          : product.availableStock.clamp(1, 99999);

                      return BuildoraProductCard(
                        key: Key('catalog_product_card_${product.id}'),
                        name: product.name,
                        brand: product.brand.isNotEmpty ? product.brand : null,
                        imageUrl: product.imageUrl,
                        imageUrls: product.imageUrls,
                        sellingPrice: product.price,
                        mrp: product.mrp,
                        discountPercent: product.discount > 0
                            ? product.discount
                            : null,
                        unit: product.unit.isNotEmpty ? product.unit : 'unit',
                        availableStock: effectiveStock,
                        isAsap60: product.isAsap60,
                        isWishlisted: wishlistState.contains(product.id),
                        isWishlistLoading: wishlistState.isPending(product.id),
                        hasWishlistError: wishlistState.hasError(product.id),
                        cartQuantity: cartQty,
                        isCartLoading: isCartLoading,
                        minOrderQuantity: product.moq,
                        maxOrderQuantity: product.maxOrderQuantity,
                        hasMultipleVariants: product.hasMultipleVariants,
                        variantCount: product.variantCount,
                        rewardPointsPerUnit: product.rewardPointsPerUnit,
                        bulkPricing: product.bulkPricing,
                        freeDeliveryThreshold: freeThreshold,
                        specSubtitle: product.specSubtitle.isNotEmpty
                            ? product.specSubtitle
                            : null,
                        showWishlistButton: true,
                        showCartActions: true,
                        onTap: () => context.push(
                          '/products/${Uri.encodeComponent(product.slug)}',
                        ),
                        onToggleWishlist: () =>
                            ProductCardCoordinator.handleWishlistToggle(
                          context: context,
                          ref: ref,
                          productId: product.id,
                          fallbackRoute: RouteNames.productListing,
                        ),
                        onAddToCart: () =>
                            ProductCardCoordinator.handleAddToCart(
                          context: context,
                          ref: ref,
                          hasMultipleVariants: product.hasMultipleVariants,
                          request: CartAddRequest(
                            productId: product.id,
                            variantId: variantId,
                            quantity: product.moq,
                            expectedUnitPrice: product.price,
                            name: product.name,
                            slug: product.slug,
                            brand: product.brand,
                            imageUrl: product.imageUrl,
                            unit:
                                product.unit.isNotEmpty ? product.unit : 'unit',
                            price: product.price,
                            mrp: product.mrp,
                            gstRate: product.gstRate,
                            moq: product.moq,
                            rewardPointsPerUnit: product.rewardPointsPerUnit,
                            maxOrderQuantity: product.maxOrderQuantity,
                            maxStock: effectiveStock,
                            isAsap60: product.isAsap60,
                            vendorId: product.vendorId.isNotEmpty
                                ? product.vendorId
                                : 'vnd-apex-01',
                            vendorName: product.vendorName.isNotEmpty
                                ? product.vendorName
                                : 'Buildora Verified Supplier',
                          ),
                        ),
                        onIncrement: () =>
                            ProductCardCoordinator.handleStepQuantity(
                          context: context,
                          ref: ref,
                          productId: product.id,
                          variantId: variantId,
                          nextQuantity: cartQty + 1,
                        ),
                        onDecrement: () =>
                            ProductCardCoordinator.handleStepQuantity(
                          context: context,
                          ref: ref,
                          productId: product.id,
                          variantId: variantId,
                          nextQuantity: cartQty - 1,
                        ),
                      );
                    },
                    childCount: state.products.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  child: _buildPaginationFooter(context, pag, notifier),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaginationFooter(
    BuildContext context,
    PaginationState pag,
    CatalogListingController notifier,
  ) {
    if (pag.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (pag.loadMoreError != null) {
      return Center(
        child: Column(
          children: [
            Text(
              'Failed to load more items.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              onPressed: notifier.loadNextPage,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry Loading More'),
            ),
          ],
        ),
      );
    }

    if (pag.hasMore) {
      return Center(
        child: OutlinedButton(
          key: const Key('load_more_products_button'),
          onPressed: notifier.loadNextPage,
          child: const Text('Load More Materials'),
        ),
      );
    }

    return Center(
      child: Text(
        'Showing all ${pag.total} ${pag.total == 1 ? 'result' : 'results'}',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.textMuted,
            ),
      ),
    );
  }
}

class _ActionToolbar extends StatelessWidget {
  final int activeFilterCount;
  final CatalogSortOption sortOption;
  final bool asapOnly;
  final bool inStockOnly;
  final bool isLoadingFilters;
  final VoidCallback onTapFilters;
  final VoidCallback onTapSort;
  final ValueChanged<bool> onToggleAsap;
  final ValueChanged<bool> onToggleInStock;

  const _ActionToolbar({
    required this.activeFilterCount,
    required this.sortOption,
    required this.asapOnly,
    required this.inStockOnly,
    required this.isLoadingFilters,
    required this.onTapFilters,
    required this.onTapSort,
    required this.onToggleAsap,
    required this.onToggleInStock,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceWhite,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            key: const Key('open_filters_button'),
            onPressed: onTapFilters,
            icon: Icon(
              Icons.tune_rounded,
              size: 18,
              color: activeFilterCount > 0
                  ? AppColors.brandOrange600
                  : AppColors.brandBlue800,
            ),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Filters'),
                if (activeFilterCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandOrange500,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$activeFilterCount',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ] else if (isLoadingFilters) ...[
                  const SizedBox(width: 6),
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.8),
                  ),
                ],
              ],
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: activeFilterCount > 0
                    ? AppColors.brandOrange500
                    : AppColors.border,
              ),
              foregroundColor: AppColors.textPrimary,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
            ),
          ),
          OutlinedButton.icon(
            key: const Key('open_sort_button'),
            onPressed: onTapSort,
            icon: const Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: AppColors.brandBlue800,
            ),
            label: Text(
              sortOption == CatalogSortOption.relevance
                  ? 'Sort'
                  : sortOption.label,
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: sortOption != CatalogSortOption.relevance
                    ? AppColors.brandBlue600
                    : AppColors.border,
              ),
              foregroundColor: AppColors.textPrimary,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
            ),
          ),
          FilterChip(
            key: const Key('quick_filter_asap60'),
            avatar: const Icon(Icons.bolt_rounded, size: 15),
            label: const Text('60-Min Delivery'),
            selected: asapOnly,
            visualDensity: VisualDensity.compact,
            onSelected: onToggleAsap,
          ),
          FilterChip(
            key: const Key('quick_filter_instock'),
            avatar: const Icon(Icons.check_circle_outline_rounded, size: 15),
            label: const Text('In Stock'),
            selected: inStockOnly,
            visualDensity: VisualDensity.compact,
            onSelected: onToggleInStock,
          ),
        ],
      ),
    );
  }
}
