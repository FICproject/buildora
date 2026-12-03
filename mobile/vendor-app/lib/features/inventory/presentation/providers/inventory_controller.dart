import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/inventory_models.dart';
import 'inventory_providers.dart';

class InventoryState extends Equatable {
  const InventoryState({
    this.summary = const InventorySummary(),
    this.items = const <VendorInventoryItem>[],
    this.warehouses = const <VendorWarehouseSummary>[],
    this.selectedStatus = StockHealthStatus.all,
    this.selectedCategory,
    this.selectedWarehouseId,
    this.searchQuery = '',
    this.sortOrder = InventorySortOrder.defaultOrder,
    this.page = 1,
    this.limit = 25,
    this.total = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.isAdjusting = false,
    this.errorMessage,
    this.feedbackMessage,
    this.hasLoadedOnce = false,
  });

  final InventorySummary summary;
  final List<VendorInventoryItem> items;
  final List<VendorWarehouseSummary> warehouses;
  final StockHealthStatus selectedStatus;
  final String? selectedCategory;
  final String? selectedWarehouseId;
  final String searchQuery;
  final InventorySortOrder sortOrder;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool isAdjusting;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool hasLoadedOnce;

  bool get hasMore => page < totalPages;

  List<VendorInventoryItem> get sortedItems {
    final copy = List<VendorInventoryItem>.from(items);
    switch (sortOrder) {
      case InventorySortOrder.defaultOrder:
        break;
      case InventorySortOrder.availableLowToHigh:
        copy.sort((a, b) => a.availableStock.compareTo(b.availableStock));
      case InventorySortOrder.availableHighToLow:
        copy.sort((a, b) => b.availableStock.compareTo(a.availableStock));
      case InventorySortOrder.nameAsc:
        copy.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return copy;
  }

  List<String> get availableCategories {
    final set = <String>{};
    for (final item in items) {
      if (item.category.trim().isNotEmpty) {
        set.add(item.category.trim());
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  InventoryState copyWith({
    InventorySummary? summary,
    List<VendorInventoryItem>? items,
    List<VendorWarehouseSummary>? warehouses,
    StockHealthStatus? selectedStatus,
    String? selectedCategory,
    bool clearCategory = false,
    String? selectedWarehouseId,
    bool clearWarehouse = false,
    String? searchQuery,
    InventorySortOrder? sortOrder,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? isAdjusting,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? hasLoadedOnce,
  }) {
    return InventoryState(
      summary: summary ?? this.summary,
      items: items ?? this.items,
      warehouses: warehouses ?? this.warehouses,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      selectedCategory:
          clearCategory ? null : (selectedCategory ?? this.selectedCategory),
      selectedWarehouseId: clearWarehouse
          ? null
          : (selectedWarehouseId ?? this.selectedWarehouseId),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isAdjusting: isAdjusting ?? this.isAdjusting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        summary,
        items,
        warehouses,
        selectedStatus,
        selectedCategory,
        selectedWarehouseId,
        searchQuery,
        sortOrder,
        page,
        limit,
        total,
        totalPages,
        isLoading,
        isRefreshing,
        isLoadingMore,
        isAdjusting,
        errorMessage,
        feedbackMessage,
        hasLoadedOnce,
      ];
}

class InventoryController extends Notifier<InventoryState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _searchDebounce;
  int _requestToken = 0;

  @override
  InventoryState build() {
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
    return const InventoryState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.inventoryUpdated ||
            name == SocketEvents.orderCreated ||
            name == SocketEvents.orderStatusUpdated ||
            name == SocketEvents.productApproved ||
            name == SocketEvents.productSuspended) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op in unit tests without live socket streams.
    }
  }

  Future<void> initialize({
    StockHealthStatus? initialStatus,
    String? initialWarehouseId,
    String? initialSearch,
  }) async {
    final nextStatus = initialStatus ?? state.selectedStatus;
    final nextWarehouse = initialWarehouseId ?? state.selectedWarehouseId;
    final nextSearch = initialSearch ?? state.searchQuery;
    final filtersChanged = nextStatus != state.selectedStatus ||
        nextWarehouse != state.selectedWarehouseId ||
        nextSearch != state.searchQuery;

    if (state.hasLoadedOnce && !filtersChanged) return;

    state = state.copyWith(
      selectedStatus: nextStatus,
      selectedWarehouseId: nextWarehouse,
      clearWarehouse: nextWarehouse == null || nextWarehouse.isEmpty,
      searchQuery: nextSearch,
      isLoading: true,
      clearError: true,
    );
    await _loadAll(page: 1, replace: true);
  }

  Future<void> refresh() async {
    state = state.copyWith(
      isRefreshing: true,
      isLoading: !state.hasLoadedOnce,
      clearError: true,
    );
    await _loadAll(page: 1, replace: true);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    await _fetchInventoryPage(page: state.page + 1, replace: false);
  }

  Future<void> setStatusFilter(StockHealthStatus status) async {
    if (state.selectedStatus == status && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedStatus: status,
      isLoading: true,
      clearError: true,
    );
    await _fetchInventoryPage(page: 1, replace: true);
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
    await _fetchInventoryPage(page: 1, replace: true);
  }

  Future<void> setWarehouseFilter(String? warehouseId) async {
    final normalized = warehouseId?.trim();
    if (normalized == state.selectedWarehouseId && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedWarehouseId: normalized,
      clearWarehouse: normalized == null || normalized.isEmpty,
      isLoading: true,
      clearError: true,
    );
    await _fetchInventoryPage(page: 1, replace: true);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _fetchInventoryPage(page: 1, replace: true);
    });
  }

  Future<void> submitSearchImmediately(String query) async {
    _searchDebounce?.cancel();
    state = state.copyWith(
      searchQuery: query,
      isLoading: true,
      clearError: true,
    );
    await _fetchInventoryPage(page: 1, replace: true);
  }

  void setSortOrder(InventorySortOrder order) {
    state = state.copyWith(sortOrder: order);
  }

  Future<bool> adjustStock({
    required String productId,
    required StockAdjustmentType adjustmentType,
    required int quantity,
    required String reason,
    required String idempotencyKey,
    String? warehouseId,
    StockMovementType? movementType,
  }) async {
    if (state.isAdjusting) return false;
    state = state.copyWith(
      isAdjusting: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final res = await ref.read(inventoryRepositoryProvider).adjustStock(
            productId: productId,
            adjustmentType: adjustmentType,
            quantity: quantity,
            reason: reason,
            idempotencyKey: idempotencyKey,
            warehouseId: warehouseId,
            movementType: movementType,
          );
      state = state.copyWith(
        isAdjusting: false,
        feedbackMessage: res.message,
      );
      await _loadAll(page: 1, replace: true);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isAdjusting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isAdjusting: false,
        errorMessage: 'Unable to adjust stock right now.',
      );
      return false;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }

  Future<void> _loadAll({required int page, required bool replace}) async {
    final repo = ref.read(inventoryRepositoryProvider);
    final token = ++_requestToken;
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchInventory(
          status: state.selectedStatus,
          category: state.selectedCategory,
          warehouseId: state.selectedWarehouseId,
          search: state.searchQuery,
          page: page,
          limit: state.limit,
        ),
        repo.fetchWarehouses(),
      ]);
      if (token != _requestToken) return;
      final invPage = results[0] as InventoryListPage;
      final warehouses = results[1] as List<VendorWarehouseSummary>;

      state = state.copyWith(
        summary: invPage.summary,
        items: invPage.items,
        warehouses: warehouses,
        total: invPage.total,
        page: invPage.page,
        totalPages: invPage.totalPages,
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
        errorMessage: 'Failed to load inventory.',
      );
    }
  }

  Future<void> _fetchInventoryPage({
    required int page,
    required bool replace,
  }) async {
    final token = ++_requestToken;
    try {
      final invPage =
          await ref.read(inventoryRepositoryProvider).fetchInventory(
                status: state.selectedStatus,
                category: state.selectedCategory,
                warehouseId: state.selectedWarehouseId,
                search: state.searchQuery,
                page: page,
                limit: state.limit,
              );
      if (token != _requestToken) return;
      final merged = replace
          ? invPage.items
          : <VendorInventoryItem>[
              ...state.items,
              ...invPage.items.where(
                (n) => !state.items.any((e) => e.productId == n.productId),
              ),
            ];
      state = state.copyWith(
        summary: invPage.summary,
        items: merged,
        total: invPage.total,
        page: invPage.page,
        totalPages: invPage.totalPages,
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
        errorMessage: 'Failed to load inventory.',
      );
    }
  }
}
