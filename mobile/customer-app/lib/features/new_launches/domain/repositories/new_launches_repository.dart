import '../entities/new_launch_entities.dart';

abstract class NewLaunchesRepository {
  Future<NewLaunchesOverviewData> fetchNewLaunches();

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
  });
}
