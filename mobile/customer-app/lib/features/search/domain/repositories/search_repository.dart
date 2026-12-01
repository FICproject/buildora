import 'package:dio/dio.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../entities/search_entities.dart';

/// Search & catalogue discovery contract backed by `/api/v1/search`,
/// `/api/v1/products`, and non-sensitive local recent-search persistence.
abstract class SearchRepository {
  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  });

  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  });

  List<String> loadRecentSearches();

  Future<void> saveRecentSearch(String term);

  Future<void> removeRecentSearch(String term);

  Future<void> clearRecentSearches();
}
