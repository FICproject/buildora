import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/inventory_models.dart';
import 'inventory_providers.dart';

class InventoryDetailState extends Equatable {
  const InventoryDetailState({
    this.item,
    this.warehouses = const <VendorWarehouseSummary>[],
    this.movements = const <StockMovementRecord>[],
    this.isLoading = false,
    this.isAdjusting = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final VendorInventoryItem? item;
  final List<VendorWarehouseSummary> warehouses;
  final List<StockMovementRecord> movements;
  final bool isLoading;
  final bool isAdjusting;
  final String? errorMessage;
  final String? feedbackMessage;

  InventoryDetailState copyWith({
    VendorInventoryItem? item,
    List<VendorWarehouseSummary>? warehouses,
    List<StockMovementRecord>? movements,
    bool? isLoading,
    bool? isAdjusting,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return InventoryDetailState(
      item: item ?? this.item,
      warehouses: warehouses ?? this.warehouses,
      movements: movements ?? this.movements,
      isLoading: isLoading ?? this.isLoading,
      isAdjusting: isAdjusting ?? this.isAdjusting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        item,
        warehouses,
        movements,
        isLoading,
        isAdjusting,
        errorMessage,
        feedbackMessage,
      ];
}

class InventoryDetailController extends Notifier<InventoryDetailState> {
  InventoryDetailController(this.productId);

  final String productId;
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  InventoryDetailState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const InventoryDetailState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.inventoryUpdated ||
            name == SocketEvents.orderCreated ||
            name == SocketEvents.orderStatusUpdated) {
          final eventProdId = event.payload['productId']?.toString();
          if (eventProdId == null || eventProdId == productId) {
            load(forceRefresh: true);
          }
        }
      });
    } catch (_) {
      // Safe no-op in unit tests.
    }
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (!forceRefresh && state.item != null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(inventoryRepositoryProvider);
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchInventory(limit: 100),
        repo.fetchWarehouses(),
        repo.fetchMovements(productId: productId, page: 1, limit: 25),
      ]);
      final invPage = results[0] as InventoryListPage;
      final warehouses = results[1] as List<VendorWarehouseSummary>;
      final movementsPage = results[2] as StockMovementListPage;

      VendorInventoryItem? matched;
      for (final row in invPage.items) {
        if (row.productId == productId) {
          matched = row;
          break;
        }
      }
      if (matched == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Product inventory record not found.',
        );
        return;
      }

      state = state.copyWith(
        item: matched,
        warehouses: warehouses,
        movements: movementsPage.items,
        isLoading: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load stock details.',
      );
    }
  }

  Future<bool> adjustStock({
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
      await load(forceRefresh: true);
      ref.read(inventoryControllerProvider.notifier).refresh();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isAdjusting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isAdjusting: false,
        errorMessage: 'Unable to update stock right now.',
      );
      return false;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }
}
