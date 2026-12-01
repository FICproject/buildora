import 'package:dio/dio.dart';
import '../entities/filter_entities.dart';

/// Contract for fetching Admin-configured category/search filters from `/api/v1/filters`.
abstract class FilterRepository {
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  void clearCache();
}
