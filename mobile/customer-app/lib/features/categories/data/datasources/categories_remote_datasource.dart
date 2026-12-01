import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/category_entities.dart';
import '../../domain/repositories/categories_repository.dart';
import '../models/category_models.dart';

/// Remote data source syncing BUILDORA's multi-tier taxonomy from NestJS `/api/v1`.
class CategoriesRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const CategoriesRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  /// Fetches `/api/v1/taxonomy` containing active Main Categories, Child Categories, and Product Types.
  Future<TaxonomyHierarchySnapshot> fetchTaxonomyTree({
    CancelToken? cancelToken,
  }) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.taxonomy,
      cancelToken: cancelToken,
    );
    if (data is! Map<String, dynamic>) {
      return TaxonomyHierarchySnapshot(
        mainCategories: const [],
        childCategories: const [],
        productTypes: const [],
        fetchedAt: DateTime.now(),
      );
    }
    return TaxonomyParser.fromJson(data);
  }

  /// Fetches `/api/v1/categories/:slug` resolving either a MAIN or CHILD category landing.
  /// Throws [CategoryUnavailableException] when inactive or returning 404.
  Future<CategoryDetailResult> fetchCategoryDetail(
    String slugOrId, {
    CancelToken? cancelToken,
  }) async {
    final normalized = slugOrId.trim();
    if (normalized.isEmpty) {
      throw CategoryUnavailableException(slugOrId: slugOrId);
    }

    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.categoryBySlug(normalized),
        cancelToken: cancelToken,
        unwrap: false,
      );
      if (raw is! Map<String, dynamic>) {
        throw CategoryUnavailableException(slugOrId: normalized);
      }

      // Support both wrapped `{ success, level, data }` and plain JSON maps.
      final envelope = raw.containsKey('data')
          ? raw
          : <String, dynamic>{'data': raw};
      final parsed = CategoryDetailParser.tryFromApiEnvelope(envelope);
      if (parsed == null) {
        throw CategoryUnavailableException(slugOrId: normalized);
      }
      return parsed;
    } on NotFoundException catch (e) {
      throw CategoryUnavailableException(
        slugOrId: normalized,
        message: e.message,
      );
    }
  }
}
