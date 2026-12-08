import 'dart:async';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/connectivity_provider.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/home_remote_datasource.dart';
import '../../data/repositories/home_repository_impl.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';

final homeRemoteDataSourceProvider = Provider<HomeRemoteDataSource>((ref) {
  return HomeRemoteDataSource(
    apiClient: ref.watch(apiClientProvider),
    cache: ref.watch(localCacheProvider),
  );
});

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepositoryImpl(remote: ref.watch(homeRemoteDataSourceProvider));
});

class HomeState {
  final HomeSectionSlice<List<HomeBanner>> banners;
  final HomeSectionSlice<List<HomeCategory>> quickCategories;
  final HomeSectionSlice<List<HomeCategory>> exploreCategories;
  final HomeSectionSlice<List<HomeNewLaunchCollection>> newLaunches;
  final HomeSectionSlice<List<HomeDealOffer>> dealOffers;
  final HomeSectionSlice<List<HomeProduct>> dealProducts;
  final HomeSectionSlice<List<HomeProduct>> featuredProducts;
  final HomeSectionSlice<List<HomeProduct>> popularProducts;
  final HomeStorefrontCmsContent cmsContent;
  final Set<String> dismissedAnnouncementIds;
  final int selectedCollectionIndex;
  final HomeDeliveryLocation deliveryLocation;
  final int unreadNotificationCount;
  final List<String> recentSearches;
  final bool isRefreshing;
  final String? globalNetworkError;
  final List<HomeProduct> discoveryProducts;
  final int discoveryPage;
  final bool discoveryHasMore;
  final bool isDiscoveryLoading;
  final bool isDiscoveryLoadingMore;
  final String? discoveryError;
  final List<HomeProduct> dealOfTheDayProducts;
  final DateTime? dealOfTheDayEndsAt;

  const HomeState({
    this.banners = const HomeSectionSlice(data: [], isLoading: true),
    this.quickCategories = const HomeSectionSlice(data: [], isLoading: true),
    this.exploreCategories = const HomeSectionSlice(data: [], isLoading: true),
    this.newLaunches = const HomeSectionSlice(data: [], isLoading: true),
    this.dealOffers = const HomeSectionSlice(data: [], isLoading: true),
    this.dealProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.featuredProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.popularProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.cmsContent = const HomeStorefrontCmsContent(),
    this.dismissedAnnouncementIds = const {},
    this.selectedCollectionIndex = 0,
    this.deliveryLocation = const HomeDeliveryLocation.unselected(),
    this.unreadNotificationCount = 0,
    this.recentSearches = const [],
    this.isRefreshing = false,
    this.globalNetworkError,
    this.discoveryProducts = const [],
    this.discoveryPage = 0,
    this.discoveryHasMore = true,
    this.isDiscoveryLoading = false,
    this.isDiscoveryLoadingMore = false,
    this.discoveryError,
    this.dealOfTheDayProducts = const [],
    this.dealOfTheDayEndsAt,
  });

  bool get isInitialLoading =>
      banners.isLoading &&
      exploreCategories.isLoading &&
      featuredProducts.isLoading &&
      newLaunches.isLoading;

  HomeNewLaunchCollection? get activeCollection {
    if (newLaunches.data.isEmpty) return null;
    final idx = selectedCollectionIndex.clamp(0, newLaunches.data.length - 1);
    return newLaunches.data[idx];
  }

  HomeState copyWith({
    HomeSectionSlice<List<HomeBanner>>? banners,
    HomeSectionSlice<List<HomeCategory>>? quickCategories,
    HomeSectionSlice<List<HomeCategory>>? exploreCategories,
    HomeSectionSlice<List<HomeNewLaunchCollection>>? newLaunches,
    HomeSectionSlice<List<HomeDealOffer>>? dealOffers,
    HomeSectionSlice<List<HomeProduct>>? dealProducts,
    HomeSectionSlice<List<HomeProduct>>? featuredProducts,
    HomeSectionSlice<List<HomeProduct>>? popularProducts,
    HomeStorefrontCmsContent? cmsContent,
    Set<String>? dismissedAnnouncementIds,
    int? selectedCollectionIndex,
    HomeDeliveryLocation? deliveryLocation,
    int? unreadNotificationCount,
    List<String>? recentSearches,
    bool? isRefreshing,
    String? globalNetworkError,
    bool clearGlobalNetworkError = false,
    List<HomeProduct>? discoveryProducts,
    int? discoveryPage,
    bool? discoveryHasMore,
    bool? isDiscoveryLoading,
    bool? isDiscoveryLoadingMore,
    String? discoveryError,
    bool clearDiscoveryError = false,
    List<HomeProduct>? dealOfTheDayProducts,
    DateTime? dealOfTheDayEndsAt,
    bool clearDealOfTheDayEndsAt = false,
  }) {
    return HomeState(
      banners: banners ?? this.banners,
      quickCategories: quickCategories ?? this.quickCategories,
      exploreCategories: exploreCategories ?? this.exploreCategories,
      newLaunches: newLaunches ?? this.newLaunches,
      dealOffers: dealOffers ?? this.dealOffers,
      dealProducts: dealProducts ?? this.dealProducts,
      featuredProducts: featuredProducts ?? this.featuredProducts,
      popularProducts: popularProducts ?? this.popularProducts,
      cmsContent: cmsContent ?? this.cmsContent,
      dismissedAnnouncementIds:
          dismissedAnnouncementIds ?? this.dismissedAnnouncementIds,
      selectedCollectionIndex:
          selectedCollectionIndex ?? this.selectedCollectionIndex,
      deliveryLocation: deliveryLocation ?? this.deliveryLocation,
      unreadNotificationCount:
          unreadNotificationCount ?? this.unreadNotificationCount,
      recentSearches: recentSearches ?? this.recentSearches,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      globalNetworkError: clearGlobalNetworkError
          ? null
          : (globalNetworkError ?? this.globalNetworkError),
      discoveryProducts: discoveryProducts ?? this.discoveryProducts,
      discoveryPage: discoveryPage ?? this.discoveryPage,
      discoveryHasMore: discoveryHasMore ?? this.discoveryHasMore,
      isDiscoveryLoading: isDiscoveryLoading ?? this.isDiscoveryLoading,
      isDiscoveryLoadingMore:
          isDiscoveryLoadingMore ?? this.isDiscoveryLoadingMore,
      discoveryError:
          clearDiscoveryError ? null : (discoveryError ?? this.discoveryError),
      dealOfTheDayProducts: dealOfTheDayProducts ?? this.dealOfTheDayProducts,
      dealOfTheDayEndsAt: clearDealOfTheDayEndsAt
          ? null
          : (dealOfTheDayEndsAt ?? this.dealOfTheDayEndsAt),
    );
  }
}

class HomeNotifier extends Notifier<HomeState> {
  static const int _discoveryPageLimit = 10;

  CancelToken? _activeToken;
  CancelToken? _discoveryToken;
  bool _loadedOnce = false;
  bool _isDiscoveryFetching = false;
  DateTime? _lastResumeSyncAt;
  String _discoverySeed = '';
  final Set<String> _inFlightSections = <String>{};
  final Set<String> _seenDiscoveryIds = <String>{};

  static String _generateSessionSeed() {
    final rand = math.Random().nextInt(0x7fffffff);
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$rand';
  }

  @override
  HomeState build() {
    _discoverySeed = _generateSessionSeed();
    ref.onDispose(() {
      _activeToken?.cancel('Home provider disposed');
      _discoveryToken?.cancel('Home provider disposed');
      _inFlightSections.clear();
      _isDiscoveryFetching = false;
    });

    final cache = ref.read(localCacheProvider);
    final remote = ref.read(homeRemoteDataSourceProvider);
    final cachedBanners = remote.readCachedBanners();
    final cachedCms = remote.readCachedStorefrontCms();
    final cachedCategories = remote.readCachedCategories();
    final cachedNewLaunches = remote.readCachedNewLaunches();
    final cachedDeals = remote.readCachedDeals();
    final cachedProducts = remote.readCachedProducts();

    final cachedSplit = _splitFeaturedAndPopular(cachedProducts ?? const []);
    final initialDealSlice = _computeDealOfTheDay(
      dealProducts: cachedDeals?.dealProducts ?? const [],
      catalogProducts: cachedProducts ?? const [],
      offers: cachedDeals?.offers ?? const [],
    );

    final initialLoc = cache.hasExplicitLocationSelection
        ? HomeDeliveryLocation(
            id: cache.selectedAddressId,
            label: cache.selectedLocationLabel,
            city: cache.selectedCity,
            pincode: cache.selectedPincode,
            locality: cache.selectedLocality,
            etaMinutes: cache.selectedEtaMinutes,
            etaText: cache.selectedEtaText,
            isServiceable: cache.selectedIsServiceable,
            hasSelection: true,
          )
        : const HomeDeliveryLocation.unselected();

    // React cleanly to login/logout transitions for notifications & saved default location
    ref.listen(authFoundationProvider, (prev, next) {
      if (prev?.isAuthenticated != next.isAuthenticated) {
        if (next.isAuthenticated) {
          unawaited(_refreshCustomerContext());
        } else {
          state = state.copyWith(unreadNotificationCount: 0);
        }
      }
    });

    // Recover failed/empty Home sections cleanly when connectivity comes back online.
    ref.listen<bool>(isOfflineProvider, (wasOffline, isOffline) {
      if (wasOffline == true && !isOffline) {
        unawaited(_retryFailedOrEmptySections());
      }
    });

    ref.listen<int>(
      appShellProvider.select((s) => s.unreadNotifications),
      (_, nextCount) {
        if (state.unreadNotificationCount != nextCount) {
          state = state.copyWith(unreadNotificationCount: nextCount);
        }
      },
    );

    // Keep Home delivery location synced whenever active pincode/city/address updates anywhere in app.
    ref.listen<(String, String, String?, int, String, bool, String, String)>(
      appShellProvider.select((s) => (
            s.pincode,
            s.city,
            s.selectedAddressId,
            s.etaMinutes,
            s.etaText,
            s.isServiceable,
            s.locality,
            s.locationLabel,
          )),
      (prev, next) {
        if (prev == next) return;
        final (pin, city, addrId, etaMins, etaTxt, serviceable, loc, lbl) =
            next;
        if (pin.isEmpty && city.isEmpty) return;
        final current = state.deliveryLocation;
        if (current.pincode != pin ||
            current.city != city ||
            current.id != addrId ||
            current.etaMinutes != etaMins ||
            current.isServiceable != serviceable ||
            current.locality != loc) {
          state = state.copyWith(
            deliveryLocation: HomeDeliveryLocation(
              id: (addrId != null && addrId.isNotEmpty) ? addrId : null,
              label: lbl.isNotEmpty
                  ? lbl
                  : (current.label.isNotEmpty ? current.label : 'Delivery Site'),
              city: city,
              pincode: pin,
              locality: loc,
              etaMinutes: etaMins,
              etaText: etaTxt,
              isServiceable: serviceable,
              hasSelection: true,
            ),
          );
        }
      },
    );

    // Sync CMS updates dynamically when Admin publishes/unpublishes Website Content.
    ref.listen<OrderSocketUiState>(orderSocketProvider, (_, nextSocket) {
      if (nextSocket.latestEvent?.eventName == 'content.published') {
        unawaited(
          ref.read(homeRemoteDataSourceProvider).invalidateStorefrontCmsCache(),
        );
        unawaited(retryBanners());
      }
    });

    return HomeState(
      banners: cachedBanners != null
          ? HomeSectionSlice(data: cachedBanners.banners, isLoading: false)
          : const HomeSectionSlice(data: [], isLoading: true),
      cmsContent: cachedCms ?? const HomeStorefrontCmsContent(),
      quickCategories: cachedCategories != null
          ? HomeSectionSlice(
              data: cachedCategories.quickCategories,
              isLoading: false,
            )
          : const HomeSectionSlice(data: [], isLoading: true),
      exploreCategories: cachedCategories != null
          ? HomeSectionSlice(
              data: cachedCategories.exploreCategories,
              isLoading: false,
            )
          : const HomeSectionSlice(data: [], isLoading: true),
      newLaunches: cachedNewLaunches != null
          ? HomeSectionSlice(
              data: cachedNewLaunches.collections,
              isLoading: false,
            )
          : const HomeSectionSlice(data: [], isLoading: true),
      dealOffers: cachedDeals != null
          ? HomeSectionSlice(data: cachedDeals.offers, isLoading: false)
          : const HomeSectionSlice(data: [], isLoading: true),
      dealProducts: cachedDeals != null
          ? HomeSectionSlice(data: cachedDeals.dealProducts, isLoading: false)
          : const HomeSectionSlice(data: [], isLoading: true),
      featuredProducts: cachedProducts != null
          ? HomeSectionSlice(data: cachedSplit.featured, isLoading: false)
          : const HomeSectionSlice(data: [], isLoading: true),
      popularProducts: cachedProducts != null
          ? HomeSectionSlice(data: cachedSplit.popular, isLoading: false)
          : const HomeSectionSlice(data: [], isLoading: true),
      dealOfTheDayProducts: initialDealSlice.products,
      dealOfTheDayEndsAt: initialDealSlice.endsAt,
      deliveryLocation: initialLoc,
      recentSearches: cache.getSearchHistory(),
    );
  }

  ({List<HomeProduct> products, DateTime? endsAt}) _computeDealOfTheDay({
    required List<HomeProduct> dealProducts,
    required List<HomeProduct> catalogProducts,
    required List<HomeDealOffer> offers,
  }) {
    final now = DateTime.now();
    final combined = <HomeProduct>[];
    final seenIds = <String>{};

    // Prioritize explicitly curated Deal of the Day products first, then qualified >=10% deal SKUs.
    final candidates = [...dealProducts, ...catalogProducts];
    candidates.sort((a, b) {
      if (a.isDealOfTheDay != b.isDealOfTheDay) {
        return a.isDealOfTheDay ? -1 : 1;
      }
      return b.discountPercent.compareTo(a.discountPercent);
    });

    for (final p in candidates) {
      if (p.isActiveDealAt(now) && seenIds.add(p.id)) {
        combined.add(p);
      }
    }

    final limited = combined.take(10).toList();
    if (limited.isEmpty) {
      return (products: const <HomeProduct>[], endsAt: null);
    }

    DateTime? earliestEnd;
    for (final p in limited) {
      final end = p.dealEndDate;
      if (end != null && end.isAfter(now)) {
        if (earliestEnd == null || end.isBefore(earliestEnd)) {
          earliestEnd = end;
        }
      }
    }

    final activeOffers = offers.where((o) => o.isCurrentlyActive(now)).toList();
    for (final p in limited) {
      for (final offer in activeOffers) {
        if (offer.endDate != null &&
            offer.endDate!.isAfter(now) &&
            (offer.applicableProductIds.isEmpty ||
                offer.applicableProductIds.contains(p.id))) {
          if (earliestEnd == null || offer.endDate!.isBefore(earliestEnd)) {
            earliestEnd = offer.endDate!;
          }
        }
      }
    }

    return (products: limited, endsAt: earliestEnd);
  }

  void _syncDealOfTheDay() {
    final computed = _computeDealOfTheDay(
      dealProducts: state.dealProducts.data,
      catalogProducts: [
        ...state.featuredProducts.data,
        ...state.popularProducts.data,
      ],
      offers: state.dealOffers.data,
    );
    state = state.copyWith(
      dealOfTheDayProducts: computed.products,
      dealOfTheDayEndsAt: computed.endsAt,
      clearDealOfTheDayEndsAt: computed.endsAt == null,
    );
  }

  void refreshExpiredDeals() {
    _syncDealOfTheDay();
    if (state.dealOfTheDayEndsAt == null) {
      unawaited(retryDeals());
    }
  }

  ({List<HomeProduct> featured, List<HomeProduct> popular})
      _splitFeaturedAndPopular(List<HomeProduct> products) {
    final popular = products.where((p) => p.isBestSeller).toList();
    final featuredPool =
        products.where((p) => !popular.any((pop) => pop.id == p.id)).toList();
    final featured =
        (featuredPool.isNotEmpty ? featuredPool : products).take(10).toList();
    return (featured: featured, popular: popular);
  }

  Future<void> _retryFailedOrEmptySections() async {
    final futures = <Future<void>>[];
    if (state.banners.errorMessage != null || state.banners.data.isEmpty) {
      futures.add(retryBanners());
    }
    if (state.exploreCategories.errorMessage != null ||
        state.exploreCategories.data.isEmpty) {
      futures.add(retryCategories());
    }
    if (state.newLaunches.errorMessage != null) {
      futures.add(retryNewLaunches());
    }
    if (state.dealOffers.errorMessage != null) {
      futures.add(retryDeals());
    }
    if (state.featuredProducts.errorMessage != null ||
        state.featuredProducts.data.isEmpty) {
      futures.add(retryProducts());
    }
    if (futures.isEmpty) return;
    await Future.wait(futures);
  }

  Future<void> recoverOnResume() async {
    final now = DateTime.now();
    if (_lastResumeSyncAt != null &&
        now.difference(_lastResumeSyncAt!) < const Duration(seconds: 5)) {
      return;
    }
    _lastResumeSyncAt = now;
    await Future.wait([
      retryBanners(),
      _retryFailedOrEmptySections(),
    ]);
  }

  Future<void> loadInitial() async {
    if (_loadedOnce) return;
    _loadedOnce = true;
    await _fetchAllSections(isRefresh: false);
  }

  Future<void> refreshAll() => _fetchAllSections(isRefresh: true);

  Future<void> _fetchAllSections({required bool isRefresh}) async {
    if (_activeToken != null && !_activeToken!.isCancelled) {
      _activeToken?.cancel('Refreshing home');
      _inFlightSections.clear();
    }
    final token = CancelToken();
    _activeToken = token;

    if (isRefresh) {
      _discoverySeed = _generateSessionSeed();
      _seenDiscoveryIds.clear();
      if (_discoveryToken != null && !_discoveryToken!.isCancelled) {
        _discoveryToken?.cancel('Refreshing home');
      }
      _isDiscoveryFetching = false;
      unawaited(
        ref.read(homeRemoteDataSourceProvider).invalidateStorefrontCmsCache(),
      );
      state = state.copyWith(
        isRefreshing: true,
        clearGlobalNetworkError: true,
        discoveryProducts: const [],
        discoveryPage: 0,
        discoveryHasMore: true,
        clearDiscoveryError: true,
      );
    }

    await Future.wait([
      retryBanners(cancelToken: token),
      retryCategories(cancelToken: token),
      retryNewLaunches(cancelToken: token),
      retryDeals(cancelToken: token),
      retryProducts(cancelToken: token),
      _loadDiscoveryFeedPage(page: 1, reset: true),
      if (ref.read(authFoundationProvider).isAuthenticated)
        _refreshCustomerContext(cancelToken: token),
    ]);

    if (token.isCancelled || !ref.mounted) return;

    final allFailedEmpty = state.banners.errorMessage != null &&
        state.exploreCategories.errorMessage != null &&
        state.featuredProducts.errorMessage != null &&
        state.exploreCategories.data.isEmpty &&
        state.featuredProducts.data.isEmpty;

    final primaryError = state.exploreCategories.errorMessage ??
        state.featuredProducts.errorMessage ??
        state.banners.errorMessage;

    state = state.copyWith(
      isRefreshing: false,
      globalNetworkError: allFailedEmpty
          ? (primaryError ??
              'Unable to connect to BUILDORA 60 services. Check your connection and retry.')
          : null,
      clearGlobalNetworkError: !allFailedEmpty,
    );
  }

  Future<void> retryBanners({CancelToken? cancelToken}) async {
    if (!_inFlightSections.add('banners')) return;
    state = state.copyWith(
      banners: state.banners.copyWith(
        isLoading: state.banners.data.isEmpty,
        clearError: true,
      ),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadBanners(cancelToken: cancelToken);
      if (!ref.mounted) return;
      final remote = ref.read(homeRemoteDataSourceProvider);
      state = state.copyWith(
        banners: HomeSectionSlice(data: res.banners, isLoading: false),
        cmsContent: remote.hasFetchedStoreConfig
            ? remote.latestStorefrontCms
            : state.cmsContent,
        clearGlobalNetworkError: true,
      );
      if (remote.hasFetchedStoreConfig) {
        ref.read(appShellProvider.notifier).updateStoreThresholds(
              freeDeliveryThreshold:
                  remote.latestStorefrontCms.freeDeliveryThreshold,
              clearFreeDeliveryThreshold:
                  remote.latestStorefrontCms.freeDeliveryThreshold == null,
              deliveryCharge: remote.latestStorefrontCms.deliveryCharge,
              codEnabled: remote.latestStorefrontCms.codEnabled,
              codMaxOrderValue: remote.latestStorefrontCms.codMaxOrderValue,
            );
      }
    } catch (e) {
      if (e is RequestCancelledException || !ref.mounted) return;
      state = state.copyWith(
        banners: state.banners.copyWith(
          isLoading: false,
          errorMessage: state.banners.data.isNotEmpty
              ? null
              : _friendlyMessage(e, 'Unable to load promotions right now.'),
        ),
      );
    } finally {
      _inFlightSections.remove('banners');
    }
  }

  Future<void> retryCategories({CancelToken? cancelToken}) async {
    if (!_inFlightSections.add('categories')) return;
    state = state.copyWith(
      quickCategories: state.quickCategories.copyWith(
        isLoading: state.quickCategories.data.isEmpty,
        clearError: true,
      ),
      exploreCategories: state.exploreCategories.copyWith(
        isLoading: state.exploreCategories.data.isEmpty,
        clearError: true,
      ),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadCategories(cancelToken: cancelToken);
      if (!ref.mounted) return;
      state = state.copyWith(
        quickCategories: HomeSectionSlice(
          data: res.quickCategories,
          isLoading: false,
        ),
        exploreCategories: HomeSectionSlice(
          data: res.exploreCategories,
          isLoading: false,
        ),
        clearGlobalNetworkError: true,
      );
    } catch (e) {
      if (e is RequestCancelledException || !ref.mounted) return;
      final msg = _friendlyMessage(e, 'Unable to load categories right now.');
      state = state.copyWith(
        quickCategories: state.quickCategories.copyWith(
          isLoading: false,
          errorMessage: state.quickCategories.data.isNotEmpty ? null : msg,
        ),
        exploreCategories: state.exploreCategories.copyWith(
          isLoading: false,
          errorMessage: state.exploreCategories.data.isNotEmpty ? null : msg,
        ),
      );
    } finally {
      _inFlightSections.remove('categories');
    }
  }

  Future<void> retryNewLaunches({CancelToken? cancelToken}) async {
    if (!_inFlightSections.add('newLaunches')) return;
    state = state.copyWith(
      newLaunches: state.newLaunches.copyWith(
        isLoading: state.newLaunches.data.isEmpty,
        clearError: true,
      ),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadNewLaunches(cancelToken: cancelToken);
      if (!ref.mounted) return;
      state = state.copyWith(
        newLaunches: HomeSectionSlice(data: res.collections, isLoading: false),
        selectedCollectionIndex: 0,
        clearGlobalNetworkError: true,
      );
    } catch (e) {
      if (e is RequestCancelledException || !ref.mounted) return;
      state = state.copyWith(
        newLaunches: state.newLaunches.copyWith(
          isLoading: false,
          errorMessage: state.newLaunches.data.isNotEmpty
              ? null
              : _friendlyMessage(e, 'Unable to load New Launches.'),
        ),
      );
    } finally {
      _inFlightSections.remove('newLaunches');
    }
  }

  Future<void> retryDeals({CancelToken? cancelToken}) async {
    if (!_inFlightSections.add('deals')) return;
    state = state.copyWith(
      dealOffers: state.dealOffers.copyWith(
        isLoading: state.dealOffers.data.isEmpty,
        clearError: true,
      ),
      dealProducts: state.dealProducts.copyWith(
        isLoading: state.dealProducts.data.isEmpty,
        clearError: true,
      ),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadDeals(cancelToken: cancelToken);
      if (!ref.mounted) return;
      state = state.copyWith(
        dealOffers: HomeSectionSlice(data: res.offers, isLoading: false),
        dealProducts:
            HomeSectionSlice(data: res.dealProducts, isLoading: false),
      );
      _syncDealOfTheDay();
    } catch (e) {
      if (e is RequestCancelledException || !ref.mounted) return;
      final msg = _friendlyMessage(e, 'Unable to load offers right now.');
      state = state.copyWith(
        dealOffers: state.dealOffers.copyWith(
          isLoading: false,
          errorMessage: state.dealOffers.data.isNotEmpty ? null : msg,
        ),
        dealProducts: state.dealProducts.copyWith(
          isLoading: false,
          errorMessage: state.dealProducts.data.isNotEmpty ? null : msg,
        ),
      );
    } finally {
      _inFlightSections.remove('deals');
    }
  }

  Future<void> loadMoreDiscoveryProducts({bool retry = false}) async {
    if (_isDiscoveryFetching) return;
    if (!state.discoveryHasMore && !retry) return;
    if (state.discoveryError != null && !retry) return;
    final nextPage = state.discoveryPage < 1 ? 1 : state.discoveryPage + 1;
    await _loadDiscoveryFeedPage(
      page: nextPage,
      reset: state.discoveryProducts.isEmpty && nextPage == 1,
    );
  }

  Future<void> _loadDiscoveryFeedPage({
    required int page,
    bool reset = false,
  }) async {
    if (_isDiscoveryFetching) return;
    _isDiscoveryFetching = true;

    final token = CancelToken();
    _discoveryToken = token;

    if (reset) {
      state = state.copyWith(
        isDiscoveryLoading: true,
        isDiscoveryLoadingMore: false,
        clearDiscoveryError: true,
      );
    } else {
      state = state.copyWith(
        isDiscoveryLoadingMore: true,
        clearDiscoveryError: true,
      );
    }

    try {
      final res = await ref.read(homeRepositoryProvider).loadDiscoveryProductsPage(
            page: page,
            limit: _discoveryPageLimit,
            seed: _discoverySeed,
            cancelToken: token,
          );
      if (token.isCancelled || !ref.mounted) return;

      final combined = reset ? <HomeProduct>[] : [...state.discoveryProducts];
      if (reset) {
        _seenDiscoveryIds.clear();
      }
      var addedCount = 0;
      for (final prod in res.items) {
        if (_seenDiscoveryIds.add(prod.id)) {
          combined.add(prod);
          addedCount++;
        }
      }

      // Stop if backend has no further pages OR a non-first batch returned zero unseen IDs.
      final hasMore =
          res.hasMore && (addedCount > 0 || page == 1) && res.items.isNotEmpty;

      state = state.copyWith(
        discoveryProducts: combined,
        discoveryPage: page,
        discoveryHasMore: hasMore,
        isDiscoveryLoading: false,
        isDiscoveryLoadingMore: false,
        clearDiscoveryError: true,
      );
    } catch (e) {
      if (e is RequestCancelledException || token.isCancelled || !ref.mounted) {
        return;
      }
      state = state.copyWith(
        isDiscoveryLoading: false,
        isDiscoveryLoadingMore: false,
        discoveryError:
            _friendlyMessage(e, 'Unable to load more products right now.'),
      );
    } finally {
      if (identical(_discoveryToken, token)) {
        _isDiscoveryFetching = false;
      }
    }
  }

  Future<void> retryProducts({CancelToken? cancelToken}) async {
    if (!_inFlightSections.add('products')) return;
    state = state.copyWith(
      featuredProducts: state.featuredProducts.copyWith(
        isLoading: state.featuredProducts.data.isEmpty,
        clearError: true,
      ),
      popularProducts: state.popularProducts.copyWith(
        isLoading: state.popularProducts.data.isEmpty,
        clearError: true,
      ),
    );
    try {
      final products = await ref.read(homeRepositoryProvider).loadProducts(
            page: 1,
            limit: 24,
            cancelToken: cancelToken,
          );
      if (!ref.mounted) return;

      final split = _splitFeaturedAndPopular(products);

      state = state.copyWith(
        featuredProducts: HomeSectionSlice(
          data: split.featured,
          isLoading: false,
        ),
        popularProducts: HomeSectionSlice(
          data: split.popular,
          isLoading: false,
        ),
        clearGlobalNetworkError: true,
      );
      _syncDealOfTheDay();
    } catch (e) {
      if (e is RequestCancelledException || !ref.mounted) return;
      final msg = _friendlyMessage(e, 'Unable to load products right now.');
      state = state.copyWith(
        featuredProducts: state.featuredProducts.copyWith(
          isLoading: false,
          errorMessage: state.featuredProducts.data.isNotEmpty ? null : msg,
        ),
        popularProducts: state.popularProducts.copyWith(
          isLoading: false,
          errorMessage: state.popularProducts.data.isNotEmpty ? null : msg,
        ),
      );
    } finally {
      _inFlightSections.remove('products');
    }
  }

  Future<void> _refreshCustomerContext({CancelToken? cancelToken}) async {
    final repo = ref.read(homeRepositoryProvider);
    final cache = ref.read(localCacheProvider);

    try {
      final count =
          await repo.loadUnreadNotificationCount(cancelToken: cancelToken);
      if (!ref.mounted) return;
      ref.read(appShellProvider.notifier).setUnreadNotifications(count);
      state = state.copyWith(unreadNotificationCount: count);
    } catch (_) {
      // Non-blocking: notifications endpoint failure does not block Home rendering.
    }

    if (!ref.mounted) return;
    // Respect customer's manually chosen local location; only hydrate from saved
    // default address when no location has been explicitly selected yet.
    if (!state.deliveryLocation.hasSelection &&
        !cache.hasExplicitLocationSelection) {
      try {
        final addr =
            await repo.loadDefaultAddressLocation(cancelToken: cancelToken);
        if (!ref.mounted) return;
        if (addr != null && addr.hasSelection) {
          state = state.copyWith(deliveryLocation: addr);
        }
      } catch (_) {
        // Non-blocking fallback stays at "Select Location".
      }
    }
  }

  void selectNewLaunchCollection(int index) {
    state = state.copyWith(selectedCollectionIndex: index);
  }

  void dismissAnnouncement(String id) {
    if (state.dismissedAnnouncementIds.contains(id)) return;
    state = state.copyWith(
      dismissedAnnouncementIds: {...state.dismissedAnnouncementIds, id},
    );
  }

  Future<void> recordSearchTerm(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;
    await ref.read(localCacheProvider).addSearchTerm(clean);
    state = state.copyWith(
      recentSearches: ref.read(localCacheProvider).getSearchHistory(),
    );
  }

  Future<void> updateDeliveryLocation({
    required String city,
    required String pincode,
    String? addressId,
    String label = 'Delivery Site',
    String locality = '',
    bool? isServiceable,
    int? etaMinutes,
    String? etaText,
    String? deliveryMessage,
    double? freeDeliveryThreshold,
    double? deliveryCharge,
    String? assignedWarehouse,
    bool? codEnabled,
    double? codMaxOrderValue,
  }) async {
    final normalizedAddrId =
        addressId != null && addressId.isNotEmpty ? addressId : '';
    await ref.read(appShellProvider.notifier).updateLocation(
          pincode: pincode,
          city: city,
          addressId: normalizedAddrId,
          locality: locality,
          locationLabel: label,
          isServiceable: isServiceable,
          etaMinutes: etaMinutes,
          etaText: etaText,
          deliveryMessage: deliveryMessage,
          freeDeliveryThreshold: freeDeliveryThreshold,
          deliveryCharge: deliveryCharge,
          assignedWarehouse: assignedWarehouse,
          codEnabled: codEnabled,
          codMaxOrderValue: codMaxOrderValue,
        );
    if (!ref.mounted) return;
    final updatedShell = ref.read(appShellProvider);
    state = state.copyWith(
      deliveryLocation: HomeDeliveryLocation(
        id: normalizedAddrId.isNotEmpty ? normalizedAddrId : null,
        label: label,
        city: city,
        pincode: pincode,
        locality: locality.isNotEmpty ? locality : updatedShell.locality,
        etaMinutes: etaMinutes ?? updatedShell.etaMinutes,
        etaText: etaText ?? updatedShell.etaText,
        isServiceable: isServiceable ?? updatedShell.isServiceable,
        hasSelection: true,
      ),
    );
    // Refresh location-dependent product availability & deals dynamically.
    unawaited(Future.wait([retryProducts(), retryDeals()]));
  }

  String _friendlyMessage(Object error, String fallback) {
    if (error is ApiException) return error.message;
    return fallback;
  }
}

final homeProvider = NotifierProvider<HomeNotifier, HomeState>(
  HomeNotifier.new,
);
