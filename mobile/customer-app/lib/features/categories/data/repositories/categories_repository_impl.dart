import 'package:dio/dio.dart';
import '../../domain/entities/category_entities.dart';
import '../../domain/repositories/categories_repository.dart';
import '../datasources/categories_remote_datasource.dart';

/// Repository caching active category hierarchy with TTL freshness and request deduplication.
class CategoriesRepositoryImpl implements CategoriesRepository {
  final CategoriesRemoteDataSource _remoteDataSource;
  final Duration cacheTtl;

  TaxonomyHierarchySnapshot? _cachedTaxonomy;
  Future<TaxonomyHierarchySnapshot>? _inFlightTaxonomy;
  final Map<String, CategoryDetailResult> _detailCache = {};

  CategoriesRepositoryImpl({
    required CategoriesRemoteDataSource remoteDataSource,
    this.cacheTtl = const Duration(minutes: 5),
  }) : _remoteDataSource = remoteDataSource;

  @override
  Future<TaxonomyHierarchySnapshot> loadTaxonomy({
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (!forceRefresh &&
        _cachedTaxonomy != null &&
        !_cachedTaxonomy!.isStale(cacheTtl)) {
      return _cachedTaxonomy!;
    }

    if (!forceRefresh && _inFlightTaxonomy != null) {
      return _inFlightTaxonomy!;
    }

    final future =
        _remoteDataSource.fetchTaxonomyTree(cancelToken: cancelToken);
    _inFlightTaxonomy = future;
    try {
      final snapshot = await future;
      _cachedTaxonomy = snapshot;
      return snapshot;
    } finally {
      if (identical(_inFlightTaxonomy, future)) {
        _inFlightTaxonomy = null;
      }
    }
  }

  @override
  Future<CategoryDetailResult> loadCategoryDetail(
    String slugOrId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final cacheKey = slugOrId.trim().toLowerCase();
    final cached = _detailCache[cacheKey];
    if (!forceRefresh && cached != null && !cached.isStale(cacheTtl)) {
      return cached;
    }

    final detail = await _remoteDataSource.fetchCategoryDetail(
      slugOrId,
      cancelToken: cancelToken,
    );
    _detailCache[cacheKey] = detail;
    if (detail.slug.isNotEmpty) {
      _detailCache[detail.slug.toLowerCase()] = detail;
    }
    return detail;
  }

  @override
  void clearCache() {
    _cachedTaxonomy = null;
    _detailCache.clear();
  }
}
