import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../../search/presentation/providers/search_providers.dart';
import '../../data/datasources/filter_remote_datasource.dart';
import '../../data/repositories/filter_repository_impl.dart';
import '../../domain/entities/filter_entities.dart';
import '../../domain/repositories/filter_repository.dart';

final filterRemoteDataSourceProvider = Provider<FilterRemoteDataSource>((ref) {
  return FilterRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final filterRepositoryProvider = Provider<FilterRepository>((ref) {
  return FilterRepositoryImpl(
    remoteDataSource: ref.watch(filterRemoteDataSourceProvider),
  );
});

/// Scope key isolating active filter, sort & pagination state per category/search destination.
@immutable
class CatalogScopeKey {
  final String? mainCategorySlug;
  final String? categorySlug;
  final String? productTypeSlug;
  final String? initialBrand;
  final String? searchQuery;
  final bool newLaunchOnly;
  final bool dealsOnly;
  final String? collectionSlug;
  final String? displayTitle;

  const CatalogScopeKey({
    this.mainCategorySlug,
    this.categorySlug,
    this.productTypeSlug,
    this.initialBrand,
    this.searchQuery,
    this.newLaunchOnly = false,
    this.dealsOnly = false,
    this.collectionSlug,
    this.displayTitle,
  });

  ActiveCatalogFilters toInitialFilters() {
    return ActiveCatalogFilters(
      mainCategorySlug: mainCategorySlug,
      categorySlug: categorySlug,
      productTypeSlug: productTypeSlug,
      selectedBrands: (initialBrand != null && initialBrand!.trim().isNotEmpty)
          ? [initialBrand!.trim()]
          : const [],
      searchQuery: searchQuery,
      newLaunchOnly: newLaunchOnly,
      dealsOnly: dealsOnly,
      collectionSlug: collectionSlug,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CatalogScopeKey &&
        other.mainCategorySlug == mainCategorySlug &&
        other.categorySlug == categorySlug &&
        other.productTypeSlug == productTypeSlug &&
        other.initialBrand == initialBrand &&
        other.searchQuery == searchQuery &&
        other.newLaunchOnly == newLaunchOnly &&
        other.dealsOnly == dealsOnly &&
        other.collectionSlug == collectionSlug;
  }

  @override
  int get hashCode => Object.hash(
        mainCategorySlug,
        categorySlug,
        productTypeSlug,
        initialBrand,
        searchQuery,
        newLaunchOnly,
        dealsOnly,
        collectionSlug,
      );
}

class PaginationState {
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoadingMore;
  final String? loadMoreError;

  const PaginationState({
    this.page = 1,
    this.limit = 12,
    this.total = 0,
    this.totalPages = 1,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  bool get hasMore => page < totalPages;
}

/// Complete immutable state for a Search Results or Category Listing page.
class CatalogListingState {
  final ActiveCatalogFilters filters;
  final FilterConfigurationResult? filterConfig;
  final List<CatalogProductItem> products;
  final PaginationState pagination;
  final bool isLoadingProducts;
  final bool isLoadingFilters;
  final String? productsError;
  final String? filtersError;

  const CatalogListingState({
    required this.filters,
    this.filterConfig,
    this.products = const [],
    this.pagination = const PaginationState(),
    this.isLoadingProducts = false,
    this.isLoadingFilters = false,
    this.productsError,
    this.filtersError,
  });

  List<DynamicFilterDimension> get availableDimensions =>
      filterConfig?.dimensions ?? const [];

  DynamicFilterDimension? get priceDimension => filterConfig?.priceDimension;

  List<ActiveFilterChipItem> get activeChips =>
      filters.toFilterChips(availableDimensions);

  CatalogListingState copyWith({
    ActiveCatalogFilters? filters,
    FilterConfigurationResult? filterConfig,
    List<CatalogProductItem>? products,
    PaginationState? pagination,
    bool? isLoadingProducts,
    bool? isLoadingFilters,
    String? productsError,
    String? filtersError,
    bool clearProductsError = false,
    bool clearFiltersError = false,
  }) {
    return CatalogListingState(
      filters: filters ?? this.filters,
      filterConfig: filterConfig ?? this.filterConfig,
      products: products ?? this.products,
      pagination: pagination ?? this.pagination,
      isLoadingProducts: isLoadingProducts ?? this.isLoadingProducts,
      isLoadingFilters: isLoadingFilters ?? this.isLoadingFilters,
      productsError:
          clearProductsError ? null : (productsError ?? this.productsError),
      filtersError:
          clearFiltersError ? null : (filtersError ?? this.filtersError),
    );
  }
}

/// Manages product listing, dynamic Admin filter configuration, active filters,
/// backend sorting, cancellation tokens, and paginated infinite scrolling.
class CatalogListingController extends Notifier<CatalogListingState> {
  final CatalogScopeKey scope;
  static const int _pageSize = 12;

  CancelToken? _productsCancelToken;
  CancelToken? _filtersCancelToken;
  int _requestEpoch = 0;

  CatalogListingController(this.scope);

  @override
  CatalogListingState build() {
    ref.onDispose(() {
      _productsCancelToken?.cancel('CatalogListingController disposed');
      _filtersCancelToken?.cancel('CatalogListingController disposed');
    });
    Future.microtask(() => loadInitial());
    return CatalogListingState(
      filters: scope.toInitialFilters(),
      isLoadingProducts: true,
      isLoadingFilters: true,
    );
  }

  Future<void> loadInitial({bool forceRefresh = false}) async {
    if (forceRefresh) {
      ref.read(filterRepositoryProvider).clearCache();
    }
    await _reloadResultsAndFilters(
      filters: state.filters,
      forceRefreshFilters: forceRefresh,
    );
  }

  Future<void> applyFilters(ActiveCatalogFilters updatedFilters) async {
    await _reloadResultsAndFilters(
      filters: updatedFilters,
      forceRefreshFilters: false,
    );
  }

  Future<void> clearAllFilters() async {
    final reset = state.filters.clearAllFilters();
    await _reloadResultsAndFilters(
      filters: reset,
      forceRefreshFilters: false,
    );
  }

  Future<void> removeFilterChip(ActiveFilterChipItem chip) async {
    final current = state.filters;
    ActiveCatalogFilters next;
    switch (chip.kind) {
      case ActiveChipKind.childCategory:
        next = current.copyWith(
          selectedChildCategories: current.selectedChildCategories
              .where((v) => v != chip.value)
              .toList(),
        );
        break;
      case ActiveChipKind.brand:
        next = current.copyWith(
          selectedBrands:
              current.selectedBrands.where((v) => v != chip.value).toList(),
        );
        break;
      case ActiveChipKind.subcategory:
        next = current.copyWith(
          selectedSubcategories: current.selectedSubcategories
              .where((v) => v != chip.value)
              .toList(),
        );
        break;
      case ActiveChipKind.price:
        next = current.copyWith(clearMinPrice: true, clearMaxPrice: true);
        break;
      case ActiveChipKind.inStock:
        next = current.copyWith(inStockOnly: false);
        break;
      case ActiveChipKind.asap60:
        next = current.copyWith(asapOnly: false);
        break;
      case ActiveChipKind.specification:
        final nextSpecs =
            Map<String, List<String>>.from(current.specifications);
        final list = List<String>.from(nextSpecs[chip.key] ?? const [])
          ..remove(chip.value);
        if (list.isEmpty) {
          nextSpecs.remove(chip.key);
        } else {
          nextSpecs[chip.key] = list;
        }
        next = current.copyWith(specifications: nextSpecs);
        break;
    }
    await applyFilters(next);
  }

  Future<void> updateSort(CatalogSortOption sortOption) async {
    if (sortOption == state.filters.sortBy) return;
    final next = state.filters.copyWith(sortBy: sortOption);
    await _reloadResultsAndFilters(
      filters: next,
      refreshFilters: false,
    );
  }

  Future<void> updateSearchQuery(String query) async {
    final clean = query.trim();
    if (clean == (state.filters.searchQuery ?? '').trim()) return;
    final next = state.filters.copyWith(searchQuery: clean);
    await _reloadResultsAndFilters(
      filters: next,
      forceRefreshFilters: false,
    );
  }

  Future<void> loadNextPage() async {
    final pag = state.pagination;
    if (state.isLoadingProducts || pag.isLoadingMore || !pag.hasMore) return;

    final nextPage = pag.page + 1;
    final epoch = _requestEpoch;
    final token = CancelToken();
    _productsCancelToken = token;

    state = state.copyWith(
      pagination: PaginationState(
        page: pag.page,
        limit: pag.limit,
        total: pag.total,
        totalPages: pag.totalPages,
        isLoadingMore: true,
        loadMoreError: null,
      ),
    );

    try {
      final res =
          await ref.read(searchRepositoryProvider).searchAndFilterProducts(
                filters: state.filters,
                page: nextPage,
                limit: _pageSize,
                cancelToken: token,
              );
      if (token.isCancelled || epoch != _requestEpoch) return;

      // Deduplicate IDs strictly across pages.
      final seenIds = state.products.map((p) => p.id).toSet();
      final appended = <CatalogProductItem>[
        ...state.products,
        ...res.items.where((p) => seenIds.add(p.id)),
      ];

      state = state.copyWith(
        products: appended,
        pagination: PaginationState(
          page: res.page,
          limit: res.limit,
          total: res.total,
          totalPages: res.totalPages,
          isLoadingMore: false,
          loadMoreError: null,
        ),
      );
    } catch (e) {
      if (token.isCancelled || epoch != _requestEpoch) return;
      state = state.copyWith(
        pagination: PaginationState(
          page: pag.page,
          limit: pag.limit,
          total: pag.total,
          totalPages: pag.totalPages,
          isLoadingMore: false,
          loadMoreError: e.toString(),
        ),
      );
    }
  }

  Future<void> _reloadResultsAndFilters({
    required ActiveCatalogFilters filters,
    bool refreshFilters = true,
    bool forceRefreshFilters = false,
  }) async {
    _productsCancelToken?.cancel('Superseded listing request');
    if (refreshFilters) {
      _filtersCancelToken?.cancel('Superseded filters request');
    }

    final epoch = ++_requestEpoch;
    final prodToken = CancelToken();
    final filterToken = CancelToken();
    _productsCancelToken = prodToken;
    if (refreshFilters) _filtersCancelToken = filterToken;

    state = state.copyWith(
      filters: filters,
      isLoadingProducts: true,
      isLoadingFilters: refreshFilters ? true : state.isLoadingFilters,
      clearProductsError: true,
      clearFiltersError: refreshFilters,
    );

    final productsFuture =
        ref.read(searchRepositoryProvider).searchAndFilterProducts(
              filters: filters,
              page: 1,
              limit: _pageSize,
              cancelToken: prodToken,
            );

    final filtersFuture = refreshFilters
        ? ref.read(filterRepositoryProvider).loadFilters(
              contextFilters: filters,
              forceRefresh: forceRefreshFilters,
              cancelToken: filterToken,
            )
        : Future.value(state.filterConfig);

    // Execute both independently so a partial filter failure preserves product results (and vice-versa).
    await Future.wait([
      productsFuture.then((res) {
        if (prodToken.isCancelled || epoch != _requestEpoch) return;
        state = state.copyWith(
          products: res.items,
          pagination: PaginationState(
            page: res.page,
            limit: res.limit,
            total: res.total,
            totalPages: res.totalPages,
            isLoadingMore: false,
          ),
          isLoadingProducts: false,
          clearProductsError: true,
        );
      }).catchError((Object e) {
        if (prodToken.isCancelled || epoch != _requestEpoch) return;
        state = state.copyWith(
          isLoadingProducts: false,
          productsError: e.toString(),
        );
      }),
      filtersFuture.then((cfg) {
        if (!refreshFilters ||
            filterToken.isCancelled ||
            epoch != _requestEpoch) {
          return;
        }
        state = state.copyWith(
          filterConfig: cfg,
          isLoadingFilters: false,
          clearFiltersError: true,
        );
      }).catchError((Object e) {
        if (!refreshFilters ||
            filterToken.isCancelled ||
            epoch != _requestEpoch) {
          return;
        }
        state = state.copyWith(
          isLoadingFilters: false,
          filtersError: e.toString(),
        );
      }),
    ]);
  }
}

final catalogListingProvider = NotifierProvider.autoDispose
    .family<CatalogListingController, CatalogListingState, CatalogScopeKey>(
  CatalogListingController.new,
);

/// Kept-alive listing cache keyed by [CatalogScopeKey] for smooth split-pane
/// category switching without losing loaded products, filters, or scroll state.
final cachedCatalogListingProvider = NotifierProvider.family<
    CatalogListingController, CatalogListingState, CatalogScopeKey>(
  CatalogListingController.new,
);

/// Dynamic filter dimensions synced from `/api/v1/filters` for [scope].
final filterConfigurationProvider =
    Provider.autoDispose.family<FilterConfigurationResult?, CatalogScopeKey>(
  (ref, scope) => ref.watch(catalogListingProvider(scope)).filterConfig,
);

/// Currently active filters for [scope].
final selectedFiltersProvider =
    Provider.autoDispose.family<ActiveCatalogFilters, CatalogScopeKey>(
  (ref, scope) => ref.watch(catalogListingProvider(scope)).filters,
);

/// Active `(minPrice, maxPrice)` selection + backend boundary range for [scope].
final priceRangeProvider = Provider.autoDispose.family<
    ({
      double? minPrice,
      double? maxPrice,
      double? boundaryMin,
      double? boundaryMax
    }),
    CatalogScopeKey>(
  (ref, scope) {
    final s = ref.watch(catalogListingProvider(scope));
    final dim = s.priceDimension;
    return (
      minPrice: s.filters.minPrice,
      maxPrice: s.filters.maxPrice,
      boundaryMin: dim?.minPriceBoundary,
      boundaryMax: dim?.maxPriceBoundary,
    );
  },
);

/// Active backend sort option for [scope].
final sortingProvider =
    Provider.autoDispose.family<CatalogSortOption, CatalogScopeKey>(
  (ref, scope) => ref.watch(catalogListingProvider(scope)).filters.sortBy,
);

/// Active pagination metadata for [scope].
final paginationProvider =
    Provider.autoDispose.family<PaginationState, CatalogScopeKey>(
  (ref, scope) => ref.watch(catalogListingProvider(scope)).pagination,
);

/// Active paginated products & summary alias matching Section 13 naming.
final searchResultsProvider =
    Provider.autoDispose.family<CatalogListingState, CatalogScopeKey>(
  (ref, scope) => ref.watch(catalogListingProvider(scope)),
);
