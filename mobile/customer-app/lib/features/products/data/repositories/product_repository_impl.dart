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
  }) async {
    final key = idOrSlug.trim().toLowerCase();
    final cached = _detailCache[key];
    if (!forceRefresh && cached != null && !cached.isStale) {
      return cached;
    }

    if (!forceRefresh && _inFlightDetails.containsKey(key)) {
      return _inFlightDetails[key]!;
    }

    final future = _remoteDataSource.fetchProductDetail(
      idOrSlug,
      cancelToken: cancelToken,
    );
    _inFlightDetails[key] = future;
    try {
      final detail = await future;
      _detailCache[key] = detail;
      if (detail.slug.isNotEmpty) {
        _detailCache[detail.slug.toLowerCase()] = detail;
      }
      _detailCache[detail.id.toLowerCase()] = detail;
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
