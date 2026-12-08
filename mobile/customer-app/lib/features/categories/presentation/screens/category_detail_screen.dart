import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/bottom_sticky_cart_bar.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/network_error_banner.dart';
import '../../../../common/widgets/product_card.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../cart/domain/repositories/cart_repository.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../cart/presentation/providers/product_card_actions.dart';
import '../../../cart/presentation/widgets/cart_badge_button.dart';
import '../../../filters/presentation/providers/filter_providers.dart';
import '../../../filters/presentation/widgets/filter_bottom_sheet.dart';
import '../../../filters/presentation/widgets/sort_bottom_sheet.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../../domain/entities/category_entities.dart';
import '../../domain/repositories/categories_repository.dart';
import '../providers/category_providers.dart';
import '../widgets/category_split_browser_widgets.dart';

/// Split-pane Category Browsing & Product Listing screen for `/categories/:slug`
/// and `/categories/:slug/:childSlug`:
/// - Left vertical navigation rail displaying all active Main Categories with only
///   the currently active Main Category expanded vertically into "All" + Child Categories.
/// - Right product listing pane with sticky Filter, Sort, 60-Min, and Product Type
///   chips, live product count, 2-column responsive product grid, and infinite scroll.
class CategoryDetailScreen extends ConsumerStatefulWidget {
  final String slugOrId;
  final String? initialChildSlugOrId;

  const CategoryDetailScreen({
    super.key,
    required this.slugOrId,
    this.initialChildSlugOrId,
  });

  @override
  ConsumerState<CategoryDetailScreen> createState() =>
      _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends ConsumerState<CategoryDetailScreen> {
  final ScrollController _leftScrollController = ScrollController();
  final ScrollController _rightScrollController = ScrollController();

  bool _isResolvingRoute = true;
  CategoryUnavailableException? _unavailableException;
  String? _routeError;

  String? _selectedMainSlug;
  String? _selectedChildSlug;
  String? _selectedProductTypeSlug;
  MainCategoryNode? _fallbackMainNode;
  ChildCategoryNode? _fallbackChildNode;
  CatalogScopeKey? _currentScope;

  @override
  void initState() {
    super.initState();
    _rightScrollController.addListener(_onRightScroll);
    Future.microtask(() => _resolveInitialContext());
  }

  @override
  void didUpdateWidget(covariant CategoryDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slugOrId != widget.slugOrId ||
        oldWidget.initialChildSlugOrId != widget.initialChildSlugOrId) {
      Future.microtask(() => _resolveInitialContext());
    }
  }

  @override
  void dispose() {
    _leftScrollController.dispose();
    _rightScrollController.dispose();
    super.dispose();
  }

  void _onRightScroll() {
    final scope = _currentScope;
    if (scope == null || !_rightScrollController.hasClients) return;
    final pos = _rightScrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      ref.read(cachedCatalogListingProvider(scope).notifier).loadNextPage();
    }
  }

  void _scrollRightToTop() {
    if (_rightScrollController.hasClients) {
      _rightScrollController.jumpTo(0);
    }
  }

  Future<void> _resolveInitialContext({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isResolvingRoute = true;
      _unavailableException = null;
      _routeError = null;
    });

    try {
      if (forceRefresh) {
        ref.read(categoriesRepositoryProvider).clearCache();
        ref.read(filterRepositoryProvider).clearCache();
        ref.invalidate(cachedCatalogListingProvider);
        await ref
            .read(categoriesControllerProvider.notifier)
            .load(forceRefresh: true);
      } else {
        await ref.read(categoriesControllerProvider.notifier).ensureLoaded();
      }
      if (!mounted) return;

      final catState = ref.read(categoriesControllerProvider);
      final snapshot = catState.taxonomy;

      MainCategoryNode? resolvedMain;
      ChildCategoryNode? resolvedChild;

      if (snapshot != null) {
        final targetMain = snapshot.findMainByIdOrSlug(widget.slugOrId);
        final targetChild = snapshot.findChildByIdOrSlug(widget.slugOrId);

        if (targetMain != null) {
          resolvedMain = targetMain;
          final childParam = widget.initialChildSlugOrId?.trim() ?? '';
          if (childParam.isNotEmpty) {
            resolvedChild = snapshot.findChildByIdOrSlug(childParam);
            if (resolvedChild == null) {
              // Verify if the deep-linked child exists or is inactive/404.
              final childDetail = await ref
                  .read(categoriesRepositoryProvider)
                  .loadCategoryDetail(childParam, forceRefresh: forceRefresh);
              if (!mounted) return;
              if (childDetail.level == CategoryHierarchyLevel.child) {
                resolvedChild = childDetail.childCategory;
              }
            }
          }
        } else if (targetChild != null) {
          resolvedChild = targetChild;
          final mainLookupKey = targetChild.mainCategorySlug.isNotEmpty
              ? targetChild.mainCategorySlug
              : targetChild.mainCategoryId;
          resolvedMain = snapshot.findMainByIdOrSlug(mainLookupKey);
        }
      }

      if (resolvedMain == null && resolvedChild == null) {
        final detail = await ref
            .read(categoriesRepositoryProvider)
            .loadCategoryDetail(widget.slugOrId, forceRefresh: forceRefresh);
        if (!mounted) return;
        resolvedMain = detail.mainCategory ??
            (snapshot != null && detail.childCategory != null
                ? snapshot.findMainByIdOrSlug(
                    detail.childCategory!.mainCategorySlug.isNotEmpty
                        ? detail.childCategory!.mainCategorySlug
                        : detail.childCategory!.mainCategoryId,
                  )
                : null);
        resolvedChild = detail.level == CategoryHierarchyLevel.child
            ? detail.childCategory
            : null;
      }

      final fallbackMains = snapshot?.mainCategories ?? const [];
      final resolvedMainSlug = resolvedMain?.slug ??
          (fallbackMains.isNotEmpty ? fallbackMains.first.slug : widget.slugOrId);

      if (resolvedMain != null) {
        ref
            .read(categoriesControllerProvider.notifier)
            .selectMainCategory(resolvedMain.id);
      }

      setState(() {
        _selectedMainSlug = resolvedMainSlug;
        _selectedChildSlug = resolvedChild?.slug;
        _selectedProductTypeSlug = null;
        _fallbackMainNode = resolvedMain;
        _fallbackChildNode = resolvedChild;
        _isResolvingRoute = false;
      });
    } on CategoryUnavailableException catch (e) {
      if (!mounted) return;
      setState(() {
        _unavailableException = e;
        _isResolvingRoute = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _routeError = e.toString();
        _isResolvingRoute = false;
      });
    }
  }

  Future<void> _handleFullRefresh() async {
    ref.read(categoriesRepositoryProvider).clearCache();
    ref.read(filterRepositoryProvider).clearCache();
    ref.invalidate(cachedCatalogListingProvider);
    await ref
        .read(categoriesControllerProvider.notifier)
        .load(forceRefresh: true);
    final scope = _currentScope;
    if (mounted && scope != null) {
      await ref
          .read(cachedCatalogListingProvider(scope).notifier)
          .loadInitial(forceRefresh: true);
    }
  }

  void _onSelectMain(MainCategoryNode main) {
    ref.read(categoriesControllerProvider.notifier).selectMainCategory(main.id);
    final alreadyAll = _selectedMainSlug?.toLowerCase() == main.slug.toLowerCase() &&
        _selectedChildSlug == null &&
        _selectedProductTypeSlug == null;
    if (alreadyAll) return;

    setState(() {
      _selectedMainSlug = main.slug;
      _selectedChildSlug = null;
      _selectedProductTypeSlug = null;
      _fallbackMainNode = main;
      _fallbackChildNode = null;
    });
    _scrollRightToTop();
  }

  void _onSelectChild(ChildCategoryNode child, MainCategoryNode parentMain) {
    final alreadyChild =
        _selectedChildSlug?.toLowerCase() == child.slug.toLowerCase() &&
            _selectedProductTypeSlug == null;
    if (alreadyChild) return;

    setState(() {
      _selectedMainSlug = parentMain.slug;
      _selectedChildSlug = child.slug;
      _selectedProductTypeSlug = null;
      _fallbackMainNode = parentMain;
      _fallbackChildNode = child;
    });
    _scrollRightToTop();
  }

  void _onSelectProductType(String? productTypeSlug) {
    if (_selectedProductTypeSlug == productTypeSlug) return;
    setState(() {
      _selectedProductTypeSlug = productTypeSlug;
    });
    _scrollRightToTop();
  }

  MainCategoryNode? _resolveSelectedMain(TaxonomyHierarchySnapshot? snapshot) {
    final slug = _selectedMainSlug;
    if (slug == null) return null;
    if (snapshot != null) {
      final matched = snapshot.findMainByIdOrSlug(slug);
      if (matched != null) return matched;
    }
    if (_fallbackMainNode != null &&
        _fallbackMainNode!.slug.toLowerCase() == slug.toLowerCase()) {
      return _fallbackMainNode;
    }
    return snapshot?.mainCategories.isNotEmpty == true
        ? snapshot!.mainCategories.first
        : null;
  }

  ChildCategoryNode? _resolveSelectedChild(MainCategoryNode? main) {
    final slug = _selectedChildSlug;
    if (slug == null || slug.isEmpty) return null;
    if (main != null) {
      for (final child in main.childCategories) {
        if (child.slug.toLowerCase() == slug.toLowerCase()) {
          return child;
        }
      }
    }
    if (_fallbackChildNode != null &&
        _fallbackChildNode!.slug.toLowerCase() == slug.toLowerCase()) {
      return _fallbackChildNode;
    }
    return null;
  }

  void _openFilterSheet(CatalogScopeKey scope, CatalogListingState state) {
    FilterBottomSheet.show(
      context,
      initialFilters: state.filters,
      filterConfig: state.filterConfig,
      isLoadingFilters: state.isLoadingFilters,
      filtersError: state.filtersError,
      onRetryLoadFilters: () => ref
          .read(cachedCatalogListingProvider(scope).notifier)
          .loadInitial(forceRefresh: true),
      onApply: (updated) => ref
          .read(cachedCatalogListingProvider(scope).notifier)
          .applyFilters(updated),
    );
  }

  void _openSortSheet(CatalogScopeKey scope, CatalogListingState state) {
    SortBottomSheet.show(
      context,
      selectedOption: state.filters.sortBy,
      onSelect: (option) => ref
          .read(cachedCatalogListingProvider(scope).notifier)
          .updateSort(option),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesState = ref.watch(categoriesControllerProvider);
    final snapshot = categoriesState.taxonomy;
    final mainCategories = snapshot?.mainCategories ??
        (_fallbackMainNode != null
            ? <MainCategoryNode>[_fallbackMainNode!]
            : const <MainCategoryNode>[]);

    final selectedMain = _resolveSelectedMain(snapshot);
    final selectedChild = _resolveSelectedChild(selectedMain);
    final headerTitle =
        selectedChild?.name ?? selectedMain?.name ?? 'Categories';

    CatalogScopeKey? activeScope;
    if (!_isResolvingRoute &&
        _unavailableException == null &&
        _routeError == null &&
        _selectedMainSlug != null) {
      activeScope = CatalogScopeKey(
        mainCategorySlug: selectedChild == null
            ? (selectedMain?.slug ?? _selectedMainSlug)
            : null,
        categorySlug: selectedChild?.slug ?? _selectedChildSlug,
        productTypeSlug: _selectedProductTypeSlug,
        displayTitle: headerTitle,
      );
    }
    _currentScope = activeScope;

    // Reload active scope whenever the customer's delivery pincode/city changes.
    ref.listen<(String, String)>(
      appShellProvider.select((s) => (s.pincode, s.city)),
      (prev, next) {
        if (prev != next) {
          unawaited(_handleFullRefresh());
        }
      },
    );

    // Sync Admin category/product updates pushed over socket seamlessly.
    ref.listen<OrderSocketUiState>(orderSocketProvider, (_, nextSocket) {
      if (nextSocket.latestEvent?.eventName == 'content.published') {
        unawaited(_handleFullRefresh());
      }
    });

    final screenWidth = MediaQuery.sizeOf(context).width;
    final railWidth = screenWidth >= AppDimensions.tabletMinWidth
        ? 112.0
        : screenWidth < 360
            ? 72.0
            : 86.0;

    return Scaffold(
      key: Key('category_detail_screen_${widget.slugOrId}'),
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
              context.go(RouteNames.categories);
            }
          },
        ),
        titleSpacing: 0,
        title: Text(
          headerTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const Key('category_split_search_btn'),
            tooltip: 'Search materials',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push(RouteNames.search),
          ),
          const CartBadgeActionButton(
            buttonKey: Key('category_split_cart_btn'),
          ),
          IconButton(
            tooltip: 'Refresh category',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _handleFullRefresh,
          ),
        ],
      ),
      body: _buildBody(
        context: context,
        railWidth: railWidth,
        categoriesState: categoriesState,
        mainCategories: mainCategories,
        selectedMain: selectedMain,
        selectedChild: selectedChild,
        activeScope: activeScope,
      ),
      bottomNavigationBar: const BottomStickyCartBar(),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required double railWidth,
    required CategoriesState categoriesState,
    required List<MainCategoryNode> mainCategories,
    required MainCategoryNode? selectedMain,
    required ChildCategoryNode? selectedChild,
    required CatalogScopeKey? activeScope,
  }) {
    if (_unavailableException != null) {
      return _UnavailableCategoryView(
        slugOrId: _unavailableException!.slugOrId,
        message: _unavailableException!.message,
        onBrowseCategories: () => context.go(RouteNames.categories),
        onRetry: () => _resolveInitialContext(forceRefresh: true),
      );
    }

    if (_isResolvingRoute && mainCategories.isEmpty) {
      return CategorySplitSkeleton(railWidth: railWidth);
    }

    if (_routeError != null && mainCategories.isEmpty) {
      return BuildoraErrorState(
        message: 'Unable to load category details right now.',
        onRetry: () => _resolveInitialContext(forceRefresh: true),
      );
    }

    if (mainCategories.isEmpty || activeScope == null) {
      return const BuildoraEmptyState(
        icon: Icons.category_outlined,
        title: 'No Active Categories',
        subtitle: 'Please check back once categories are published.',
      );
    }

    final listingState = ref.watch(cachedCatalogListingProvider(activeScope));
    final listingNotifier =
        ref.read(cachedCatalogListingProvider(activeScope).notifier);

    final effectiveMain = selectedMain ?? mainCategories.first;
    final activeProductTypes =
        selectedChild?.productTypes ?? const <ProductTypeNode>[];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategorySplitLeftNavRail(
          controller: _leftScrollController,
          mainCategories: mainCategories,
          selectedMainSlug: effectiveMain.slug,
          selectedChildSlug: selectedChild?.slug,
          width: railWidth,
          onSelectMain: _onSelectMain,
          onSelectChild: (child) => _onSelectChild(child, effectiveMain),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CategoryRightToolbar(
                activeFilterCount: listingState.filters.activeFilterCount,
                sortOption: listingState.filters.sortBy,
                asapOnly: listingState.filters.asapOnly,
                isLoadingFilters: listingState.isLoadingFilters,
                productTypes: activeProductTypes,
                selectedProductTypeSlug: _selectedProductTypeSlug,
                activeChips: listingState.activeChips,
                onTapFilters: () =>
                    _openFilterSheet(activeScope, listingState),
                onTapSort: () => _openSortSheet(activeScope, listingState),
                onToggleAsap: (enabled) => listingNotifier.applyFilters(
                  listingState.filters.copyWith(asapOnly: enabled),
                ),
                onSelectProductType: _onSelectProductType,
                onRemoveChip: listingNotifier.removeFilterChip,
                onClearAllFilters: listingNotifier.clearAllFilters,
              ),
              if (categoriesState.errorMessage != null)
                BuildoraNetworkBanner(
                  message: 'Could not refresh categories.',
                  onRetry: _handleFullRefresh,
                ),
              Expanded(
                child: _RightProductGridPane(
                  scrollController: _rightScrollController,
                  scope: activeScope,
                  listingState: listingState,
                  selectedMain: effectiveMain,
                  selectedChild: selectedChild,
                  selectedProductTypeSlug: _selectedProductTypeSlug,
                  onRefresh: _handleFullRefresh,
                  onClearFilters: () {
                    setState(() => _selectedProductTypeSlug = null);
                    unawaited(listingNotifier.clearAllFilters());
                  },
                  onBrowseMainAll: () => _onSelectMain(effectiveMain),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RightProductGridPane extends ConsumerWidget {
  final ScrollController scrollController;
  final CatalogScopeKey scope;
  final CatalogListingState listingState;
  final MainCategoryNode selectedMain;
  final ChildCategoryNode? selectedChild;
  final String? selectedProductTypeSlug;
  final Future<void> Function() onRefresh;
  final VoidCallback onClearFilters;
  final VoidCallback onBrowseMainAll;

  const _RightProductGridPane({
    required this.scrollController,
    required this.scope,
    required this.listingState,
    required this.selectedMain,
    required this.selectedChild,
    required this.selectedProductTypeSlug,
    required this.onRefresh,
    required this.onClearFilters,
    required this.onBrowseMainAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final freeThreshold =
        ref.watch(appShellProvider.select((s) => s.freeDeliveryThreshold));

    final selectedTitle = selectedChild?.name ?? selectedMain.name;
    final parentTitle = selectedChild != null ? selectedMain.name : null;
    final description =
        selectedChild?.description ?? selectedMain.description;
    final headerCount = !listingState.isLoadingProducts &&
            listingState.productsError == null
        ? listingState.pagination.total
        : (selectedChild?.productCount ?? selectedMain.productCount);

    return LayoutBuilder(
      builder: (context, constraints) {
        final rightWidth = constraints.maxWidth;
        final crossAxisCount = rightWidth >= 660
            ? 3
            : rightWidth < 255
                ? 1
                : 2;
        final horizontalPad = rightWidth < 280 ? 8.0 : AppSpacing.sm;
        final gridGap = rightWidth < 280 ? 6.0 : AppSpacing.sm;
        final cardWidth = (rightWidth -
                horizontalPad * 2 -
                (crossAxisCount - 1) * gridGap) /
            crossAxisCount;
        final baseExtent = BuildoraProductCard.preferredGridExtent(
          cardWidth: cardWidth,
          textScale: MediaQuery.textScalerOf(context).scale(1.0),
        );
        final cardExtent = cardWidth < 145 ? baseExtent + 12.0 : baseExtent;

        final headerSliver = SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            AppSpacing.sm,
            horizontalPad,
            AppSpacing.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: CategorySelectedHeaderStrip(
              title: selectedTitle,
              parentTitle: parentTitle,
              description: description,
              itemCount: headerCount > 0 ? headerCount : null,
            ),
          ),
        );

        if (listingState.isLoadingProducts && listingState.products.isEmpty) {
          return CustomScrollView(
            slivers: [
              headerSliver,
              SliverPadding(
                padding: EdgeInsets.all(horizontalPad),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: gridGap,
                    crossAxisSpacing: gridGap,
                    mainAxisExtent: cardExtent,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, __) => const ProductCardSkeleton(),
                    childCount: 6,
                  ),
                ),
              ),
            ],
          );
        }

        if (listingState.productsError != null &&
            listingState.products.isEmpty) {
          return CustomScrollView(
            slivers: [
              headerSliver,
              SliverFillRemaining(
                hasScrollBody: false,
                child: BuildoraErrorState(
                  message: 'Unable to load products right now.',
                  onRetry: () => ref
                      .read(cachedCatalogListingProvider(scope).notifier)
                      .loadInitial(forceRefresh: true),
                ),
              ),
            ],
          );
        }

        if (listingState.products.isEmpty) {
          final hasActiveFilters = listingState.filters.hasAnyFilter ||
              (selectedProductTypeSlug != null &&
                  selectedProductTypeSlug!.isNotEmpty);
          return CustomScrollView(
            slivers: [
              headerSliver,
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BuildoraEmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: hasActiveFilters
                              ? 'No Matching Products'
                              : 'No Products in $selectedTitle',
                          subtitle: hasActiveFilters
                              ? 'Try clearing filters or selecting another product type.'
                              : 'Products will appear here automatically once active in our catalogue.',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (hasActiveFilters)
                          SizedBox(
                            width: 190,
                            child: BuildoraPrimaryButton(
                              key: const Key('cat_empty_clear_filters'),
                              label: 'Clear All Filters',
                              onPressed: onClearFilters,
                            ),
                          )
                        else if (selectedChild != null)
                          SizedBox(
                            width: 190,
                            child: BuildoraOutlinedButton(
                              key: const Key('cat_empty_browse_main'),
                              label: 'View All ${selectedMain.name}',
                              onPressed: onBrowseMainAll,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final pag = listingState.pagination;
        return RefreshIndicator(
          onRefresh: onRefresh,
          color: AppColors.brandBlue800,
          child: CustomScrollView(
            key: const Key('category_right_products_scroll'),
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              headerSliver,
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppSpacing.xs,
                  horizontalPad,
                  AppSpacing.md,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: gridGap,
                    crossAxisSpacing: gridGap,
                    mainAxisExtent: cardExtent,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final product = listingState.products[index];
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
                        key: Key('category_product_card_${product.id}'),
                        name: product.name,
                        brand: product.brand.isNotEmpty ? product.brand : null,
                        imageUrl: product.imageUrl,
                        imageUrls: product.imageUrls,
                        sellingPrice: product.price,
                        mrp: product.mrp,
                        discountPercent:
                            product.discount > 0 ? product.discount : null,
                        unit: product.unit.isNotEmpty ? product.unit : 'unit',
                        availableStock: effectiveStock,
                        isAsap60: product.isAsap60,
                        isWishlisted: wishlistState.contains(product.id),
                        isWishlistLoading:
                            wishlistState.isPending(product.id),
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
                          fallbackRoute:
                              '/categories/${Uri.encodeComponent(selectedMain.slug)}',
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
                            unit: product.unit.isNotEmpty ? product.unit : 'unit',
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
                    childCount: listingState.products.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  child: Column(
                    children: [
                      if (pag.isLoadingMore)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.brandBlue800,
                              ),
                            ),
                          ),
                        )
                      else if (pag.loadMoreError != null)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: BuildoraOutlinedButton(
                            label: 'Retry Loading More',
                            onPressed: () => ref
                                .read(cachedCatalogListingProvider(scope)
                                    .notifier)
                                .loadNextPage(),
                          ),
                        )
                      else if (!pag.hasMore &&
                          listingState.products.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Text(
                            'Showing all ${listingState.products.length} products',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _UnavailableCategoryView extends StatelessWidget {
  final String slugOrId;
  final String message;
  final VoidCallback onBrowseCategories;
  final VoidCallback onRetry;

  const _UnavailableCategoryView({
    required this.slugOrId,
    required this.message,
    required this.onBrowseCategories,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BuildoraEmptyState(
              icon: Icons.visibility_off_outlined,
              title: 'Category Unavailable',
              subtitle: message.isNotEmpty
                  ? message
                  : 'Category "$slugOrId" is currently inactive or unavailable.',
            ),
            const SizedBox(height: AppSpacing.md),
            BuildoraPrimaryButton(
              label: 'Browse All Categories',
              onPressed: onBrowseCategories,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextButton(
              label: 'Try Again',
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
