import 'package:dio/dio.dart';
import '../entities/category_entities.dart';

/// Raised when a requested category slug or ID is inactive, deleted, or returns 404.
class CategoryUnavailableException implements Exception {
  final String slugOrId;
  final String message;

  const CategoryUnavailableException({
    required this.slugOrId,
    this.message = 'This category is currently inactive or unavailable.',
  });

  @override
  String toString() => message;
}

/// Abstract repository exposing category hierarchy reads & caching controls.
abstract class CategoriesRepository {
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  void clearCache();
}
