import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/search_remote_datasource.dart';
import '../../data/repositories/search_repository_impl.dart';
import '../../domain/entities/search_entities.dart';
import '../../domain/repositories/search_repository.dart';

final searchRemoteDataSourceProvider = Provider<SearchRemoteDataSource>((ref) {
  return SearchRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepositoryImpl(
    remoteDataSource: ref.watch(searchRemoteDataSourceProvider),
    localCache: ref.watch(localCacheProvider),
  );
});

/// Active typed search input string.
class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;

  void clear() => state = '';
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

/// Non-sensitive recent search history backed by [LocalCacheService].
class RecentSearchNotifier extends Notifier<List<String>> {
  @override
  List<String> build() =>
      ref.watch(searchRepositoryProvider).loadRecentSearches();

  Future<void> addTerm(String term) async {
    final clean = term.trim();
    if (clean.isEmpty) return;
    await ref.read(searchRepositoryProvider).saveRecentSearch(clean);
    state = ref.read(searchRepositoryProvider).loadRecentSearches();
  }

  Future<void> removeTerm(String term) async {
    await ref.read(searchRepositoryProvider).removeRecentSearch(term);
    state = ref.read(searchRepositoryProvider).loadRecentSearches();
  }

  Future<void> clearAll() async {
    await ref.read(searchRepositoryProvider).clearRecentSearches();
    state = const [];
  }
}

final recentSearchProvider =
    NotifierProvider<RecentSearchNotifier, List<String>>(
  RecentSearchNotifier.new,
);

/// UI state for debounced, cancellable backend autocomplete suggestions.
class SearchSuggestionsState {
  final String query;
  final SearchSuggestionsBundle? bundle;
  final bool isLoading;
  final String? errorMessage;

  const SearchSuggestionsState({
    this.query = '',
    this.bundle,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get hasResults => bundle != null && !bundle!.isEmpty;
}

/// Manages debounced `/api/v1/search` requests and automatically cancels superseded calls.
class SearchSuggestionsNotifier extends Notifier<SearchSuggestionsState> {
  static const Duration _debounceDuration = Duration(milliseconds: 300);

  Timer? _debounceTimer;
  CancelToken? _cancelToken;
  int _epoch = 0;

  @override
  SearchSuggestionsState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
      _cancelToken?.cancel('SearchSuggestionsNotifier disposed');
    });
    return const SearchSuggestionsState();
  }

  void onQueryChanged(String rawQuery) {
    final query = rawQuery.trim();
    ref.read(searchQueryProvider.notifier).setQuery(rawQuery);

    _debounceTimer?.cancel();
    _cancelToken?.cancel('Query updated');

    if (query.isEmpty) {
      _epoch++;
      state = const SearchSuggestionsState();
      return;
    }

    final currentEpoch = ++_epoch;
    state = SearchSuggestionsState(
      query: query,
      bundle: state.bundle,
      isLoading: true,
    );

    _debounceTimer = Timer(_debounceDuration, () {
      _fetchNow(query, currentEpoch);
    });
  }

  Future<void> retry() async {
    final query = state.query.trim();
    if (query.isEmpty) return;
    final currentEpoch = ++_epoch;
    state = SearchSuggestionsState(query: query, isLoading: true);
    await _fetchNow(query, currentEpoch);
  }

  void clear() {
    _debounceTimer?.cancel();
    _cancelToken?.cancel('Search cleared');
    _epoch++;
    ref.read(searchQueryProvider.notifier).clear();
    state = const SearchSuggestionsState();
  }

  Future<void> _fetchNow(String query, int epoch) async {
    final token = CancelToken();
    _cancelToken = token;

    try {
      final result = await ref
          .read(searchRepositoryProvider)
          .fetchSuggestions(query, cancelToken: token);
      if (token.isCancelled || epoch != _epoch) return;
      state = SearchSuggestionsState(
        query: query,
        bundle: result,
        isLoading: false,
      );
    } catch (e) {
      if (token.isCancelled || epoch != _epoch) return;
      state = SearchSuggestionsState(
        query: query,
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }
}

final searchSuggestionsProvider = NotifierProvider.autoDispose<
    SearchSuggestionsNotifier, SearchSuggestionsState>(
  SearchSuggestionsNotifier.new,
);
