import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../data/models/inventory_models.dart';
import 'inventory_providers.dart';

class StockMovementState extends Equatable {
  const StockMovementState({
    this.movements = const <StockMovementRecord>[],
    this.warehouses = const <VendorWarehouseSummary>[],
    this.selectedWarehouseId,
    this.selectedType = StockMovementType.all,
    this.fromDateIso,
    this.toDateIso,
    this.page = 1,
    this.limit = 25,
    this.total = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.hasLoadedOnce = false,
  });

  final List<StockMovementRecord> movements;
  final List<VendorWarehouseSummary> warehouses;
  final String? selectedWarehouseId;
  final StockMovementType selectedType;
  final String? fromDateIso;
  final String? toDateIso;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final bool hasLoadedOnce;

  bool get hasMore => page < totalPages;

  StockMovementState copyWith({
    List<StockMovementRecord>? movements,
    List<VendorWarehouseSummary>? warehouses,
    String? selectedWarehouseId,
    bool clearWarehouse = false,
    StockMovementType? selectedType,
    String? fromDateIso,
    String? toDateIso,
    bool clearDates = false,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    bool? hasLoadedOnce,
  }) {
    return StockMovementState(
      movements: movements ?? this.movements,
      warehouses: warehouses ?? this.warehouses,
      selectedWarehouseId: clearWarehouse
          ? null
          : (selectedWarehouseId ?? this.selectedWarehouseId),
      selectedType: selectedType ?? this.selectedType,
      fromDateIso: clearDates ? null : (fromDateIso ?? this.fromDateIso),
      toDateIso: clearDates ? null : (toDateIso ?? this.toDateIso),
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        movements,
        warehouses,
        selectedWarehouseId,
        selectedType,
        fromDateIso,
        toDateIso,
        page,
        limit,
        total,
        totalPages,
        isLoading,
        isLoadingMore,
        errorMessage,
        hasLoadedOnce,
      ];
}

class StockMovementController extends Notifier<StockMovementState> {
  StockMovementController(this.productId);

  final String? productId;

  @override
  StockMovementState build() => const StockMovementState();

  Future<void> initialize() async {
    if (state.hasLoadedOnce) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(inventoryRepositoryProvider);
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchMovements(
          productId: productId,
          warehouseId: state.selectedWarehouseId,
          type: state.selectedType,
          fromDateIso: state.fromDateIso,
          toDateIso: state.toDateIso,
          page: 1,
          limit: state.limit,
        ),
        repo.fetchWarehouses(),
      ]);
      final pageData = results[0] as StockMovementListPage;
      final warehouses = results[1] as List<VendorWarehouseSummary>;

      state = state.copyWith(
        movements: pageData.items,
        warehouses: warehouses,
        total: pageData.total,
        page: pageData.page,
        totalPages: pageData.totalPages,
        isLoading: false,
        hasLoadedOnce: true,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load stock movements.',
      );
    }
  }

  Future<void> refresh() => _fetchPage(page: 1, replace: true);

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    await _fetchPage(page: state.page + 1, replace: false);
  }

  Future<void> setTypeFilter(StockMovementType type) async {
    state = state.copyWith(
      selectedType: type,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setWarehouseFilter(String? warehouseId) async {
    final normalized = warehouseId?.trim();
    state = state.copyWith(
      selectedWarehouseId: normalized,
      clearWarehouse: normalized == null || normalized.isEmpty,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setDateRange({String? fromIso, String? toIso}) async {
    state = state.copyWith(
      fromDateIso: fromIso,
      toDateIso: toIso,
      clearDates: fromIso == null && toIso == null,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> _fetchPage({
    required int page,
    required bool replace,
  }) async {
    try {
      final pageData =
          await ref.read(inventoryRepositoryProvider).fetchMovements(
                productId: productId,
                warehouseId: state.selectedWarehouseId,
                type: state.selectedType,
                fromDateIso: state.fromDateIso,
                toDateIso: state.toDateIso,
                page: page,
                limit: state.limit,
              );
      final merged = replace
          ? pageData.items
          : <StockMovementRecord>[
              ...state.movements,
              ...pageData.items.where(
                (n) => !state.movements.any((e) => e.id == n.id),
              ),
            ];
      state = state.copyWith(
        movements: merged,
        total: pageData.total,
        page: pageData.page,
        totalPages: pageData.totalPages,
        isLoading: false,
        isLoadingMore: false,
        hasLoadedOnce: true,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Failed to load stock movements.',
      );
    }
  }
}
