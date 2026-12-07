import 'package:dio/dio.dart';
import '../../domain/entities/home_entities.dart';

/// Represents an independently loaded homepage section so one API failure never
/// breaks working sections.
class HomeSectionSlice<T> {
  final T data;
  final bool isLoading;
  final String? errorMessage;

  const HomeSectionSlice({
    required this.data,
    this.isLoading = false,
    this.errorMessage,
  });

  HomeSectionSlice<T> copyWith({
    T? data,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HomeSectionSlice<T>(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Abstract repository for Home screen data orchestration.
abstract class HomeRepository {
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners({
    CancelToken? cancelToken,
  });

  Future<
      ({
        List<HomeCategory> quickCategories,
        List<HomeCategory> exploreCategories,
      })> loadCategories({CancelToken? cancelToken});

  Future<
      ({
        List<HomeNewLaunchCollection> collections,
        List<HomeProduct> newLaunchProducts,
      })> loadNewLaunches({CancelToken? cancelToken});

  Future<List<HomeProduct>> loadProducts({
    int page = 1,
    int limit = 24,
    String? sortBy,
    CancelToken? cancelToken,
  });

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
  });

  Future<({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})>
      loadDeals({CancelToken? cancelToken});

  Future<int> loadUnreadNotificationCount({CancelToken? cancelToken});

  Future<HomeDeliveryLocation?> loadDefaultAddressLocation({
    CancelToken? cancelToken,
  });
}
