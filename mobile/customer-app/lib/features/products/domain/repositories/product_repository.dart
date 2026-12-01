import 'package:dio/dio.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../entities/product_entities.dart';

/// Raised when a requested product is missing, inactive, suspended, or unpublished.
class ProductUnavailableException implements Exception {
  final String slugOrId;
  final String message;

  const ProductUnavailableException({
    required this.slugOrId,
    this.message = 'This product is currently unavailable or unpublished.',
  });

  @override
  String toString() => message;
}

/// Product detail & related-materials repository reusing `/api/v1/products`.
abstract class ProductRepository {
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  });

  void clearCache();
}
