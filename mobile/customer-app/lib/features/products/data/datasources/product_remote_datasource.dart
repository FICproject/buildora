import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../search/data/models/search_models.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../domain/entities/product_entities.dart';
import '../../domain/repositories/product_repository.dart';
import '../models/product_models.dart';

/// Remote datasource calling `GET /api/v1/products/:slug` and `GET /api/v1/products`.
class ProductRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const ProductRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<ProductDetail> fetchProductDetail(
    String idOrSlug, {
    String? pincode,
    CancelToken? cancelToken,
  }) async {
    final normalized = idOrSlug.trim();
    if (normalized.isEmpty) {
      throw ProductUnavailableException(slugOrId: idOrSlug);
    }
    final cleanPin = pincode?.trim();

    try {
      final data = await _apiClient.get<dynamic>(
        ApiEndpoints.productBySlug(normalized),
        queryParameters: cleanPin != null && cleanPin.isNotEmpty
            ? {'pincode': cleanPin}
            : null,
        cancelToken: cancelToken,
      );
      if (data is! Map<String, dynamic>) {
        throw ProductUnavailableException(slugOrId: normalized);
      }

      final detail = ProductDetailModel.tryFromJson(data);
      if (detail == null) {
        throw ProductUnavailableException(slugOrId: normalized);
      }
      return detail;
    } on NotFoundException catch (e) {
      throw ProductUnavailableException(
        slugOrId: normalized,
        message: e.message,
      );
    }
  }

  Future<List<CatalogProductItem>> fetchRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) async {
    final slug = categorySlug.trim();
    if (slug.isEmpty) return const [];

    final envelope = await _apiClient.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: {
        'category': slug,
        'page': 1,
        'limit': limit + 2,
      },
      cancelToken: cancelToken,
      unwrap: false,
    );

    final parsed = PaginatedProductsParser.fromEnvelope(
      envelope,
      fallbackPage: 1,
      fallbackLimit: limit + 2,
    );

    return parsed.items
        .where((item) => item.id != excludeProductId)
        .take(limit)
        .toList(growable: false);
  }
}
