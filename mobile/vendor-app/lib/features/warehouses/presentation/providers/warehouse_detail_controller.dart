import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../../inventory/data/models/inventory_models.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../data/models/warehouse_models.dart';
import 'warehouse_providers.dart';

class WarehouseDetailState extends Equatable {
  const WarehouseDetailState({
    this.warehouse,
    this.locationInventory = const <VendorInventoryItem>[],
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final VendorWarehouseModel? warehouse;
  final List<VendorInventoryItem> locationInventory;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  WarehouseDetailState copyWith({
    VendorWarehouseModel? warehouse,
    List<VendorInventoryItem>? locationInventory,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return WarehouseDetailState(
      warehouse: warehouse ?? this.warehouse,
      locationInventory: locationInventory ?? this.locationInventory,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        warehouse,
        locationInventory,
        isLoading,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

class WarehouseDetailController extends Notifier<WarehouseDetailState> {
  WarehouseDetailController(this.warehouseId);

  final String warehouseId;
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  WarehouseDetailState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const WarehouseDetailState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        if (event.eventName == SocketEvents.warehouseUpdated ||
            event.eventName == SocketEvents.inventoryUpdated) {
          load(forceRefresh: true);
        }
      });
    } catch (_) {
      // Safe no-op in tests.
    }
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (!forceRefresh && state.warehouse != null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final whRepo = ref.read(warehouseRepositoryProvider);
      final invRepo = ref.read(inventoryRepositoryProvider);

      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        whRepo.fetchWarehouses(limit: 100),
        invRepo.fetchInventory(warehouseId: warehouseId, limit: 100),
      ]);

      final whPage = results[0] as WarehouseListPage;
      final invPage = results[1] as InventoryListPage;

      VendorWarehouseModel? matched;
      for (final wh in whPage.items) {
        if (wh.id == warehouseId) {
          matched = wh;
          break;
        }
      }
      if (matched == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Dispatch warehouse not found.',
        );
        return;
      }

      state = state.copyWith(
        warehouse: matched,
        locationInventory: invPage.items,
        isLoading: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load warehouse details.',
      );
    }
  }

  Future<void> setAsDefault() async {
    final wh = state.warehouse;
    if (wh == null || wh.isPrimary || state.isMutating) return;
    state =
        state.copyWith(isMutating: true, clearError: true, clearFeedback: true);
    try {
      await ref.read(warehouseRepositoryProvider).setPrimaryWarehouse(wh.id);
      state = state.copyWith(
        isMutating: false,
        feedbackMessage: '"${wh.name}" set as default dispatch location.',
      );
      await load(forceRefresh: true);
      ref.read(warehouseListControllerProvider.notifier).refresh();
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: 'Unable to update default dispatch location.',
      );
    }
  }

  Future<void> toggleActive() async {
    final wh = state.warehouse;
    if (wh == null || state.isMutating) return;
    final nextActive = !wh.isActive;
    state =
        state.copyWith(isMutating: true, clearError: true, clearFeedback: true);
    try {
      await ref
          .read(warehouseRepositoryProvider)
          .setWarehouseActive(id: wh.id, isActive: nextActive);
      state = state.copyWith(
        isMutating: false,
        feedbackMessage: nextActive
            ? 'Warehouse activated for dispatch.'
            : 'Warehouse deactivated.',
      );
      await load(forceRefresh: true);
      ref.read(warehouseListControllerProvider.notifier).refresh();
      ref.read(inventoryControllerProvider.notifier).refresh();
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: 'Unable to change operational status.',
      );
    }
  }

  Future<bool> deleteWarehouse() async {
    final wh = state.warehouse;
    if (wh == null || state.isMutating) return false;
    state =
        state.copyWith(isMutating: true, clearError: true, clearFeedback: true);
    try {
      final result =
          await ref.read(warehouseRepositoryProvider).deleteWarehouse(wh.id);
      state = state.copyWith(
        isMutating: false,
        feedbackMessage: result.message,
      );
      await ref.read(warehouseListControllerProvider.notifier).refresh();
      if (result.deactivatedInstead) {
        await load(forceRefresh: true);
        return false;
      }
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: 'Unable to delete warehouse.',
      );
      return false;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }
}
