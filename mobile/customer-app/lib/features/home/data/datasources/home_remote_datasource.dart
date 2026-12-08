import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../domain/entities/home_entities.dart';
import '../models/home_models.dart';

/// Remote data source reading public storefront sections and optional
/// authenticated notification/address metadata from the NestJS backend,
/// backed by TTL-limited [LocalCacheService] caching for instant Home startup.
class HomeRemoteDataSource {
  static const Map<String, dynamic> _compactHeaders = <String, dynamic>{
    'x-buildora-view': 'mobile-home',
    'Cache-Control': 'no-cache, no-store',
    'Pragma': 'no-cache',
  };

  static const String _bannersCacheKey = 'banners';
  static const String _categoriesCacheKey = 'categories';
  static const String _newLaunchesCacheKey = 'new_launches';
  static const String _productsCacheKey = 'products';
  static const String _dealsCacheKey = 'deals';

  final BuildoraApiClient _apiClient;
  final LocalCacheService? _cache;
  HomeStorefrontCmsContent _latestStorefrontCms =
      const HomeStorefrontCmsContent();
  bool _hasFetchedStoreConfig = false;

  HomeRemoteDataSource({
    required BuildoraApiClient apiClient,
    LocalCacheService? cache,
  })  : _apiClient = apiClient,
        _cache = cache;

  HomeStorefrontCmsContent get latestStorefrontCms => _latestStorefrontCms;
  bool get hasFetchedStoreConfig => _hasFetchedStoreConfig;

  HomeStorefrontCmsContent? readCachedStorefrontCms() {
    final cached = _cache?.getHomeSectionJson(
      _bannersCacheKey,
      maxAge: const Duration(minutes: 5),
    );
    if (cached == null) return null;
    final parsed = HomeStorefrontCmsContentModel.fromConfigJson(cached);
    _latestStorefrontCms = parsed;
    return parsed;
  }

  Future<void> invalidateStorefrontCmsCache() async {
    _hasFetchedStoreConfig = false;
    await _cache?.saveHomeSectionJson(_bannersCacheKey, const <String, dynamic>{});
  }

  ({List<HomeBanner> banners, String? storeCity})? readCachedBanners() {
    final cached = _cache?.getHomeSectionJson(
      _bannersCacheKey,
      maxAge: const Duration(minutes: 5),
    );
    if (cached == null) return null;
    return parseBannersPayload(cached);
  }

  ({
    List<HomeCategory> quickCategories,
    List<HomeCategory> exploreCategories,
  })? readCachedCategories() {
    final cached = _cache?.getHomeSectionJson(
      _categoriesCacheKey,
      maxAge: const Duration(minutes: 30),
    );
    if (cached == null) return null;
    return parseCategoriesPayload(cached);
  }

  ({
    List<HomeNewLaunchCollection> collections,
    List<HomeProduct> newLaunchProducts,
  })? readCachedNewLaunches() {
    final cached = _cache?.getHomeSectionJson(
      _newLaunchesCacheKey,
      maxAge: const Duration(minutes: 15),
    );
    if (cached == null) return null;
    return parseNewLaunchesPayload(cached);
  }

  List<HomeProduct>? readCachedProducts() {
    final cached = _cache?.getHomeSectionJson(
      _productsCacheKey,
      maxAge: const Duration(minutes: 15),
    );
    if (cached == null) return null;
    return parseProductsPayload(cached);
  }

  ({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})?
      readCachedDeals() {
    final cached = _cache?.getHomeSectionJson(
      _dealsCacheKey,
      maxAge: const Duration(minutes: 15),
    );
    if (cached == null) return null;
    return parseDealsPayload(cached);
  }

  Future<({List<HomeBanner> banners, String? storeCity})> fetchBanners({
    CancelToken? cancelToken,
  }) async {
    final data = await _apiClient.get<dynamic>(
      ApiEndpoints.storeConfig,
      headers: _compactHeaders,
      cancelToken: cancelToken,
    );
    if (data is Map<String, dynamic>) {
      _hasFetchedStoreConfig = true;
      _latestStorefrontCms = HomeStorefrontCmsContentModel.fromConfigJson(data);
      await _cache?.saveHomeSectionJson(_bannersCacheKey, data);
    }
    return parseBannersPayload(data);
  }

  ({List<HomeBanner> banners, String? storeCity}) parseBannersPayload(
    dynamic data,
  ) {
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
    parsed.sort((a, b) => a.position.compareTo(b.position));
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
      headers: _compactHeaders,
      cancelToken: cancelToken,
    );
    if (data is Map<String, dynamic>) {
      await _cache?.saveHomeSectionJson(_categoriesCacheKey, data);
    }
    return parseCategoriesPayload(data);
  }

  ({
    List<HomeCategory> quickCategories,
    List<HomeCategory> exploreCategories,
  }) parseCategoriesPayload(dynamic data) {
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
      headers: _compactHeaders,
      cancelToken: cancelToken,
    );
    if (data is Map<String, dynamic>) {
      await _cache?.saveHomeSectionJson(_newLaunchesCacheKey, data);
    }
    return parseNewLaunchesPayload(data);
  }

  ({
    List<HomeNewLaunchCollection> collections,
    List<HomeProduct> newLaunchProducts,
  }) parseNewLaunchesPayload(dynamic data) {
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
      headers: _compactHeaders,
      cancelToken: cancelToken,
    );
    if (page == 1 && sortBy == null && data is List) {
      await _cache?.saveHomeSectionJson(_productsCacheKey, data);
    }
    return parseProductsPayload(data);
  }

  Future<
      ({
        List<HomeProduct> items,
        int page,
        int total,
        int totalPages,
        bool hasMore,
      })> fetchPagedDiscoveryProducts({
    int page = 1,
    int limit = 10,
    required String seed,
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        'sortBy': 'random',
        'seed': seed,
      },
      headers: _compactHeaders,
      cancelToken: cancelToken,
      unwrap: false,
      retryOnTransient: false,
    );

    if (raw is Map<String, dynamic>) {
      final items = parseProductsPayload(raw['data']);
      final meta = raw['meta'] is Map<String, dynamic>
          ? raw['meta'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final parsedPage = (meta['page'] as num?)?.toInt() ?? page;
      final total = (meta['total'] as num?)?.toInt() ?? items.length;
      final totalPages = (meta['totalPages'] as num?)?.toInt() ??
          (limit > 0 ? (total / limit).ceil() : 1);
      final hasMore = (meta['hasMore'] as bool?) ??
          (meta.isNotEmpty ? parsedPage < totalPages : items.length >= limit);
      return (
        items: items,
        page: parsedPage,
        total: total,
        totalPages: totalPages,
        hasMore: hasMore,
      );
    }

    final items = parseProductsPayload(raw);
    return (
      items: items,
      page: page,
      total: items.length,
      totalPages: 1,
      hasMore: items.length >= limit,
    );
  }

  List<HomeProduct> parseProductsPayload(dynamic data) {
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
      headers: _compactHeaders,
      cancelToken: cancelToken,
    );
    if (data is Map<String, dynamic>) {
      await _cache?.saveHomeSectionJson(_dealsCacheKey, data);
    }
    return parseDealsPayload(data);
  }

  ({List<HomeDealOffer> offers, List<HomeProduct> dealProducts})
      parseDealsPayload(dynamic data) {
    if (data is! Map<String, dynamic>) {
      return (
        offers: const <HomeDealOffer>[],
        dealProducts: const <HomeProduct>[]
      );
    }

    final now = DateTime.now();
    final offers = <HomeDealOffer>[];
    final rawCoupons = data['coupons'];
    if (rawCoupons is List) {
      for (final item in rawCoupons) {
        if (item is Map<String, dynamic> &&
            item['isActive'] != false &&
            item['isExpired'] != true) {
          final code = (item['code'] ?? '').toString().trim();
          final title =
              (item['description'] ?? item['title'] ?? code).toString().trim();
          final endDate = _tryParseDate(item['expiryDate'] ?? item['endDate']);
          final startDate = _tryParseDate(item['startDate']);
          if (startDate != null && startDate.isAfter(now)) continue;
          if (endDate != null && !endDate.isAfter(now)) continue;
          if (code.isNotEmpty && title.isNotEmpty) {
            offers.add(
              HomeDealOffer(
                id: (item['id'] ?? code).toString(),
                code: code,
                title: title,
                description: (item['badge'] ?? '').toString().trim(),
                startDate: startDate,
                endDate: endDate,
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
                'ACTIVE' &&
            item['isExpired'] != true) {
          final title = (item['title'] ?? item['name'] ?? '').toString().trim();
          final startDate = _tryParseDate(item['startDate']);
          final endDate = _tryParseDate(item['endDate']);
          if (startDate != null && startDate.isAfter(now)) continue;
          if (endDate != null && !endDate.isAfter(now)) continue;
          final rawApplicable = item['applicableProductIds'];
          final applicableIds = rawApplicable is List
              ? rawApplicable
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList(growable: false)
              : const <String>[];
          if (title.isNotEmpty) {
            offers.add(
              HomeDealOffer(
                id: (item['id'] ?? title).toString(),
                code: (item['code'] ?? 'OFFER').toString().trim(),
                title: title,
                description: (item['subtitle'] ?? item['description'] ?? '')
                    .toString()
                    .trim(),
                startDate: startDate,
                endDate: endDate,
                applicableProductIds: applicableIds,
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
          if (model != null) {
            if (model.dealStartDate != null && model.dealStartDate!.isAfter(now)) {
              continue;
            }
            if (model.dealEndDate != null && !model.dealEndDate!.isAfter(now)) {
              continue;
            }
            dealProducts.add(model);
          }
        }
      }
    }

    return (offers: offers, dealProducts: dealProducts);
  }

  static DateTime? _tryParseDate(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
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
