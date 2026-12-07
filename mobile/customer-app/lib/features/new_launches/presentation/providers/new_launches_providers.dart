import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../../filters/presentation/providers/filter_providers.dart';
import '../../../home/domain/entities/home_entities.dart';
import '../../data/datasources/new_launches_remote_datasource.dart';
import '../../data/repositories/new_launches_repository_impl.dart';
import '../../domain/entities/new_launch_entities.dart';
import '../../domain/repositories/new_launches_repository.dart';

final newLaunchesRemoteDataSourceProvider =
    Provider<NewLaunchesRemoteDataSource>((ref) {
  return NewLaunchesRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final newLaunchesRepositoryProvider = Provider<NewLaunchesRepository>((ref) {
  return NewLaunchesRepositoryImpl(
    remoteDataSource: ref.watch(newLaunchesRemoteDataSourceProvider),
  );
});

/// Builds a usable [FilterConfigurationResult] for [FilterBottomSheet] from either
/// `/api/v1/filters`, collection-level `filterConfigs`, or derived product catalog facets.
FilterConfigurationResult buildNewLaunchFilterConfig(
  List<HomeProduct> products, {
  List<DynamicFilterDimension> apiDimensions = const [],
  FilterConfigurationResult? remoteConfig,
  List<String> extraBrands = const [],
}) {
  if (remoteConfig != null && remoteConfig.dimensions.isNotEmpty) {
    return remoteConfig;
  }

  final dims = <DynamicFilterDimension>[...apiDimensions];
  final hasBrandDim = dims.any((d) => d.id.toLowerCase() == 'brand');
  if (!hasBrandDim) {
    final brandCounts = <String, int>{};
    for (final b in extraBrands) {
      final clean = b.trim();
      if (clean.isNotEmpty) brandCounts.putIfAbsent(clean, () => 0);
    }
    for (final p in products) {
      final b = p.brand.trim();
      if (b.isNotEmpty) {
        brandCounts[b] = (brandCounts[b] ?? 0) + 1;
      }
    }
    if (brandCounts.isNotEmpty) {
      final sortedBrands = brandCounts.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      dims.add(
        DynamicFilterDimension(
          id: 'brand',
          name: 'Brand',
          type: FilterDimensionType.checkbox,
          selectionMode: FilterSelectionMode.multi,
          options: [
            for (final b in sortedBrands)
              FilterOptionItem(
                value: b,
                label: b,
                count: brandCounts[b] == 0 ? null : brandCounts[b],
              ),
          ],
          sortOrder: 1,
        ),
      );
    }
  }

  final hasPriceDim = dims.any(
    (d) => d.type == FilterDimensionType.range || d.id.toLowerCase() == 'price',
  );
  if (!hasPriceDim && products.isNotEmpty) {
    var minP = products.first.price;
    var maxP = products.first.price;
    for (final p in products) {
      if (p.price < minP) minP = p.price;
      if (p.price > maxP) maxP = p.price;
    }
    if (maxP > minP) {
      dims.add(
        DynamicFilterDimension(
          id: 'price',
          name: 'Price Range',
          type: FilterDimensionType.range,
          minPriceBoundary: minP.floorToDouble(),
          maxPriceBoundary: maxP.ceilToDouble(),
          sortOrder: 99,
        ),
      );
    }
  }

  return FilterConfigurationResult(
    dimensions: dims,
    hasFilterConfiguration: dims.isNotEmpty,
    filterConfigVersion: 1,
    totalMatchingProducts: products.length,
    fetchedAt: DateTime.now(),
  );
}

/// Applies local search, facet, stock/speed, price range, and sort parity rules
/// aligned with Website `NewLaunchesPage.tsx`.
List<HomeProduct> applyNewLaunchFiltersAndSort(
  List<HomeProduct> source,
  ActiveCatalogFilters filters, {
  String searchQuery = '',
  bool filterByBrandLocally = true,
}) {
  final q = searchQuery.trim().toLowerCase();
  final brandSet = filters.selectedBrands
      .map((b) => b.trim().toLowerCase())
      .where((b) => b.isNotEmpty)
      .toSet();

  var result = source.where((p) {
    if (q.isNotEmpty) {
      final hay = [
        p.name,
        p.brand,
        p.categoryName,
        p.specSubtitle,
        p.unit,
      ].join(' ').toLowerCase();
      if (!hay.contains(q)) return false;
    }

    if (filterByBrandLocally && brandSet.isNotEmpty) {
      if (!brandSet.contains(p.brand.trim().toLowerCase())) return false;
    }

    if (filters.inStockOnly && (!p.inStock || p.availableStock <= 0)) {
      return false;
    }

    if (filters.asapOnly && !p.isAsap60) {
      return false;
    }

    if (filters.minPrice != null && p.price < filters.minPrice!) {
      return false;
    }

    if (filters.maxPrice != null && p.price > filters.maxPrice!) {
      return false;
    }

    if (filters.specifications.isNotEmpty) {
      final specHay = [
        p.name,
        p.specSubtitle,
        p.unit,
        p.categoryName,
        p.brand,
      ].join(' ').toLowerCase();
      for (final vals in filters.specifications.values) {
        if (vals.isEmpty) continue;
        final matchedAny = vals.any(
          (v) => specHay.contains(v.trim().toLowerCase()),
        );
        if (!matchedAny) return false;
      }
    }

    return true;
  }).toList();

  switch (filters.sortBy) {
    case CatalogSortOption.priceLowToHigh:
      result.sort((a, b) => a.price.compareTo(b.price));
      break;
    case CatalogSortOption.priceHighToLow:
      result.sort((a, b) => b.price.compareTo(a.price));
      break;
    case CatalogSortOption.discount:
      result.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
      break;
    case CatalogSortOption.rating:
      result.sort((a, b) => b.rating.compareTo(a.rating));
      break;
    case CatalogSortOption.latest:
      result.sort((a, b) {
        if (a.isNewLaunch && !b.isNewLaunch) return -1;
        if (!a.isNewLaunch && b.isNewLaunch) return 1;
        return 0;
      });
      break;
    case CatalogSortOption.relevance:
      break;
  }

  return result;
}

class NewLaunchesState {
  final bool isLoading;
  final String? errorMessage;
  final NewLaunchesOverviewData data;
  final String searchQuery;
  final ActiveCatalogFilters activeFilters;
  final FilterConfigurationResult? filterConfig;

  const NewLaunchesState({
    this.isLoading = false,
    this.errorMessage,
    this.data = const NewLaunchesOverviewData(),
    this.searchQuery = '',
    this.activeFilters = const ActiveCatalogFilters(newLaunchOnly: true),
    this.filterConfig,
  });

  List<HomeProduct> get filteredProducts => applyNewLaunchFiltersAndSort(
        data.products,
        activeFilters,
        searchQuery: searchQuery,
      );

  NewLaunchesState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    NewLaunchesOverviewData? data,
    String? searchQuery,
    ActiveCatalogFilters? activeFilters,
    FilterConfigurationResult? filterConfig,
  }) {
    return NewLaunchesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      data: data ?? this.data,
      searchQuery: searchQuery ?? this.searchQuery,
      activeFilters: activeFilters ?? this.activeFilters,
      filterConfig: filterConfig ?? this.filterConfig,
    );
  }
}

class NewLaunchesNotifier extends Notifier<NewLaunchesState> {
  @override
  NewLaunchesState build() => const NewLaunchesState();

  Future<void> loadOverview({bool forceRefresh = false}) async {
    if (state.isLoading && !forceRefresh) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res =
          await ref.read(newLaunchesRepositoryProvider).fetchNewLaunches();
      final config = buildNewLaunchFilterConfig(res.products);
      state = state.copyWith(
        isLoading: false,
        data: res,
        filterConfig: config,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Refreshes remote `/filters` dimensions when user opens the filter sheet.
  Future<FilterConfigurationResult?> resolveFilterConfig() async {
    try {
      final remoteConfig = await ref
          .read(filterRepositoryProvider)
          .loadFilters(
            contextFilters: const ActiveCatalogFilters(newLaunchOnly: true),
          )
          .timeout(const Duration(seconds: 4));
      final merged = buildNewLaunchFilterConfig(
        state.data.products,
        remoteConfig: remoteConfig,
      );
      state = state.copyWith(filterConfig: merged);
      return merged;
    } catch (_) {
      return state.filterConfig;
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void applyFilters(ActiveCatalogFilters next) {
    state = state.copyWith(activeFilters: next);
  }

  void setSortOption(CatalogSortOption sortOption) {
    state = state.copyWith(
      activeFilters: state.activeFilters.copyWith(sortBy: sortOption),
    );
  }

  void toggleInStockOnly() {
    state = state.copyWith(
      activeFilters: state.activeFilters.copyWith(
        inStockOnly: !state.activeFilters.inStockOnly,
      ),
    );
  }

  void toggleAsapOnly() {
    state = state.copyWith(
      activeFilters: state.activeFilters.copyWith(
        asapOnly: !state.activeFilters.asapOnly,
      ),
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      activeFilters: const ActiveCatalogFilters(newLaunchOnly: true),
    );
  }
}

final newLaunchesProvider =
    NotifierProvider<NewLaunchesNotifier, NewLaunchesState>(
  NewLaunchesNotifier.new,
);

/// State for interactive New Launch collection detail screen (filters, sort, pagination).
class NewLaunchCollectionViewState {
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final NewLaunchCollection? collection;
  final List<NewLaunchCollection> collections;
  final List<NewLaunchShortcut> shortcuts;
  final NewLaunchShortcut? activeShortcut;
  final String? selectedShortcutSlug;
  final List<String> selectedBrands;
  final List<String> availableBrands;
  final String searchQuery;
  final String sortBy;
  final List<HomeProduct> rawProducts;
  final List<HomeProduct> products;
  final int allCollectionProductsCount;
  final int page;
  final int totalPages;
  final bool hasMore;
  final ActiveCatalogFilters activeFilters;
  final FilterConfigurationResult? filterConfig;

  const NewLaunchCollectionViewState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.collection,
    this.collections = const [],
    this.shortcuts = const [],
    this.activeShortcut,
    this.selectedShortcutSlug,
    this.selectedBrands = const [],
    this.availableBrands = const [],
    this.searchQuery = '',
    this.sortBy = 'relevance',
    this.rawProducts = const [],
    this.products = const [],
    this.allCollectionProductsCount = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
    this.activeFilters = const ActiveCatalogFilters(newLaunchOnly: true),
    this.filterConfig,
  });

  NewLaunchCollectionViewState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    NewLaunchCollection? collection,
    List<NewLaunchCollection>? collections,
    List<NewLaunchShortcut>? shortcuts,
    NewLaunchShortcut? activeShortcut,
    bool clearActiveShortcut = false,
    String? selectedShortcutSlug,
    bool clearShortcut = false,
    List<String>? selectedBrands,
    List<String>? availableBrands,
    String? searchQuery,
    String? sortBy,
    List<HomeProduct>? rawProducts,
    List<HomeProduct>? products,
    int? allCollectionProductsCount,
    int? page,
    int? totalPages,
    bool? hasMore,
    ActiveCatalogFilters? activeFilters,
    FilterConfigurationResult? filterConfig,
  }) {
    return NewLaunchCollectionViewState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      collection: collection ?? this.collection,
      collections: collections ?? this.collections,
      shortcuts: shortcuts ?? this.shortcuts,
      activeShortcut:
          clearActiveShortcut ? null : (activeShortcut ?? this.activeShortcut),
      selectedShortcutSlug: clearShortcut
          ? null
          : (selectedShortcutSlug ?? this.selectedShortcutSlug),
      selectedBrands: selectedBrands ?? this.selectedBrands,
      availableBrands: availableBrands ?? this.availableBrands,
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
      rawProducts: rawProducts ?? this.rawProducts,
      products: products ?? this.products,
      allCollectionProductsCount:
          allCollectionProductsCount ?? this.allCollectionProductsCount,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasMore: hasMore ?? this.hasMore,
      activeFilters: activeFilters ?? this.activeFilters,
      filterConfig: filterConfig ?? this.filterConfig,
    );
  }
}

class NewLaunchCollectionDetailNotifier
    extends Notifier<NewLaunchCollectionViewState> {
  final String slug;
  bool _initialChildApplied = false;

  NewLaunchCollectionDetailNotifier(this.slug);

  @override
  NewLaunchCollectionViewState build() {
    Future.microtask(() => load(reset: true));
    return const NewLaunchCollectionViewState(isLoading: true);
  }

  /// Applies a route-supplied `:childSlug` or `?child=` parameter cleanly once.
  void setInitialChildSlugIfNeeded(String? childSlug) {
    if (_initialChildApplied) return;
    _initialChildApplied = true;
    final clean = (childSlug ?? '').trim();
    if (clean.isEmpty || clean == state.selectedShortcutSlug) return;
    state = state.copyWith(selectedShortcutSlug: clean);
  }

  Future<void> load({bool reset = false}) async {
    if (reset) {
      state = state.copyWith(isLoading: true, clearError: true, page: 1);
    } else {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final res =
          await ref.read(newLaunchesRepositoryProvider).fetchCollectionBySlug(
                slug: slug,
                childSlug: state.selectedShortcutSlug,
                search: state.searchQuery,
                brands: state.selectedBrands,
                minPrice: state.activeFilters.minPrice,
                maxPrice: state.activeFilters.maxPrice,
                sort: state.sortBy,
                page: 1,
                limit: 20,
              );

      NewLaunchShortcut? resolvedActive = res.activeShortcut;
      if (resolvedActive == null && state.selectedShortcutSlug != null) {
        final target = state.selectedShortcutSlug!.trim().toLowerCase();
        for (final s in res.shortcuts) {
          if (s.slug.toLowerCase() == target ||
              (s.childCategorySlug ?? '').toLowerCase() == target) {
            resolvedActive = s;
            break;
          }
        }
      }

      final config = buildNewLaunchFilterConfig(
        res.products,
        apiDimensions: res.filterDimensions,
        extraBrands: res.availableBrands,
      );

      final visible = applyNewLaunchFiltersAndSort(
        res.products,
        state.activeFilters,
        searchQuery: state.searchQuery,
        filterByBrandLocally: false,
      );

      state = state.copyWith(
        isLoading: false,
        collection: res.collection,
        collections: res.collections,
        shortcuts: res.shortcuts,
        activeShortcut: resolvedActive,
        clearActiveShortcut: resolvedActive == null,
        availableBrands: res.availableBrands,
        rawProducts: res.products,
        products: visible,
        allCollectionProductsCount: res.allCollectionProductsCount,
        page: res.page,
        totalPages: res.totalPages,
        hasMore: res.hasMore,
        filterConfig: config,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Lazily refreshes remote `/filters` dimensions when user opens filters.
  Future<FilterConfigurationResult?> resolveFilterConfig() async {
    try {
      final remoteConfig = await ref
          .read(filterRepositoryProvider)
          .loadFilters(
            contextFilters: ActiveCatalogFilters(
              newLaunchOnly: true,
              categorySlug: state.activeShortcut?.childCategorySlug ??
                  state.selectedShortcutSlug,
              mainCategorySlug: state.activeShortcut?.categoryGroupSlug,
            ),
          )
          .timeout(const Duration(seconds: 4));
      final merged = buildNewLaunchFilterConfig(
        state.rawProducts,
        remoteConfig: remoteConfig,
        extraBrands: state.availableBrands,
      );
      state = state.copyWith(filterConfig: merged);
      return merged;
    } catch (_) {
      return state.filterConfig;
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = state.page + 1;
      final res =
          await ref.read(newLaunchesRepositoryProvider).fetchCollectionBySlug(
                slug: slug,
                childSlug: state.selectedShortcutSlug,
                search: state.searchQuery,
                brands: state.selectedBrands,
                minPrice: state.activeFilters.minPrice,
                maxPrice: state.activeFilters.maxPrice,
                sort: state.sortBy,
                page: nextPage,
                limit: 20,
              );
      final existingIds = state.rawProducts.map((p) => p.id).toSet();
      final mergedRaw = [
        ...state.rawProducts,
        ...res.products.where((p) => !existingIds.contains(p.id)),
      ];
      final mergedVisible = applyNewLaunchFiltersAndSort(
        mergedRaw,
        state.activeFilters,
        searchQuery: state.searchQuery,
        filterByBrandLocally: false,
      );
      state = state.copyWith(
        isLoadingMore: false,
        rawProducts: mergedRaw,
        products: mergedVisible,
        page: res.page,
        totalPages: res.totalPages,
        hasMore: res.hasMore,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> selectShortcut(String? slugValue) async {
    if (slugValue == null || state.selectedShortcutSlug == slugValue) {
      state = state.copyWith(clearShortcut: true, clearActiveShortcut: true);
    } else {
      state = state.copyWith(selectedShortcutSlug: slugValue);
    }
    await load(reset: true);
  }

  Future<void> toggleBrand(String brand) async {
    final current = List<String>.from(state.selectedBrands);
    if (current.contains(brand)) {
      current.remove(brand);
    } else {
      current.add(brand);
    }
    state = state.copyWith(
      selectedBrands: current,
      activeFilters: state.activeFilters.copyWith(selectedBrands: current),
    );
    await load(reset: true);
  }

  Future<void> setSortBy(String sortBy) async {
    if (state.sortBy == sortBy) return;
    final option = CatalogSortOption.fromApiValue(sortBy);
    state = state.copyWith(
      sortBy: sortBy,
      activeFilters: state.activeFilters.copyWith(sortBy: option),
    );
    await load(reset: true);
  }

  Future<void> setSortOption(CatalogSortOption option) async {
    final apiSort = switch (option) {
      CatalogSortOption.priceLowToHigh => 'price-low',
      CatalogSortOption.priceHighToLow => 'price-high',
      _ => option.apiValue,
    };
    state = state.copyWith(
      sortBy: apiSort,
      activeFilters: state.activeFilters.copyWith(sortBy: option),
    );
    await load(reset: true);
  }

  Future<void> applyFilters(ActiveCatalogFilters next) async {
    final brandsChanged =
        next.selectedBrands.join(',') != state.selectedBrands.join(',') ||
            next.minPrice != state.activeFilters.minPrice ||
            next.maxPrice != state.activeFilters.maxPrice;
    final apiSort = switch (next.sortBy) {
      CatalogSortOption.priceLowToHigh => 'price-low',
      CatalogSortOption.priceHighToLow => 'price-high',
      _ => next.sortBy.apiValue,
    };
    state = state.copyWith(
      selectedBrands: next.selectedBrands,
      sortBy: apiSort,
      activeFilters: next,
    );
    if (brandsChanged) {
      await load(reset: true);
    } else {
      final filtered = applyNewLaunchFiltersAndSort(
        state.rawProducts,
        next,
        searchQuery: state.searchQuery,
        filterByBrandLocally: false,
      );
      state = state.copyWith(products: filtered);
    }
  }

  void toggleInStockOnly() {
    final next = state.activeFilters.copyWith(
      inStockOnly: !state.activeFilters.inStockOnly,
    );
    state = state.copyWith(
      activeFilters: next,
      products: applyNewLaunchFiltersAndSort(
        state.rawProducts,
        next,
        searchQuery: state.searchQuery,
        filterByBrandLocally: false,
      ),
    );
  }

  void toggleAsapOnly() {
    final next = state.activeFilters.copyWith(
      asapOnly: !state.activeFilters.asapOnly,
    );
    state = state.copyWith(
      activeFilters: next,
      products: applyNewLaunchFiltersAndSort(
        state.rawProducts,
        next,
        searchQuery: state.searchQuery,
        filterByBrandLocally: false,
      ),
    );
  }

  Future<void> setSearchQuery(String q) async {
    state = state.copyWith(searchQuery: q.trim());
    await load(reset: true);
  }

  Future<void> clearFilters() async {
    const emptyFilters = ActiveCatalogFilters(newLaunchOnly: true);
    state = state.copyWith(
      clearShortcut: true,
      clearActiveShortcut: true,
      selectedBrands: const [],
      searchQuery: '',
      sortBy: 'relevance',
      activeFilters: emptyFilters,
    );
    await load(reset: true);
  }
}

final newLaunchCollectionDetailProvider = NotifierProvider.autoDispose.family<
    NewLaunchCollectionDetailNotifier, NewLaunchCollectionViewState, String>(
  NewLaunchCollectionDetailNotifier.new,
);
