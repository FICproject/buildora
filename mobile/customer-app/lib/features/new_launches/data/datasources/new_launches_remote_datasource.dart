import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/new_launch_entities.dart';
import '../models/new_launch_models.dart';

class NewLaunchesRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const NewLaunchesRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<NewLaunchesOverviewData> fetchNewLaunches() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.newLaunches);
    if (raw is Map) {
      return NewLaunchesOverviewDataModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    return const NewLaunchesOverviewData();
  }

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
    final qp = <String, dynamic>{
      'page': page,
      'limit': limit,
      if (childSlug != null && childSlug.isNotEmpty) 'child': childSlug,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (brands.isNotEmpty) 'brand': brands.join(','),
      if (minPrice != null) 'minPrice': minPrice.round(),
      if (maxPrice != null) 'maxPrice': maxPrice.round(),
      if (sort.isNotEmpty) 'sort': sort,
    };

    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.newLaunchBySlug(slug),
      queryParameters: qp,
    );
    if (raw is Map) {
      return NewLaunchCollectionDetailDataModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw Exception('Collection "$slug" not found or unpublished.');
  }
}
