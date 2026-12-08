import 'package:dio/dio.dart';
import '../../../search/domain/entities/search_entities.dart';
import '../../domain/entities/product_entities.dart';
import '../../domain/repositories/product_repository.dart';
import '../datasources/product_remote_datasource.dart';

/// Repository managing product details & related products with short TTL caching
/// and concurrent request coalescing so stale prices/stock never linger long.
class ProductRepositoryImpl implements ProductRepository {
  final ProductRemoteDataSource _remoteDataSource;
  final Map<String, ProductDetail> _detailCache = {};
  final Map<String, Future<ProductDetail>> _inFlightDetails = {};

  ProductRepositoryImpl({required ProductRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<ProductDetail> loadProductDetail(
    String idOrSlug, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) {
    return loadProductDetailForPincode(
      idOrSlug,
      forceRefresh: forceRefresh,
      cancelToken: cancelToken,
    );
  }

  Future<ProductDetail> loadProductDetailForPincode(
    String idOrSlug, {
    String? pincode,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final cleanPin = pincode?.trim() ?? '';
    final key = '${idOrSlug.trim().toLowerCase()}::$cleanPin';
    final cached = _detailCache[key];
    if (!forceRefresh && cached != null && !cached.isStale) {
      return cached;
    }

    if (!forceRefresh && _inFlightDetails.containsKey(key)) {
      return _inFlightDetails[key]!;
    }

    final future = _remoteDataSource.fetchProductDetail(
      idOrSlug,
      pincode: cleanPin.isNotEmpty ? cleanPin : null,
      cancelToken: cancelToken,
    );
    _inFlightDetails[key] = future;
    try {
      final detail = await future;
      _detailCache[key] = detail;
      if (detail.slug.isNotEmpty) {
        _detailCache['${detail.slug.toLowerCase()}::$cleanPin'] = detail;
      }
      _detailCache['${detail.id.toLowerCase()}::$cleanPin'] = detail;
      return detail;
    } finally {
      if (identical(_inFlightDetails[key], future)) {
        _inFlightDetails.remove(key);
      }
    }
  }

  @override
  Future<List<CatalogProductItem>> loadRelatedProducts({
    required String categorySlug,
    required String excludeProductId,
    int limit = 8,
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchRelatedProducts(
      categorySlug: categorySlug,
      excludeProductId: excludeProductId,
      limit: limit,
      cancelToken: cancelToken,
    );
  }

  @override
  void clearCache() {
    _detailCache.clear();
  }
}
