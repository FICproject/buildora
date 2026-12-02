import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/home_entities.dart';
import '../models/home_models.dart';

/// Remote data source reading public storefront sections and optional
/// authenticated notification/address metadata from the NestJS backend.
class HomeRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const HomeRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<({List<HomeBanner> banners, String? storeCity})> fetchBanners({
    CancelToken? cancelToken,
  }) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.storeConfig,
      cancelToken: cancelToken,
    );
    if (data is! Map<String, dynamic>) {
      return (banners: const <HomeBanner>[], storeCity: null);
    }

    final content = data['content'];
    final rawBanners =
        content is Map<String, dynamic> ? content['banners'] : null;
    final parsed = <HomeBanner>[];
    if (rawBanners is List) {
      for (final item in rawBanners) {
        if (item is Map<String, dynamic>) {
          final banner = HomeBannerModel.tryFromJson(item);
          if (banner != null) parsed.add(banner);
        }
      }
    }
    return (
      banners: parsed,
      storeCity: data['city']?.toString(),
    );
  }

  Future<
      ({
        List<HomeCategory> quickCategories,
        List<HomeCategory> exploreCategories,
      })> fetchCategories({CancelToken? cancelToken}) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.taxonomy,
      cancelToken: cancelToken,
    );
    if (data is! Map<String, dynamic>) {
      return (
        quickCategories: const <HomeCategory>[],
        exploreCategories: const <HomeCategory>[],
      );
    }

    final quick = <HomeCategory>[];
    final seenQuick = <String>{};
    final mainCats = data['mainCategories'];
    if (mainCats is List) {
      for (final item in mainCats) {
        if (item is Map<String, dynamic> &&
            item['showInNavigation'] != false &&
            item['isActive'] != false) {
          final cat = HomeCategoryModel.tryFromJson(item);
          if (cat != null && seenQuick.add(cat.slug)) {
            quick.add(cat);
          }
        }
      }
    }
    quick.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    // Follow apps/customer-web/src/utils/exploreCategories.ts selection rules
    final explore = <HomeCategory>[];
    final seenIds = <String>{};
    final seenSlugs = <String>{};
    final rawExplore = data['exploreCategories'];
    if (rawExplore is List && rawExplore.isNotEmpty) {
      for (final item in rawExplore) {
        if (item is Map<String, dynamic>) {
          final cat = HomeCategoryModel.tryFromJson(item);
          if (cat != null &&
              seenIds.add(cat.id) &&
              seenSlugs.add(cat.slug.toLowerCase())) {
            explore.add(cat);
          }
        }
      }
    } else if (data['childCategories'] is List) {
      for (final item in data['childCategories'] as List) {
        if (item is Map<String, dynamic>) {
          final cat = HomeCategoryModel.tryFromJson(item);
          if (cat != null &&
              seenIds.add(cat.id) &&
              seenSlugs.add(cat.slug.toLowerCase())) {
            explore.add(cat);
          }
        }
      }
      explore.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }

    return (
      quickCategories: quick,
      exploreCategories: explore.take(24).toList(),
    );
  }

  Future<
      ({
        List<HomeNewLaunchCollection> collections,
        List<HomeProduct> newLaunchProducts,
      })> fetchNewLaunches({CancelToken? cancelToken}) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.newLaunches,
      cancelToken: cancelToken,
    );
    if (data is! Map<String, dynamic>) {
      return (
        collections: const <HomeNewLaunchCollection>[],
        newLaunchProducts: const <HomeProduct>[],
      );
    }

    final rawProducts = data['products'];
    final products = <HomeProduct>[];
    final rawProductMaps = <Map<String, dynamic>>[];
    if (rawProducts is List) {
      for (final p in rawProducts) {
        if (p is Map<String, dynamic>) {
          final model = HomeProductModel.tryFromJson(p);
          if (model != null) {
            products.add(model);
            rawProductMaps.add(p);
          }
        }
      }
    }

    final collections = <HomeNewLaunchCollection>[];
    final rawCollections = data['collections'];
    if (rawCollections is List) {
      for (final c in rawCollections) {
        if (c is Map<String, dynamic>) {
          final cid = (c['id'] ?? '').toString();
          final curatedIds = c['productIds'] is List
              ? (c['productIds'] as List).map((e) => e.toString()).toSet()
              : <String>{};
          final mappedTypeIds = c['categoryMappings'] is List
              ? (c['categoryMappings'] as List)
                  .whereType<Map<String, dynamic>>()
                  .map((m) => (m['childCategoryId'] ?? '').toString())
                  .where((s) => s.isNotEmpty)
                  .toSet()
              : <String>{};

          final matchedForCol = <HomeProduct>[];
          for (var i = 0; i < rawProductMaps.length; i++) {
            final rawMap = rawProductMaps[i];
            final prod = products[i];
            final ptId = (rawMap['productTypeId'] ?? '').toString();
            if (curatedIds.contains(prod.id) ||
                rawMap['newLaunchCollectionId']?.toString() == cid ||
                (ptId.isNotEmpty && mappedTypeIds.contains(ptId))) {
              matchedForCol.add(prod);
            }
          }

          final model = HomeNewLaunchCollectionModel.tryFromJson(
            c,
            resolvedProducts: matchedForCol,
          );
          if (model != null) collections.add(model);
        }
      }
    }
    collections.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    return (collections: collections, newLaunchProducts: products);
  }

  Future<List<HomeProduct>> fetchProducts({
    int page = 1,
    int limit = 24,
    String? sortBy,
    CancelToken? cancelToken,
  }) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        if (sortBy != null) 'sortBy': sortBy,
      },
      cancelToken: cancelToken,
    );
    if (data is! List) return const <HomeProduct>[];

    final parsed = <HomeProduct>[];
    final seen = <String>{};
    for (final item in data) {
      if (item is Map<String, dynamic>) {
        final model = HomeProductModel.tryFromJson(item);
        if (model != null && seen.add(model.id)) {
          parsed.add(model);
        }
      }
    }
    return parsed;
  }

  Future<({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})>
      fetchDeals({CancelToken? cancelToken}) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.deals,
      cancelToken: cancelToken,
    );
    if (data is! Map<String, dynamic>) {
      return (
        offers: const <HomeDealOffer>[],
        dealProducts: const <HomeProduct>[]
      );
    }

    final offers = <HomeDealOffer>[];
    final rawCoupons = data['coupons'];
    if (rawCoupons is List) {
      for (final item in rawCoupons) {
        if (item is Map<String, dynamic> && item['isActive'] != false) {
          final code = (item['code'] ?? '').toString().trim();
          final title =
              (item['description'] ?? item['title'] ?? code).toString().trim();
          if (code.isNotEmpty && title.isNotEmpty) {
            offers.add(
              HomeDealOffer(
                id: (item['id'] ?? code).toString(),
                code: code,
                title: title,
                description: (item['badge'] ?? '').toString().trim(),
              ),
            );
          }
        }
      }
    }

    final rawPromos = data['promotions'];
    if (rawPromos is List) {
      for (final item in rawPromos) {
        if (item is Map<String, dynamic> &&
            (item['status']?.toString().toUpperCase() ?? 'ACTIVE') ==
                'ACTIVE') {
          final title = (item['title'] ?? item['name'] ?? '').toString().trim();
          if (title.isNotEmpty) {
            offers.add(
              HomeDealOffer(
                id: (item['id'] ?? title).toString(),
                code: (item['code'] ?? 'OFFER').toString().trim(),
                title: title,
                description: (item['subtitle'] ?? item['description'] ?? '')
                    .toString()
                    .trim(),
              ),
            );
          }
        }
      }
    }

    final dealProducts = <HomeProduct>[];
    final rawProducts = data['products'];
    if (rawProducts is List) {
      for (final item in rawProducts) {
        if (item is Map<String, dynamic>) {
          final model = HomeProductModel.tryFromJson(item);
          if (model != null) dealProducts.add(model);
        }
      }
    }

    return (offers: offers, dealProducts: dealProducts);
  }

  Future<int> fetchUnreadNotificationsCount({CancelToken? cancelToken}) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.notificationsUnreadCount,
      cancelToken: cancelToken,
    );
    if (data is Map<String, dynamic>) {
      return (data['unreadCount'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<HomeDeliveryLocation?> fetchDefaultCustomerLocation({
    CancelToken? cancelToken,
  }) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.customerAddresses,
      cancelToken: cancelToken,
    );
    if (data is! List || data.isEmpty) return null;

    Map<String, dynamic>? picked;
    for (final item in data) {
      if (item is Map<String, dynamic>) {
        picked ??= item;
        if (item['isDefault'] == true) {
          picked = item;
          break;
        }
      }
    }
    if (picked == null) return null;

    final city = (picked['city'] ?? '').toString().trim();
    final pincode = (picked['pincode'] ?? '').toString().trim();
    final typeLabel =
        (picked['area'] ?? picked['type'] ?? 'Site').toString().trim();
    if (city.isEmpty && pincode.isEmpty) return null;

    return HomeDeliveryLocation(
      id: picked['id']?.toString(),
      label: typeLabel,
      city: city,
      pincode: pincode,
      fullAddress: picked['fullAddress']?.toString(),
      hasSelection: true,
    );
  }
}
