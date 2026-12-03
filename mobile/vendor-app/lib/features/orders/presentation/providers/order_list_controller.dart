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

class OrderListState extends Equatable {
  const OrderListState({
    this.summaryCounts = const OrderSummaryCounts(),
    this.items = const <VendorOrderModel>[],
    this.selectedStatus = OrderStatusBucket.all,
    this.selectedPaymentStatus = OrderPaymentStatus.all,
    this.sortOrder = OrderSortOrder.newest,
    this.searchQuery = '',
    this.dateFrom,
    this.dateTo,
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.mutatingOrderId,
    this.errorMessage,
    this.feedbackMessage,
    this.hasLoadedOnce = false,
  });

  final OrderSummaryCounts summaryCounts;
  final List<VendorOrderModel> items;
  final OrderStatusBucket selectedStatus;
  final OrderPaymentStatus selectedPaymentStatus;
  final OrderSortOrder sortOrder;
  final String searchQuery;
  final String? dateFrom;
  final String? dateTo;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? mutatingOrderId;
  final String? errorMessage;
  final String? feedbackMessage;
  final bool hasLoadedOnce;

  bool get hasMore => page < totalPages;

  OrderListState copyWith({
    OrderSummaryCounts? summaryCounts,
    List<VendorOrderModel>? items,
    OrderStatusBucket? selectedStatus,
    OrderPaymentStatus? selectedPaymentStatus,
    OrderSortOrder? sortOrder,
    String? searchQuery,
    String? dateFrom,
    String? dateTo,
    bool clearDates = false,
    int? page,
    int? limit,
    int? total,
    int? totalPages,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? mutatingOrderId,
    bool clearMutatingId = false,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? hasLoadedOnce,
  }) {
    return OrderListState(
      summaryCounts: summaryCounts ?? this.summaryCounts,
      items: items ?? this.items,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      selectedPaymentStatus:
          selectedPaymentStatus ?? this.selectedPaymentStatus,
      sortOrder: sortOrder ?? this.sortOrder,
      searchQuery: searchQuery ?? this.searchQuery,
      dateFrom: clearDates ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDates ? null : (dateTo ?? this.dateTo),
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      mutatingOrderId:
          clearMutatingId ? null : (mutatingOrderId ?? this.mutatingOrderId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        summaryCounts,
        items,
        selectedStatus,
        selectedPaymentStatus,
        sortOrder,
        searchQuery,
        dateFrom,
        dateTo,
        page,
        limit,
        total,
        totalPages,
        isLoading,
        isRefreshing,
        isLoadingMore,
        mutatingOrderId,
        errorMessage,
        feedbackMessage,
        hasLoadedOnce,
      ];
}

class OrderListController extends Notifier<OrderListState> {
  static const Uuid _uuid = Uuid();
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _searchDebounce;
  int _requestToken = 0;

  @override
  OrderListState build() {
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
    return const OrderListState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.orderCreated ||
            name == SocketEvents.orderStatusUpdated ||
            name == SocketEvents.orderReadyForPickup ||
            name == SocketEvents.deliveryPartnerAssigned ||
            name == SocketEvents.paymentStatusUpdated) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op in tests without live socket streams.
    }
  }

  Future<void> initialize({
    OrderStatusBucket? initialStatus,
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

  Future<void> setStatusFilter(OrderStatusBucket status) async {
    if (state.selectedStatus == status && state.hasLoadedOnce) return;
    state = state.copyWith(
      selectedStatus: status,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setPaymentFilter(OrderPaymentStatus paymentStatus) async {
    if (state.selectedPaymentStatus == paymentStatus && state.hasLoadedOnce) {
      return;
    }
    state = state.copyWith(
      selectedPaymentStatus: paymentStatus,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setSortOrder(OrderSortOrder sortOrder) async {
    if (state.sortOrder == sortOrder && state.hasLoadedOnce) return;
    state = state.copyWith(
      sortOrder: sortOrder,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> resetFilters() async {
    _searchDebounce?.cancel();
    state = state.copyWith(
      selectedStatus: OrderStatusBucket.all,
      selectedPaymentStatus: OrderPaymentStatus.all,
      sortOrder: OrderSortOrder.newest,
      searchQuery: '',
      clearDates: true,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(page: 1, replace: true);
  }

  Future<void> setDateRange({String? dateFrom, String? dateTo}) async {
    state = state.copyWith(
      dateFrom: dateFrom,
      dateTo: dateTo,
      clearDates: dateFrom == null && dateTo == null,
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

  Future<bool> _runListMutation({
    required VendorOrderModel order,
    required Future<OrderMutationResult> Function() action,
    required String fallbackError,
    bool refreshInventory = false,
  }) async {
    if (state.mutatingOrderId != null) return false;
    state = state.copyWith(
      mutatingOrderId: order.id,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final res = await action();
      state = state.copyWith(
        clearMutatingId: true,
        feedbackMessage: res.message,
      );
      await _fetchPage(page: 1, replace: true);
      if (refreshInventory) {
        ref.read(inventoryControllerProvider.notifier).refresh();
      }
      return true;
    } on AppException catch (e) {
      state = state.copyWith(clearMutatingId: true, errorMessage: e.message);
      return false;
    } catch (_) {
      state =
          state.copyWith(clearMutatingId: true, errorMessage: fallbackError);
      return false;
    }
  }

  Future<bool> acceptOrder(VendorOrderModel order, {String? note}) =>
      _runListMutation(
        order: order,
        refreshInventory: true,
        fallbackError: 'Unable to accept order right now.',
        action: () => ref.read(orderRepositoryProvider).acceptOrder(
              id: order.id,
              idempotencyKey: 'ord-acc-${_uuid.v4()}',
              note: note,
            ),
      );

  Future<bool> rejectOrder(VendorOrderModel order, String reason) =>
      _runListMutation(
        order: order,
        refreshInventory: true,
        fallbackError: 'Unable to reject order right now.',
        action: () => ref.read(orderRepositoryProvider).rejectOrder(
              id: order.id,
              reason: reason,
              idempotencyKey: 'ord-rej-${_uuid.v4()}',
            ),
      );

  Future<bool> startPreparing(VendorOrderModel order, {String? note}) =>
      _runListMutation(
        order: order,
        fallbackError: 'Unable to start order preparation.',
        action: () => ref.read(orderRepositoryProvider).startPreparingOrder(
              id: order.id,
              idempotencyKey: 'ord-prep-${_uuid.v4()}',
              note: note,
            ),
      );

  Future<bool> markReadyForPickup({
    required VendorOrderModel order,
    required bool confirmItemsPrepared,
    required bool confirmQuantitiesVerified,
    String? warehouseId,
    String? notes,
  }) =>
      _runListMutation(
        order: order,
        fallbackError: 'Unable to mark order Ready for Pickup.',
        action: () => ref.read(orderRepositoryProvider).markReadyForPickup(
              id: order.id,
              idempotencyKey: 'ord-rfp-${_uuid.v4()}',
              confirmItemsPrepared: confirmItemsPrepared,
              confirmQuantitiesVerified: confirmQuantitiesVerified,
              warehouseId: warehouseId,
              notes: notes,
            ),
      );

  void clearFeedback() {
    state = state.copyWith(clearFeedback: true, clearError: true);
  }

  Future<void> _fetchPage({
    required int page,
    required bool replace,
  }) async {
    final token = ++_requestToken;
    try {
      final result = await ref.read(orderRepositoryProvider).fetchOrders(
            status: state.selectedStatus,
            paymentStatus: state.selectedPaymentStatus,
            sort: state.sortOrder,
            search: state.searchQuery,
            dateFrom: state.dateFrom,
            dateTo: state.dateTo,
            page: page,
            limit: state.limit,
          );
      if (token != _requestToken) return;
      final merged = replace
          ? result.items
          : <VendorOrderModel>[
              ...state.items,
              ...result.items.where(
                (n) => !state.items.any((e) => e.id == n.id),
              ),
            ];
      state = state.copyWith(
        summaryCounts: result.summaryCounts,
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
        errorMessage: 'Failed to load orders.',
      );
    }
  }
}
