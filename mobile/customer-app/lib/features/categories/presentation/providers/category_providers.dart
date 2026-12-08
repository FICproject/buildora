import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/categories_remote_datasource.dart';
import '../../data/repositories/categories_repository_impl.dart';
import '../../domain/entities/category_entities.dart';
import '../../domain/repositories/categories_repository.dart';

final categoriesRemoteDataSourceProvider =
    Provider<CategoriesRemoteDataSource>((ref) {
  return CategoriesRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final categoriesRepositoryProvider = Provider<CategoriesRepository>((ref) {
  return CategoriesRepositoryImpl(
    remoteDataSource: ref.watch(categoriesRemoteDataSourceProvider),
  );
});

/// UI state holding active category hierarchy, selected Main Category, and search query.
class CategoriesState {
  final TaxonomyHierarchySnapshot? taxonomy;
  final String? selectedMainCategoryId;
  final String searchQuery;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  const CategoriesState({
    this.taxonomy,
    this.selectedMainCategoryId,
    this.searchQuery = '',
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
  });

  List<MainCategoryNode> get mainCategories =>
      taxonomy?.mainCategories ?? const [];

  MainCategoryNode? get selectedMainCategory {
    final mains = mainCategories;
    if (mains.isEmpty) return null;
    if (selectedMainCategoryId != null && selectedMainCategoryId!.isNotEmpty) {
      for (final m in mains) {
        if (m.id == selectedMainCategoryId) return m;
      }
    }
    return mains.first;
  }

  List<ChildCategoryNode> get activeChildCategories =>
      selectedMainCategory?.childCategories ?? const [];

  bool get hasSearchQuery => searchQuery.trim().isNotEmpty;

  CategoriesState copyWith({
    TaxonomyHierarchySnapshot? taxonomy,
    String? selectedMainCategoryId,
    String? searchQuery,
    bool? isLoading,
    bool? isRefreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CategoriesState(
      taxonomy: taxonomy ?? this.taxonomy,
      selectedMainCategoryId:
          selectedMainCategoryId ?? this.selectedMainCategoryId,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages loading, caching, refreshing, Main Category selection, and search state.
class CategoriesController extends Notifier<CategoriesState> {
  CancelToken? _activeCancelToken;
  Future<void>? _inFlightLoad;

  @override
  CategoriesState build() {
    ref.onDispose(() {
      _activeCancelToken?.cancel('CategoriesController disposed');
    });
    Future.microtask(() => ensureLoaded());
    return const CategoriesState(isLoading: true);
  }

  Future<void> ensureLoaded() async {
    if (state.taxonomy != null && state.errorMessage == null) {
      if (state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
      return;
    }
    if (_inFlightLoad != null) {
      await _inFlightLoad;
      return;
    }
    await load();
  }

  Future<void> load({bool forceRefresh = false}) async {
    _activeCancelToken?.cancel('Superseded categories load');
    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final hasData = state.taxonomy != null && state.mainCategories.isNotEmpty;
    state = state.copyWith(
      isLoading: !hasData,
      isRefreshing: hasData && forceRefresh,
      clearError: true,
    );

    final Future<void> runLoad = () async {
      try {
        final snapshot =
            await ref.read(categoriesRepositoryProvider).loadTaxonomy(
                  forceRefresh: forceRefresh,
                  cancelToken: cancelToken,
                );
        if (cancelToken.isCancelled) return;

        String? nextSelectedId = state.selectedMainCategoryId;
        final stillValid = nextSelectedId != null &&
            snapshot.mainCategories.any((m) => m.id == nextSelectedId);
        if (!stillValid) {
          nextSelectedId = snapshot.mainCategories.isNotEmpty
              ? snapshot.mainCategories.first.id
              : null;
        }

        state = state.copyWith(
          taxonomy: snapshot,
          selectedMainCategoryId: nextSelectedId,
          isLoading: false,
          isRefreshing: false,
          clearError: true,
        );
      } catch (e) {
        if (cancelToken.isCancelled) return;
        state = state.copyWith(
          isLoading: false,
          isRefreshing: false,
          errorMessage: e.toString(),
        );
      }
    }();

    _inFlightLoad = runLoad;
    try {
      await runLoad;
    } finally {
      if (identical(_inFlightLoad, runLoad)) {
        _inFlightLoad = null;
      }
    }
  }

  void selectMainCategory(String mainCategoryId) {
    if (mainCategoryId == state.selectedMainCategoryId) return;
    state = state.copyWith(selectedMainCategoryId: mainCategoryId);
  }

  void updateSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void clearSearch() {
    if (state.searchQuery.isEmpty) return;
    state = state.copyWith(searchQuery: '');
  }
}

final categoriesControllerProvider =
    NotifierProvider<CategoriesController, CategoriesState>(
  CategoriesController.new,
);

/// Active Main Category list ordered by backend `sortOrder` & `name`.
final mainCategoriesProvider = Provider<List<MainCategoryNode>>((ref) {
  return ref.watch(categoriesControllerProvider).mainCategories;
});

/// Currently selected Main Category (preserved across back navigation).
final selectedCategoryProvider = Provider<MainCategoryNode?>((ref) {
  return ref.watch(categoriesControllerProvider).selectedMainCategory;
});

/// Active Child Categories belonging to [selectedCategoryProvider].
final childCategoriesProvider = Provider<List<ChildCategoryNode>>((ref) {
  return ref.watch(categoriesControllerProvider).activeChildCategories;
});

/// Current lightweight category search query string.
final categorySearchQueryProvider = Provider<String>((ref) {
  return ref.watch(categoriesControllerProvider).searchQuery;
});

/// Searches across Main Categories, Child Categories, and Product Types while preserving parent hierarchy.
final categorySearchProvider = Provider<List<CategorySearchHit>>((ref) {
  final state = ref.watch(categoriesControllerProvider);
  final query = state.searchQuery.trim().toLowerCase();
  final snapshot = state.taxonomy;
  if (query.isEmpty || snapshot == null) return const [];

  final hits = <_ScoredSearchHit>[];

  int scoreText(String candidate, String description) {
    final nameLower = candidate.toLowerCase();
    if (nameLower == query) return 0;
    if (nameLower.startsWith(query)) return 1;
    if (nameLower.contains(query)) return 2;
    if (description.toLowerCase().contains(query)) return 3;
    return -1;
  }

  for (final main in snapshot.mainCategories) {
    final score = scoreText(main.name, main.description);
    if (score >= 0) {
      hits.add(
        _ScoredSearchHit(
          score: score,
          hit: CategorySearchHit(
            level: CategoryHierarchyLevel.main,
            id: main.id,
            name: main.name,
            slug: main.slug,
            imageUrl: main.imageUrl,
            productCount: main.productCount,
            mainCategoryId: main.id,
            mainCategorySlug: main.slug,
            mainCategoryName: main.name,
          ),
        ),
      );
    }

    for (final child in main.childCategories) {
      final childScore = scoreText(child.name, child.description);
      if (childScore >= 0) {
        hits.add(
          _ScoredSearchHit(
            score: childScore,
            hit: CategorySearchHit(
              level: CategoryHierarchyLevel.child,
              id: child.id,
              name: child.name,
              slug: child.slug,
              imageUrl: child.imageUrl,
              productCount: child.productCount,
              mainCategoryId: main.id,
              mainCategorySlug: main.slug,
              mainCategoryName: main.name,
              childCategoryId: child.id,
              childCategorySlug: child.slug,
              childCategoryName: child.name,
            ),
          ),
        );
      }

      for (final pt in child.productTypes) {
        final ptScore = scoreText(pt.name, pt.description);
        if (ptScore >= 0) {
          hits.add(
            _ScoredSearchHit(
              score: ptScore,
              hit: CategorySearchHit(
                level: CategoryHierarchyLevel.productType,
                id: pt.id,
                name: pt.name,
                slug: pt.slug,
                imageUrl: child.imageUrl,
                productCount: pt.productCount,
                mainCategoryId: main.id,
                mainCategorySlug: main.slug,
                mainCategoryName: main.name,
                childCategoryId: child.id,
                childCategorySlug: child.slug,
                childCategoryName: child.name,
                productTypeId: pt.id,
                productTypeSlug: pt.slug,
              ),
            ),
          );
        }
      }
    }
  }

  hits.sort((a, b) {
    final scoreCmp = a.score.compareTo(b.score);
    if (scoreCmp != 0) return scoreCmp;
    final levelCmp = a.hit.level.index.compareTo(b.hit.level.index);
    if (levelCmp != 0) return levelCmp;
    return a.hit.name.toLowerCase().compareTo(b.hit.name.toLowerCase());
  });

  return hits.map((e) => e.hit).toList(growable: false);
});

class _ScoredSearchHit {
  final int score;
  final CategorySearchHit hit;

  const _ScoredSearchHit({required this.score, required this.hit});
}

/// Loads `/api/v1/categories/:slug` landing data for either a Main or Child category.
final categoryDetailProvider =
    FutureProvider.autoDispose.family<CategoryDetailResult, String>(
  (ref, slugOrId) async {
    final repo = ref.watch(categoriesRepositoryProvider);
    final cancelToken = CancelToken();
    ref.onDispose(() => cancelToken.cancel('categoryDetailProvider disposed'));
    return repo.loadCategoryDetail(slugOrId, cancelToken: cancelToken);
  },
);

/// Two-level navigation state of the split-pane category sidebar.
enum CategoryLeftNavMode {
  mainSelection,
  childSelection,
}

/// Preserved split-pane category selection state for a route key across back navigation.
class CategorySplitNavSelection {
  final CategoryLeftNavMode leftNavMode;
  final String? selectedMainSlug;
  final String? selectedChildSlug;
  final String? selectedProductTypeSlug;

  const CategorySplitNavSelection({
    required this.leftNavMode,
    this.selectedMainSlug,
    this.selectedChildSlug,
    this.selectedProductTypeSlug,
  });
}

/// In-memory navigation memory keyed by category listing route so returning from
/// Product Details preserves selected main/child category and sidebar level.
class CategorySplitNavMemoryNotifier
    extends Notifier<Map<String, CategorySplitNavSelection>> {
  @override
  Map<String, CategorySplitNavSelection> build() => const {};

  void save(String routeKey, CategorySplitNavSelection selection) {
    state = {...state, routeKey: selection};
  }

  void clearRoute(String routeKey) {
    if (!state.containsKey(routeKey)) return;
    final next = Map<String, CategorySplitNavSelection>.from(state);
    next.remove(routeKey);
    state = next;
  }
}

final categorySplitNavMemoryProvider = NotifierProvider<
    CategorySplitNavMemoryNotifier, Map<String, CategorySplitNavSelection>>(
  CategorySplitNavMemoryNotifier.new,
);
