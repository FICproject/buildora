import 'package:dio/dio.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';
import '../datasources/home_remote_datasource.dart';

class HomeRepositoryImpl implements HomeRepository {
  final HomeRemoteDataSource _remote;

  const HomeRepositoryImpl({required HomeRemoteDataSource remote})
      : _remote = remote;

  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners({
    CancelToken? cancelToken,
  }) =>
      _remote.fetchBanners(cancelToken: cancelToken);

  @override
  Future<
      ({
        List<HomeCategory> quickCategories,
        List<HomeCategory> exploreCategories,
      })> loadCategories(
          {CancelToken? cancelToken}) =>
      _remote.fetchCategories(cancelToken: cancelToken);

  @override
  Future<
      ({
        List<HomeNewLaunchCollection> collections,
        List<HomeProduct> newLaunchProducts,
      })> loadNewLaunches(
          {CancelToken? cancelToken}) =>
      _remote.fetchNewLaunches(cancelToken: cancelToken);

  @override
  Future<List<HomeProduct>> loadProducts({
    int page = 1,
    int limit = 24,
    String? sortBy,
    CancelToken? cancelToken,
  }) =>
      _remote.fetchProducts(
        page: page,
        limit: limit,
        sortBy: sortBy,
        cancelToken: cancelToken,
      );

  @override
  Future<
      ({
        List<HomeProduct> items,
        int page,
        int total,
        int totalPages,
        bool hasMore,
      })> loadDiscoveryProductsPage({
    int page = 1,
    int limit = 10,
    required String seed,
    CancelToken? cancelToken,
  }) =>
      _remote.fetchPagedDiscoveryProducts(
        page: page,
        limit: limit,
        seed: seed,
        cancelToken: cancelToken,
      );

  @override
  Future<({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})>
      loadDeals({CancelToken? cancelToken}) =>
          _remote.fetchDeals(cancelToken: cancelToken);

  @override
  Future<int> loadUnreadNotificationCount({CancelToken? cancelToken}) =>
      _remote.fetchUnreadNotificationsCount(cancelToken: cancelToken);

  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation({
    CancelToken? cancelToken,
  }) =>
      _remote.fetchDefaultCustomerLocation(cancelToken: cancelToken);
}
