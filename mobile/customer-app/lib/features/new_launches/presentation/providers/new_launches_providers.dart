import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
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

class NewLaunchesState {
  final bool isLoading;
  final String? errorMessage;
  final NewLaunchesOverviewData data;

  const NewLaunchesState({
    this.isLoading = false,
    this.errorMessage,
    this.data = const NewLaunchesOverviewData(),
  });

  NewLaunchesState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    NewLaunchesOverviewData? data,
  }) {
    return NewLaunchesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      data: data ?? this.data,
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
      state = state.copyWith(isLoading: false, data: res, clearError: true);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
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
  final List<NewLaunchShortcut> shortcuts;
  final String? selectedShortcutSlug;
  final List<String> selectedBrands;
  final List<String> availableBrands;
  final String searchQuery;
  final String sortBy;
  final List<HomeProduct> products;
  final int allCollectionProductsCount;
  final int page;
  final int totalPages;
  final bool hasMore;

  const NewLaunchCollectionViewState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.collection,
    this.shortcuts = const [],
    this.selectedShortcutSlug,
    this.selectedBrands = const [],
    this.availableBrands = const [],
    this.searchQuery = '',
    this.sortBy = 'relevance',
    this.products = const [],
    this.allCollectionProductsCount = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
  });

  NewLaunchCollectionViewState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    NewLaunchCollection? collection,
    List<NewLaunchShortcut>? shortcuts,
    String? selectedShortcutSlug,
    bool clearShortcut = false,
    List<String>? selectedBrands,
    List<String>? availableBrands,
    String? searchQuery,
    String? sortBy,
    List<HomeProduct>? products,
    int? allCollectionProductsCount,
    int? page,
    int? totalPages,
    bool? hasMore,
  }) {
    return NewLaunchCollectionViewState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      collection: collection ?? this.collection,
      shortcuts: shortcuts ?? this.shortcuts,
      selectedShortcutSlug: clearShortcut
          ? null
          : (selectedShortcutSlug ?? this.selectedShortcutSlug),
      selectedBrands: selectedBrands ?? this.selectedBrands,
      availableBrands: availableBrands ?? this.availableBrands,
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
      products: products ?? this.products,
      allCollectionProductsCount:
          allCollectionProductsCount ?? this.allCollectionProductsCount,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

class NewLaunchCollectionDetailNotifier
    extends Notifier<NewLaunchCollectionViewState> {
  final String slug;

  NewLaunchCollectionDetailNotifier(this.slug);

  @override
  NewLaunchCollectionViewState build() {
    Future.microtask(() => load(reset: true));
    return const NewLaunchCollectionViewState(isLoading: true);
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
                sort: state.sortBy,
                page: 1,
                limit: 20,
              );
      state = state.copyWith(
        isLoading: false,
        collection: res.collection,
        shortcuts: res.shortcuts,
        availableBrands: res.availableBrands,
        products: res.products,
        allCollectionProductsCount: res.allCollectionProductsCount,
        page: res.page,
        totalPages: res.totalPages,
        hasMore: res.hasMore,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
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
                sort: state.sortBy,
                page: nextPage,
                limit: 20,
              );
      final existingIds = state.products.map((p) => p.id).toSet();
      final merged = [
        ...state.products,
        ...res.products.where((p) => !existingIds.contains(p.id)),
      ];
      state = state.copyWith(
        isLoadingMore: false,
        products: merged,
        page: res.page,
        totalPages: res.totalPages,
        hasMore: res.hasMore,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> selectShortcut(String? slugValue) async {
    if (state.selectedShortcutSlug == slugValue) {
      state = state.copyWith(clearShortcut: true);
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
    state = state.copyWith(selectedBrands: current);
    await load(reset: true);
  }

  Future<void> setSortBy(String sortBy) async {
    if (state.sortBy == sortBy) return;
    state = state.copyWith(sortBy: sortBy);
    await load(reset: true);
  }

  Future<void> setSearchQuery(String q) async {
    state = state.copyWith(searchQuery: q.trim());
    await load(reset: true);
  }

  Future<void> clearFilters() async {
    state = state.copyWith(
      clearShortcut: true,
      selectedBrands: const [],
      searchQuery: '',
      sortBy: 'relevance',
    );
    await load(reset: true);
  }
}

final newLaunchCollectionDetailProvider = NotifierProvider.autoDispose.family<
    NewLaunchCollectionDetailNotifier, NewLaunchCollectionViewState, String>(
  NewLaunchCollectionDetailNotifier.new,
);
