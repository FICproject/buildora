import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/filter_entities.dart';
import '../models/filter_models.dart';

/// Fetches live Admin-configured filters & context-specific facet counts from `/api/v1/filters`.
class FilterRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const FilterRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<FilterConfigurationResult> fetchFilters({
    required ActiveCatalogFilters contextFilters,
    CancelToken? cancelToken,
  }) async {
    final queryParams = contextFilters.toBackendQueryParameters(
      includeSortAndPagination: false,
    );

    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.filters,
      queryParameters: queryParams.isEmpty ? null : queryParams,
      cancelToken: cancelToken,
    );

    if (data is! Map<String, dynamic>) {
      return FilterConfigurationResult(
        dimensions: const [],
        hasFilterConfiguration: false,
        filterConfigVersion: 0,
        totalMatchingProducts: 0,
        fetchedAt: DateTime.now(),
      );
    }

    return FilterConfigurationModel.fromJson(data);
  }
}
