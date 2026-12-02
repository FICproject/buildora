import 'package:dio/dio.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../domain/entities/new_launch_entities.dart';
import '../../domain/repositories/new_launches_repository.dart';
import '../datasources/new_launches_remote_datasource.dart';

class NewLaunchesRepositoryImpl implements NewLaunchesRepository {
  final NewLaunchesRemoteDataSource _remoteDataSource;

  const NewLaunchesRepositoryImpl({
    required NewLaunchesRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  @override
  Future<NewLaunchesOverviewData> fetchNewLaunches() async {
    try {
      return await _remoteDataSource.fetchNewLaunches();
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to load new launches.'));
    }
  }

  @override
  Future<NewLaunchCollectionDetailData> fetchCollectionBySlug({
    required String slug,
    String? childSlug,
    String? search,
    List<String> brands = const [],
    double? minPrice,
    double? maxPrice,
    String sort = 'relevance',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      return await _remoteDataSource.fetchCollectionBySlug(
        slug: slug,
        childSlug: childSlug,
        search: search,
        brands: brands,
        minPrice: minPrice,
        maxPrice: maxPrice,
        sort: sort,
        page: page,
        limit: limit,
      );
    } catch (e) {
      throw Exception(
          _extractMsg(e, 'Unable to open this New Launch collection.'));
    }
  }

  String _extractMsg(Object e, String fallback) {
    if (e is DioException && e.error is ApiException) {
      final msg = (e.error as ApiException).message;
      if (msg.isNotEmpty) return msg;
    }
    return fallback;
  }
}
