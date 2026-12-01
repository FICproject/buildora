import 'package:dio/dio.dart';
import '../../domain/entities/filter_entities.dart';
import '../../domain/repositories/filter_repository.dart';
import '../datasources/filter_remote_datasource.dart';

/// Caches filter configurations cleanly with TTL freshness & automatic invalidation
/// whenever `filterConfigVersion` or active filter context changes.
class FilterRepositoryImpl implements FilterRepository {
  final FilterRemoteDataSource _remoteDataSource;
  final Duration cacheTtl;

  final Map<String, FilterConfigurationResult> _cache = {};
  int? _lastKnownSyncVersion;

  FilterRepositoryImpl({
    required FilterRemoteDataSource remoteDataSource,
    this.cacheTtl = const Duration(minutes: 2),
  }) : _remoteDataSource = remoteDataSource;

  @override
  Future<FilterConfigurationResult> loadFilters({
    required ActiveCatalogFilters contextFilters,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final cacheKey = contextFilters.toFilterSignature();
    final cached = _cache[cacheKey];
    if (!forceRefresh && cached != null && !cached.isStale(cacheTtl)) {
      return cached;
    }

    final result = await _remoteDataSource.fetchFilters(
      contextFilters: contextFilters,
      cancelToken: cancelToken,
    );

    if (_lastKnownSyncVersion != null &&
        result.filterConfigVersion != 0 &&
        result.filterConfigVersion != _lastKnownSyncVersion) {
      _cache.clear();
    }
    if (result.filterConfigVersion != 0) {
      _lastKnownSyncVersion = result.filterConfigVersion;
    }

    _cache[cacheKey] = result;
    return result;
  }

  @override
  void clearCache() {
    _cache.clear();
    _lastKnownSyncVersion = null;
  }
}
