import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../data/models/warehouse_models.dart';
import 'warehouse_providers.dart';

class WarehouseListState extends Equatable {
  const WarehouseListState({
    this.summary = const WarehouseSummary(),
    this.registeredBusinessAddress = const RegisteredBusinessAddress(),
    this.items = const <VendorWarehouseModel>[],
    this.selectedStatus = WarehouseFilterStatus.all,
    this.searchQuery = '',
    this.page = 1,
    this.limit = 25,
    this.total = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.mutatingWarehouseId,
    this.errorMessage,
    this.feedbackMessage,
    this.hasLoadedOnce = false,
  });

  final WarehouseSummary summary;
  final RegisteredBusinessAddress registeredBusinessAddress;
  final List<VendorWarehouseModel> items;
  final WarehouseFilterStatus selectedStatus;
  final String searchQuery;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? mutatingWarehouseId;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool hasLoadedOnce;

  bool get hasMore => page < totalPages;

  WarehouseListState copyWith({
    WarehouseSummary? summary,
    RegisteredBusinessAddress? registeredBusinessAddress,
    List<VendorWarehouseModel>? items,
    WarehouseFilterStatus? selectedStatus,
    String? searchQuery,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? mutatingWarehouseId,
    bool clearMutatingId = false,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? hasLoadedOnce,
  }) {
    return WarehouseListState(
      summary: summary ?? this.summary,
      registeredBusinessAddress:
          registeredBusinessAddress ?? this.registeredBusinessAddress,
      items: items ?? this.items,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      mutatingWarehouseId: clearMutatingId
          ? null
          : (mutatingWarehouseId ?? this.mutatingWarehouseId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        summary,
        registeredBusinessAddress,
        items,
        selectedStatus,
        searchQuery,
        page,
        limit,
        total,
        totalPages,
        isLoading,
        isRefreshing,
        isLoadingMore,
        mutatingWarehouseId,
        errorMessage,
        feedbackMessage,
        hasLoadedOnce,
      ];
}

class WarehouseListController extends Notifier<WarehouseListState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _searchDebounce;
  int _requestToken = 0;

  @override
  WarehouseListState build() {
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
    return const WarehouseListState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        if (event.eventName == SocketEvents.warehouseUpdated ||
            event.eventName == SocketEvents.inventoryUpdated) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op in unit tests without live socket streams.
    }
  }

  Future<void> initialize({
    WarehouseFilterStatus? initialStatus,
    String? initialSearch,
  }) async {
    final nextStatus = initialStatus ?? state.selectedStatus;
    final nextSearch = initialSearch ?? state.searchQuery;
    final filtersChanged =
        nextStatus != state.selectedStatus || nextSearch != state.searchQuery;
    if (state.hasLoadedOnce && !filtersChanged) return;

    state = state.copyWith(
      selectedStatus: nextStatus,
      searchQuery: nextSearch,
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

  Future<void> setStatusFilter(WarehouseFilterStatus status) async {
    if (state.selectedStatus == status && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedStatus: status,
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

  Future<void> setPrimaryWarehouse(VendorWarehouseModel warehouse) async {
    if (state.mutatingWarehouseId != null || warehouse.isPrimary) return;
    state = state.copyWith(
      mutatingWarehouseId: warehouse.id,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await ref
          .read(warehouseRepositoryProvider)
          .setPrimaryWarehouse(warehouse.id);
      state = state.copyWith(
        clearMutatingId: true,
        feedbackMessage:
            '"${warehouse.name}" set as default dispatch location.',
      );
      await _fetchPage(page: 1, replace: true);
    } on AppException catch (e) {
      state = state.copyWith(clearMutatingId: true, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: 'Unable to update default dispatch location.',
      );
    }
  }

  Future<void> toggleWarehouseActive(VendorWarehouseModel warehouse) async {
    if (state.mutatingWarehouseId != null) return;
    final nextActive = !warehouse.isActive;
    state = state.copyWith(
      mutatingWarehouseId: warehouse.id,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await ref.read(warehouseRepositoryProvider).setWarehouseActive(
            id: warehouse.id,
            isActive: nextActive,
          );
      state = state.copyWith(
        clearMutatingId: true,
        feedbackMessage: nextActive
            ? '"${warehouse.name}" is now Active for pickups.'
            : '"${warehouse.name}" has been deactivated.',
      );
      await _fetchPage(page: 1, replace: true);
      ref.read(inventoryControllerProvider.notifier).refresh();
    } on AppException catch (e) {
      state = state.copyWith(clearMutatingId: true, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: 'Unable to update warehouse operational status.',
      );
    }
  }

  Future<bool> deleteWarehouse(String warehouseId) async {
    if (state.mutatingWarehouseId != null) return false;
    state = state.copyWith(
      mutatingWarehouseId: warehouseId,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final result = await ref
          .read(warehouseRepositoryProvider)
          .deleteWarehouse(warehouseId);
      state = state.copyWith(
        clearMutatingId: true,
        feedbackMessage: result.message,
      );
      await _fetchPage(page: 1, replace: true);
      ref.read(inventoryControllerProvider.notifier).refresh();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(clearMutatingId: true, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        clearMutatingId: true,
        errorMessage: 'Unable to remove warehouse.',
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
      final result =
          await ref.read(warehouseRepositoryProvider).fetchWarehouses(
                status: state.selectedStatus,
                search: state.searchQuery,
                page: page,
                limit: state.limit,
              );
      if (token != _requestToken) return;
      final merged = replace
          ? result.items
          : <VendorWarehouseModel>[
              ...state.items,
              ...result.items.where(
                (n) => !state.items.any((e) => e.id == n.id),
              ),
            ];
      state = state.copyWith(
        summary: result.summary,
        registeredBusinessAddress: result.registeredBusinessAddress,
        items: merged,
        total: result.total,
        page: result.page,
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
        errorMessage: 'Failed to load dispatch warehouses.',
      );
    }
  }
}
