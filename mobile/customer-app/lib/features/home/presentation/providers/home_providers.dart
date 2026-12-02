import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/home_remote_datasource.dart';
import '../../data/repositories/home_repository_impl.dart';
import '../../domain/entities/home_entities.dart';
import '../../domain/repositories/home_repository.dart';

final homeRemoteDataSourceProvider = Provider<HomeRemoteDataSource>((ref) {
  return HomeRemoteDataSource(apiClient: ref.watch(apiClientProvider));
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
  final int selectedCollectionIndex;
  final HomeDeliveryLocation deliveryLocation;
  final int unreadNotificationCount;
  final List<String> recentSearches;
  final bool isRefreshing;
  final String? globalNetworkError;

  const HomeState({
    this.banners = const HomeSectionSlice(data: [], isLoading: true),
    this.quickCategories = const HomeSectionSlice(data: [], isLoading: true),
    this.exploreCategories = const HomeSectionSlice(data: [], isLoading: true),
    this.newLaunches = const HomeSectionSlice(data: [], isLoading: true),
    this.dealOffers = const HomeSectionSlice(data: [], isLoading: true),
    this.dealProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.featuredProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.popularProducts = const HomeSectionSlice(data: [], isLoading: true),
    this.selectedCollectionIndex = 0,
    this.deliveryLocation = const HomeDeliveryLocation.unselected(),
    this.unreadNotificationCount = 0,
    this.recentSearches = const [],
    this.isRefreshing = false,
    this.globalNetworkError,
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
    int? selectedCollectionIndex,
    HomeDeliveryLocation? deliveryLocation,
    int? unreadNotificationCount,
    List<String>? recentSearches,
    bool? isRefreshing,
    String? globalNetworkError,
    bool clearGlobalNetworkError = false,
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
    );
  }
}

class HomeNotifier extends Notifier<HomeState> {
  CancelToken? _activeToken;
  bool _loadedOnce = false;

  @override
  HomeState build() {
    ref.onDispose(() {
      _activeToken?.cancel('Home provider disposed');
    });

    final cache = ref.read(localCacheProvider);
    final initialLoc = cache.hasExplicitLocationSelection
        ? HomeDeliveryLocation(
            label: 'Saved Location',
            city: cache.selectedCity,
            pincode: cache.selectedPincode,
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

    ref.listen<int>(
      appShellProvider.select((s) => s.unreadNotifications),
      (_, nextCount) {
        if (state.unreadNotificationCount != nextCount) {
          state = state.copyWith(unreadNotificationCount: nextCount);
        }
      },
    );

    return HomeState(
      deliveryLocation: initialLoc,
      recentSearches: cache.getSearchHistory(),
    );
  }

  Future<void> loadInitial() async {
    if (_loadedOnce) return;
    _loadedOnce = true;
    await _fetchAllSections(isRefresh: false);
  }

  Future<void> refreshAll() => _fetchAllSections(isRefresh: true);

  Future<void> _fetchAllSections({required bool isRefresh}) async {
    _activeToken?.cancel('Refreshing home');
    final token = CancelToken();
    _activeToken = token;

    if (isRefresh) {
      state = state.copyWith(
        isRefreshing: true,
        clearGlobalNetworkError: true,
      );
    }

    await Future.wait([
      retryBanners(cancelToken: token),
      retryCategories(cancelToken: token),
      retryNewLaunches(cancelToken: token),
      retryDeals(cancelToken: token),
      retryProducts(cancelToken: token),
      if (ref.read(authFoundationProvider).isAuthenticated)
        _refreshCustomerContext(cancelToken: token),
    ]);

    if (token.isCancelled) return;

    final allFailedNetwork = state.banners.errorMessage != null &&
        state.exploreCategories.errorMessage != null &&
        state.featuredProducts.errorMessage != null &&
        state.exploreCategories.data.isEmpty &&
        state.featuredProducts.data.isEmpty;

    state = state.copyWith(
      isRefreshing: false,
      globalNetworkError: allFailedNetwork
          ? 'Unable to connect to BUILDORA 60 services. Check your internet connection and retry.'
          : null,
      clearGlobalNetworkError: !allFailedNetwork,
    );
  }

  Future<void> retryBanners({CancelToken? cancelToken}) async {
    state = state.copyWith(
      banners: state.banners.copyWith(isLoading: true, clearError: true),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadBanners(cancelToken: cancelToken);
      state = state.copyWith(
        banners: HomeSectionSlice(data: res.banners, isLoading: false),
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      state = state.copyWith(
        banners: state.banners.copyWith(
          isLoading: false,
          errorMessage:
              _friendlyMessage(e, 'Unable to load promotions right now.'),
        ),
      );
    }
  }

  Future<void> retryCategories({CancelToken? cancelToken}) async {
    state = state.copyWith(
      quickCategories:
          state.quickCategories.copyWith(isLoading: true, clearError: true),
      exploreCategories:
          state.exploreCategories.copyWith(isLoading: true, clearError: true),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadCategories(cancelToken: cancelToken);
      state = state.copyWith(
        quickCategories: HomeSectionSlice(
          data: res.quickCategories,
          isLoading: false,
        ),
        exploreCategories: HomeSectionSlice(
          data: res.exploreCategories,
          isLoading: false,
        ),
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      final msg = _friendlyMessage(e, 'Unable to load categories right now.');
      state = state.copyWith(
        quickCategories:
            state.quickCategories.copyWith(isLoading: false, errorMessage: msg),
        exploreCategories: state.exploreCategories
            .copyWith(isLoading: false, errorMessage: msg),
      );
    }
  }

  Future<void> retryNewLaunches({CancelToken? cancelToken}) async {
    state = state.copyWith(
      newLaunches:
          state.newLaunches.copyWith(isLoading: true, clearError: true),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadNewLaunches(cancelToken: cancelToken);
      state = state.copyWith(
        newLaunches: HomeSectionSlice(data: res.collections, isLoading: false),
        selectedCollectionIndex: 0,
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      state = state.copyWith(
        newLaunches: state.newLaunches.copyWith(
          isLoading: false,
          errorMessage: _friendlyMessage(e, 'Unable to load New Launches.'),
        ),
      );
    }
  }

  Future<void> retryDeals({CancelToken? cancelToken}) async {
    state = state.copyWith(
      dealOffers: state.dealOffers.copyWith(isLoading: true, clearError: true),
      dealProducts:
          state.dealProducts.copyWith(isLoading: true, clearError: true),
    );
    try {
      final res = await ref
          .read(homeRepositoryProvider)
          .loadDeals(cancelToken: cancelToken);
      state = state.copyWith(
        dealOffers: HomeSectionSlice(data: res.offers, isLoading: false),
        dealProducts:
            HomeSectionSlice(data: res.dealProducts, isLoading: false),
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      final msg = _friendlyMessage(e, 'Unable to load offers right now.');
      state = state.copyWith(
        dealOffers:
            state.dealOffers.copyWith(isLoading: false, errorMessage: msg),
        dealProducts:
            state.dealProducts.copyWith(isLoading: false, errorMessage: msg),
      );
    }
  }

  Future<void> retryProducts({CancelToken? cancelToken}) async {
    state = state.copyWith(
      featuredProducts:
          state.featuredProducts.copyWith(isLoading: true, clearError: true),
      popularProducts:
          state.popularProducts.copyWith(isLoading: true, clearError: true),
    );
    try {
      final products = await ref.read(homeRepositoryProvider).loadProducts(
            page: 1,
            limit: 24,
            cancelToken: cancelToken,
          );

      final popular = products.where((p) => p.isBestSeller).toList();
      final featured = products
          .where((p) => !popular.any((pop) => pop.id == p.id))
          .take(10)
          .toList();

      state = state.copyWith(
        featuredProducts: HomeSectionSlice(
          data: featured.isNotEmpty ? featured : products.take(10).toList(),
          isLoading: false,
        ),
        popularProducts: HomeSectionSlice(
          data: popular,
          isLoading: false,
        ),
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      final msg = _friendlyMessage(e, 'Unable to load products right now.');
      state = state.copyWith(
        featuredProducts: state.featuredProducts
            .copyWith(isLoading: false, errorMessage: msg),
        popularProducts:
            state.popularProducts.copyWith(isLoading: false, errorMessage: msg),
      );
    }
  }

  Future<void> _refreshCustomerContext({CancelToken? cancelToken}) async {
    final repo = ref.read(homeRepositoryProvider);
    final cache = ref.read(localCacheProvider);

    try {
      final count =
          await repo.loadUnreadNotificationCount(cancelToken: cancelToken);
      ref.read(appShellProvider.notifier).setUnreadNotifications(count);
      state = state.copyWith(unreadNotificationCount: count);
    } catch (_) {
      // Non-blocking: notifications endpoint failure does not block Home rendering.
    }

    // Respect customer's manually chosen local location; only hydrate from saved
    // default address when no location has been explicitly selected yet.
    if (!state.deliveryLocation.hasSelection &&
        !cache.hasExplicitLocationSelection) {
      try {
        final addr =
            await repo.loadDefaultAddressLocation(cancelToken: cancelToken);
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
    String label = 'Delivery Site',
  }) async {
    await ref
        .read(appShellProvider.notifier)
        .updateLocation(pincode: pincode, city: city);
    state = state.copyWith(
      deliveryLocation: HomeDeliveryLocation(
        label: label,
        city: city,
        pincode: pincode,
        hasSelection: true,
      ),
    );
  }

  String _friendlyMessage(Object error, String fallback) {
    if (error is ApiException) return error.message;
    return fallback;
  }
}

final homeProvider = NotifierProvider<HomeNotifier, HomeState>(
  HomeNotifier.new,
);
