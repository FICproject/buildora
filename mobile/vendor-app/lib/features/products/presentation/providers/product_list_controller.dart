import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/product_models.dart';
import 'product_providers.dart';

class ProductListState extends Equatable {
  const ProductListState({
    this.items = const <VendorProductModel>[],
    this.selectedStatus = ProductDisplayStatus.all,
    this.selectedCategory,
    this.searchQuery = '',
    this.sortOrder = ProductSortOrder.latest,
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.mutatingProductId,
    this.errorMessage,
    this.feedbackMessage,
    this.hasLoadedOnce = false,
  });

  final List<VendorProductModel> items;
  final ProductDisplayStatus selectedStatus;
  final String? selectedCategory;
  final String searchQuery;
  final ProductSortOrder sortOrder;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? mutatingProductId;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool hasLoadedOnce;

  bool get hasMore => page < totalPages;

  List<VendorProductModel> get sortedItems {
    final copy = List<VendorProductModel>.from(items);
    switch (sortOrder) {
      case ProductSortOrder.latest:
        break;
      case ProductSortOrder.nameAsc:
        copy.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case ProductSortOrder.priceLowToHigh:
        copy.sort((a, b) => a.price.compareTo(b.price));
      case ProductSortOrder.priceHighToLow:
        copy.sort((a, b) => b.price.compareTo(a.price));
      case ProductSortOrder.stockLowToHigh:
        copy.sort((a, b) => a.stockCount.compareTo(b.stockCount));
    }
    return copy;
  }

  ProductListState copyWith({
    List<VendorProductModel>? items,
    ProductDisplayStatus? selectedStatus,
    String? selectedCategory,
    bool clearCategory = false,
    String? searchQuery,
    ProductSortOrder? sortOrder,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? mutatingProductId,
    bool clearMutatingId = false,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? hasLoadedOnce,
  }) {
    return ProductListState(
      items: items ?? this.items,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      selectedCategory:
          clearCategory ? null : (selectedCategory ?? this.selectedCategory),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      mutatingProductId: clearMutatingId
          ? null
          : (mutatingProductId ?? this.mutatingProductId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        items,
        selectedStatus,
        selectedCategory,
        searchQuery,
        sortOrder,
        page,
        limit,
        total,
        totalPages,
        isLoading,
        isRefreshing,
        isLoadingMore,
        mutatingProductId,
        errorMessage,
        feedbackMessage,
        hasLoadedOnce,
      ];
}

class ProductListController extends Notifier<ProductListState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _searchDebounce;
  int _requestToken = 0;

  @override
  ProductListState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _searchDebounce?.cancel();
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const ProductListState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name.startsWith('product.') ||
            name == SocketEvents.inventoryUpdated ||
            name == SocketEvents.taxonomyPublished) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op in unit tests without live socket streams.
    }
  }

  Future<void> initialize({
    ProductDisplayStatus? initialStatus,
    String? initialSearch,
    String? initialCategory,
  }) async {
    final nextStatus = initialStatus ?? state.selectedStatus;
    final nextSearch = initialSearch ?? state.searchQuery;
    final nextCategory = initialCategory ?? state.selectedCategory;
    final filtersChanged = nextStatus != state.selectedStatus ||
        nextSearch != state.searchQuery ||
        nextCategory != state.selectedCategory;

    if (state.hasLoadedOnce && !filtersChanged) {
      return;
    }

    state = state.copyWith(
      selectedStatus: nextStatus,
      searchQuery: nextSearch,
      selectedCategory: nextCategory,
      clearCategory: nextCategory == null || nextCategory.isEmpty,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> refresh() async {
    state = state.copyWith(
      isRefreshing: true,
      isLoading: !state.hasLoadedOnce,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    await _fetchPage(page: state.page + 1, replace: false);
  }

  Future<void> setStatusFilter(ProductDisplayStatus status) async {
    if (state.selectedStatus == status && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedStatus: status,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setCategoryFilter(String? category) async {
    final normalized = category?.trim();
    if (normalized == state.selectedCategory && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedCategory: normalized,
      clearCategory: normalized == null || normalized.isEmpty,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _fetchPage(page: 1, replace: true);
    });
  }

  Future<void> submitSearchImmediately(String query) async {
    _searchDebounce?.cancel();
    state = state.copyWith(
      searchQuery: query,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  void setSortOrder(ProductSortOrder order) {
    state = state.copyWith(sortOrder: order);
  }

  Future<void> toggleProductActive(VendorProductModel product) async {
    if (!product.canToggleActive || state.mutatingProductId != null) {
      return;
    }
    final nextActive = !product.isActive;
    state = state.copyWith(
      mutatingProductId: product.id,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final result =
          await ref.read(productRepositoryProvider).toggleProductActive(
                id: product.id,
                isActive: nextActive,
              );
      final updatedItems = state.items
          .map((item) => item.id == product.id ? result.product : item)
          .toList();
      state = state.copyWith(
        items: updatedItems,
        clearMutatingId: true,
        feedbackMessage: nextActive
            ? '${product.name} is now Active on storefront.'
            : '${product.name} is now Inactive (hidden from storefront).',
      );
    } on AppException catch (e) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: 'Unable to update product visibility right now.',
      );
    }
  }

  Future<bool> deleteProduct(String productId) async {
    if (state.mutatingProductId != null) return false;
    state = state.copyWith(
      mutatingProductId: productId,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await ref.read(productRepositoryProvider).deleteProduct(productId);
      final remaining =
          state.items.where((item) => item.id != productId).toList();
      state = state.copyWith(
        items: remaining,
        total: (state.total - 1).clamp(0, 1 << 30),
        clearMutatingId: true,
        feedbackMessage: 'Product deleted from your catalog.',
      );
      return true;
    } on AppException catch (e) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: 'Unable to delete product right now.',
      );
      return false;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }

  Future<void> _fetchPage({
    required int page,
    required bool replace,
  }) async {
    final token = ++_requestToken;
    try {
      final result = await ref.read(productRepositoryProvider).fetchProducts(
            status: state.selectedStatus,
            category: state.selectedCategory,
            search: state.searchQuery,
            page: page,
            limit: state.limit,
          );
      if (token != _requestToken) return;
      final merged = replace
          ? result.items
          : <VendorProductModel>[
              ...state.items,
              ...result.items.where(
                (n) => !state.items.any((e) => e.id == n.id),
              ),
            ];
      state = state.copyWith(
        items: merged,
        page: result.page,
        total: result.total,
        totalPages: result.totalPages,
        isLoading: false,
        isRefreshing: false,
        isLoadingMore: false,
        hasLoadedOnce: true,
        clearError: true,
      );
    } on AppException catch (e) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        isLoadingMore: false,
        errorMessage: 'Failed to load products.',
      );
    }
  }
}
