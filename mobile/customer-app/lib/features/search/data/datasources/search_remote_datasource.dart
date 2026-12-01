import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../filters/domain/entities/filter_entities.dart';
import '../../domain/entities/search_entities.dart';
import '../models/search_models.dart';

/// Remote datasource calling NestJS `GET /api/v1/search` and `GET /api/v1/products`.
class SearchRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const SearchRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<SearchSuggestionsBundle> fetchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      return SearchSuggestionsBundle(query: clean);
    }

    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.search,
      queryParameters: {'q': clean},
      cancelToken: cancelToken,
    );

    if (data is! Map<String, dynamic>) {
      return SearchSuggestionsBundle(query: clean);
    }

    return SearchSuggestionsParser.fromJson(clean, data);
  }

  Future<PaginatedProductsResult> fetchProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    final queryParams = filters.toBackendQueryParameters(
      page: page,
      limit: limit,
      includeSortAndPagination: true,
    );

    final rawEnvelope = await _apiClient.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: queryParams,
      cancelToken: cancelToken,
      unwrap: false,
    );

    return PaginatedProductsParser.fromEnvelope(
      rawEnvelope,
      fallbackPage: page,
      fallbackLimit: limit,
    );
  }
}
