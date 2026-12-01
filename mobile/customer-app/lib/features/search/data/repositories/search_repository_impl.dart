import 'package:dio/dio.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../domain/entities/search_entities.dart';
import '../../domain/repositories/search_repository.dart';
import '../datasources/search_remote_datasource.dart';

class SearchRepositoryImpl implements SearchRepository {
  final SearchRemoteDataSource _remoteDataSource;
  final LocalCacheService _localCache;

  const SearchRepositoryImpl({
    required SearchRemoteDataSource remoteDataSource,
    required LocalCacheService localCache,
  })  : _remoteDataSource = remoteDataSource,
        _localCache = localCache;

  @override
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchSuggestions(query, cancelToken: cancelToken);
  }

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchProducts(
      filters: filters,
      page: page,
      limit: limit,
      cancelToken: cancelToken,
    );
  }

  @override
  List<String> loadRecentSearches() => _localCache.getSearchHistory();

  @override
  Future<void> saveRecentSearch(String term) =>
      _localCache.addSearchTerm(term);

  @override
  Future<void> removeRecentSearch(String term) =>
      _localCache.removeSearchTerm(term);

  @override
  Future<void> clearRecentSearches() => _localCache.clearSearchHistory();
}
