import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../data/models/order_models.dart';
import 'order_providers.dart';

class OrderDetailState extends Equatable {
  const OrderDetailState({
    this.order,
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final VendorOrderModel? order;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  OrderDetailState copyWith({
    VendorOrderModel? order,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return OrderDetailState(
      order: order ?? this.order,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        order,
        isLoading,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

class OrderDetailController extends Notifier<OrderDetailState> {
  OrderDetailController(this.orderId);

  final String orderId;
  static const Uuid _uuid = Uuid();
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  OrderDetailState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const OrderDetailState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.orderStatusUpdated ||
            name == SocketEvents.orderReadyForPickup ||
            name == SocketEvents.deliveryPartnerAssigned ||
            name == SocketEvents.paymentStatusUpdated) {
          final eventOrderId = event.payload['orderId']?.toString();
          final eventOrderNumber = event.payload['orderNumber']?.toString();
          if (eventOrderId == null ||
              eventOrderId == orderId ||
              eventOrderNumber == orderId ||
              eventOrderNumber == state.order?.orderNumber) {
            load(forceRefresh: true);
          }
        }
      });
    } catch (_) {
      // Safe no-op in tests.
    }
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (!forceRefresh && state.order != null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final fetched =
          await ref.read(orderRepositoryProvider).fetchOrderById(orderId);
      state = state.copyWith(
        order: fetched,
        isLoading: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load order details.',
      );
    }
  }

  Future<bool> _runMutation(
    Future<OrderMutationResult> Function(VendorOrderModel current) action, {
    required String fallbackError,
    bool refreshInventory = false,
  }) async {
    final current = state.order;
    if (current == null || state.isMutating) return false;
    state = state.copyWith(
      isMutating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final res = await action(current);
      state = state.copyWith(
        order: res.order,
        isMutating: false,
        feedbackMessage: res.message,
      );
      ref.read(orderListControllerProvider.notifier).refresh();
      if (refreshInventory) {
        ref.read(inventoryControllerProvider.notifier).refresh();
      }
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(isMutating: false, errorMessage: fallbackError);
      return false;
    }
  }

  Future<bool> acceptOrder({String? note}) => _runMutation(
        (current) => ref.read(orderRepositoryProvider).acceptOrder(
              id: current.id,
              idempotencyKey: 'ord-det-acc-${_uuid.v4()}',
              note: note,
            ),
        fallbackError: 'Unable to accept order right now.',
        refreshInventory: true,
      );

  Future<bool> rejectOrder(String reason) => _runMutation(
        (current) => ref.read(orderRepositoryProvider).rejectOrder(
              id: current.id,
              reason: reason,
              idempotencyKey: 'ord-det-rej-${_uuid.v4()}',
            ),
        fallbackError: 'Unable to reject order right now.',
        refreshInventory: true,
      );

  Future<bool> startPreparing({String? note}) => _runMutation(
        (current) => ref.read(orderRepositoryProvider).startPreparingOrder(
              id: current.id,
              idempotencyKey: 'ord-det-prep-${_uuid.v4()}',
              note: note,
            ),
        fallbackError: 'Unable to start order preparation.',
      );

  Future<bool> confirmPicking({
    List<Map<String, dynamic>>? pickedItems,
    String? notes,
  }) =>
      _runMutation(
        (current) => ref.read(orderRepositoryProvider).confirmPicking(
              id: current.id,
              idempotencyKey: 'ord-det-pick-${_uuid.v4()}',
              pickedItems: pickedItems,
              notes: notes,
            ),
        fallbackError: 'Unable to record material picking.',
      );

  Future<bool> confirmPacking({
    required double totalWeightKg,
    int bagCount = 0,
    int boxCount = 0,
    int bundleCount = 0,
    int pieceCount = 0,
    int palletCount = 0,
    String? dimensions,
    bool fragileHandling = false,
    String? loadingRequirements,
    String? notes,
    bool markPacked = false,
  }) =>
      _runMutation(
        (current) => ref.read(orderRepositoryProvider).confirmPacking(
              id: current.id,
              idempotencyKey: 'ord-det-pack-${_uuid.v4()}',
              totalWeightKg: totalWeightKg,
              bagCount: bagCount,
              boxCount: boxCount,
              bundleCount: bundleCount,
              pieceCount: pieceCount,
              palletCount: palletCount,
              dimensions: dimensions,
              fragileHandling: fragileHandling,
              loadingRequirements: loadingRequirements,
              notes: notes,
              markPacked: markPacked,
            ),
        fallbackError: 'Unable to save construction packing details.',
      );

  Future<bool> markReadyForPickup({
    required bool confirmItemsPrepared,
    required bool confirmQuantitiesVerified,
    String? warehouseId,
    String? notes,
  }) =>
      _runMutation(
        (current) => ref.read(orderRepositoryProvider).markReadyForPickup(
              id: current.id,
              idempotencyKey: 'ord-det-rfp-${_uuid.v4()}',
              confirmItemsPrepared: confirmItemsPrepared,
              confirmQuantitiesVerified: confirmQuantitiesVerified,
              warehouseId: warehouseId,
              notes: notes,
            ),
        fallbackError: 'Unable to mark order Ready for Pickup.',
      );

  Future<OrderPackingSlip?> fetchPackingSlip() async {
    try {
      return await ref.read(orderRepositoryProvider).fetchPackingSlip(orderId);
    } on AppException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return null;
    } catch (_) {
      state = state.copyWith(errorMessage: 'Unable to load packing slip.');
      return null;
    }
  }

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }
}
