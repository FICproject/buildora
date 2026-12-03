import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../core/realtime/order_socket_service.dart';
import '../../../../providers/core_providers.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../data/datasources/orders_remote_datasource.dart';
import '../../data/repositories/orders_repository_impl.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/repositories/orders_repository.dart';

final ordersRemoteDataSourceProvider = Provider<OrdersRemoteDataSource>((ref) {
  return OrdersRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return OrdersRepositoryImpl(
    remoteDataSource: ref.watch(ordersRemoteDataSourceProvider),
  );
});

int orderProgressionRank(String rawStatus) {
  final s = rawStatus.trim().toUpperCase();
  return switch (s) {
    'ORDER_PLACED' => 0,
    'PAYMENT_PENDING' => 1,
    'PAYMENT_VERIFIED' => 2,
    'PARTIALLY_ACCEPTED' || 'VENDOR_ACCEPTED' || 'ACCEPTED' || 'CONFIRMED' => 3,
    'PREPARING' ||
    'PICKING_IN_PROGRESS' ||
    'PACKING_IN_PROGRESS' ||
    'PROCESSING' ||
    'PICKING' ||
    'PACKED' =>
      4,
    'READY_FOR_PICKUP' || 'READY_FOR_DISPATCH' => 5,
    'PARTIALLY_DISPATCHED' || 'PICKED_UP' || 'DISPATCHED' => 6,
    'IN_TRANSIT' => 7,
    'OUT_FOR_DELIVERY' => 8,
    'PARTIALLY_DELIVERED' || 'DELIVERED' || 'COMPLETED' => 9,
    'CANCELLED' ||
    'REJECTED' ||
    'FAILED' ||
    'RETURN_REQUESTED' ||
    'RETURNED' ||
    'REFUND_PROCESSING' ||
    'REFUNDED' =>
      10,
    _ => 0,
  };
}

bool isTerminalOrderStatus(String rawStatus) {
  final s = rawStatus.trim().toUpperCase();
  return const {
    'DELIVERED',
    'COMPLETED',
    'CANCELLED',
    'REJECTED',
    'RETURNED',
    'REFUNDED',
  }.contains(s);
}

// ---------------------------------------------------------------------------
// Customer Orders List State (My Orders)
// ---------------------------------------------------------------------------

class CustomerOrdersUiState {
  final OrdersListTab activeTab;
  final String searchQuery;
  final String statusFilter; // ALL | specific
  final String paymentStatusFilter; // ALL | PAID | PENDING | FAILED | REFUNDED
  final String? fromDateIso;
  final String? toDateIso;
  final List<CustomerOrderEntity> orders;
  final int total;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasInitialized;
  final String? errorMessage;

  const CustomerOrdersUiState({
    this.activeTab = OrdersListTab.all,
    this.searchQuery = '',
    this.statusFilter = 'ALL',
    this.paymentStatusFilter = 'ALL',
    this.fromDateIso,
    this.toDateIso,
    this.orders = const [],
    this.total = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  CustomerOrdersUiState copyWith({
    OrdersListTab? activeTab,
    String? searchQuery,
    String? statusFilter,
    String? paymentStatusFilter,
    String? fromDateIso,
    String? toDateIso,
    bool clearDateRange = false,
    List<CustomerOrderEntity>? orders,
    int? total,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CustomerOrdersUiState(
      activeTab: activeTab ?? this.activeTab,
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
      paymentStatusFilter: paymentStatusFilter ?? this.paymentStatusFilter,
      fromDateIso: clearDateRange ? null : (fromDateIso ?? this.fromDateIso),
      toDateIso: clearDateRange ? null : (toDateIso ?? this.toDateIso),
      orders: orders ?? this.orders,
      total: total ?? this.total,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CustomerOrdersNotifier extends Notifier<CustomerOrdersUiState> {
  static const int _pageSize = 20;
  CancelToken? _listCancelToken;
  int _requestSeq = 0;

  @override
  CustomerOrdersUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        _listCancelToken?.cancel('Session cleared');
        state = const CustomerOrdersUiState();
      }
    });

    ref.listen<int>(
      orderSocketProvider.select((s) => s.eventSequence),
      (prev, next) {
        if (next == prev) return;
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null) return;
        if (evt.eventName == 'order.created' ||
            evt.eventName == 'order.status.updated' ||
            evt.eventName == 'order.ready_for_pickup' ||
            evt.eventName == 'delivery.partner.assigned' ||
            evt.eventName == 'payment.status.updated') {
          if (state.hasInitialized) {
            refreshSilently();
          }
        }
      },
    );

    ref.onDispose(() {
      _listCancelToken?.cancel('CustomerOrdersNotifier disposed');
    });

    return const CustomerOrdersUiState();
  }

  CustomerOrdersQuery _buildQuery({required int page}) {
    return CustomerOrdersQuery(
      tab: state.activeTab,
      status: state.statusFilter != 'ALL' ? state.statusFilter : null,
      paymentStatus:
          state.paymentStatusFilter != 'ALL' ? state.paymentStatusFilter : null,
      search: state.searchQuery.trim().isNotEmpty ? state.searchQuery : null,
      fromDateIso: state.fromDateIso,
      toDateIso: state.toDateIso,
      page: page,
      limit: _pageSize,
    );
  }

  List<CustomerOrderEntity> _sortNewestFirst(List<CustomerOrderEntity> list) {
    final sorted = List<CustomerOrderEntity>.from(list);
    sorted.sort((a, b) {
      final tA = DateTime.tryParse(a.createdAt)?.millisecondsSinceEpoch ?? 0;
      final tB = DateTime.tryParse(b.createdAt)?.millisecondsSinceEpoch ?? 0;
      return tB.compareTo(tA);
    });
    return sorted;
  }

  Future<void> loadOrders({bool forceRefresh = false}) async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) return;

    _listCancelToken?.cancel('Superseded orders load');
    final token = CancelToken();
    _listCancelToken = token;
    final reqSeq = ++_requestSeq;

    state = state.copyWith(
      isLoading: !state.hasInitialized,
      isRefreshing: state.hasInitialized || forceRefresh,
      clearError: true,
    );

    try {
      final page = await ref
          .read(ordersRepositoryProvider)
          .fetchOrders(_buildQuery(page: 1), cancelToken: token);
      if (reqSeq != _requestSeq ||
          !ref.read(authFoundationProvider).isAuthenticated) {
        return;
      }

      state = state.copyWith(
        orders: _sortNewestFirst(page.items),
        total: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
      );

      unawaited(ref.read(orderSocketProvider.notifier).ensureConnected());
    } catch (e) {
      if (token.isCancelled || reqSeq != _requestSeq) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to load your orders.',
      );
    }
  }

  Future<void> refreshSilently() async {
    final auth = ref.read(authFoundationProvider);
    if (!auth.isAuthenticated) return;
    try {
      final page = await ref
          .read(ordersRepositoryProvider)
          .fetchOrders(_buildQuery(page: 1));
      if (!ref.read(authFoundationProvider).isAuthenticated) return;
      state = state.copyWith(
        orders: _sortNewestFirst(page.items),
        total: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
      );
    } catch (_) {}
  }

  Future<void> setTab(OrdersListTab tab) async {
    if (tab == state.activeTab) return;
    state = state.copyWith(activeTab: tab);
    await loadOrders(forceRefresh: true);
  }

  Future<void> applyFilters({
    String? searchQuery,
    String? statusFilter,
    String? paymentStatusFilter,
    String? fromDateIso,
    String? toDateIso,
    bool clearDateRange = false,
  }) async {
    state = state.copyWith(
      searchQuery: searchQuery ?? state.searchQuery,
      statusFilter: statusFilter ?? state.statusFilter,
      paymentStatusFilter: paymentStatusFilter ?? state.paymentStatusFilter,
      fromDateIso: fromDateIso,
      toDateIso: toDateIso,
      clearDateRange: clearDateRange,
    );
    await loadOrders(forceRefresh: true);
  }

  Future<void> loadMoreOrders() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final nextPage = state.currentPage + 1;
      final page = await ref
          .read(ordersRepositoryProvider)
          .fetchOrders(_buildQuery(page: nextPage));
      final existingIds = state.orders.map((o) => o.orderNumber).toSet();
      final merged = _sortNewestFirst([
        ...state.orders,
        ...page.items.where((o) => !existingIds.contains(o.orderNumber)),
      ]);
      state = state.copyWith(
        orders: merged,
        total: page.total,
        currentPage: page.page,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to load older orders.',
      );
    }
  }
}

final customerOrdersProvider =
    NotifierProvider<CustomerOrdersNotifier, CustomerOrdersUiState>(
  CustomerOrdersNotifier.new,
);

// ---------------------------------------------------------------------------
// Order Details State
// ---------------------------------------------------------------------------

class OrderDetailsUiState {
  final CustomerOrderEntity? order;
  final bool isLoading;
  final bool isSubmittingAction;
  final bool isDownloadingPdf;
  final String? errorMessage;

  const OrderDetailsUiState({
    this.order,
    this.isLoading = true,
    this.isSubmittingAction = false,
    this.isDownloadingPdf = false,
    this.errorMessage,
  });

  OrderDetailsUiState copyWith({
    CustomerOrderEntity? order,
    bool? isLoading,
    bool? isSubmittingAction,
    bool? isDownloadingPdf,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OrderDetailsUiState(
      order: order ?? this.order,
      isLoading: isLoading ?? this.isLoading,
      isSubmittingAction: isSubmittingAction ?? this.isSubmittingAction,
      isDownloadingPdf: isDownloadingPdf ?? this.isDownloadingPdf,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OrderDetailsController extends Notifier<OrderDetailsUiState> {
  final String orderIdOrNumber;
  CancelToken? _cancelToken;

  OrderDetailsController(this.orderIdOrNumber);

  @override
  OrderDetailsUiState build() {
    ref.listen<int>(
      orderSocketProvider.select((s) => s.eventSequence),
      (prev, next) {
        if (next == prev) return;
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null) return;
        final evtNum = evt.orderNumber?.toLowerCase();
        if (evtNum != null &&
            (evtNum == orderIdOrNumber.toLowerCase() ||
                evtNum == state.order?.orderNumber.toLowerCase() ||
                evtNum == state.order?.id.toLowerCase())) {
          load(silent: true);
        }
      },
    );

    ref.onDispose(() {
      _cancelToken?.cancel('OrderDetailsController disposed');
    });

    Future.microtask(() => load());
    return const OrderDetailsUiState(isLoading: true);
  }

  Future<void> load({bool silent = false}) async {
    _cancelToken?.cancel('Superseded details fetch');
    final token = CancelToken();
    _cancelToken = token;

    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final order = await ref
          .read(ordersRepositoryProvider)
          .fetchOrderDetails(orderIdOrNumber, cancelToken: token);
      if (token.isCancelled) return;
      state = state.copyWith(
        order: order,
        isLoading: false,
        clearError: true,
      );
      unawaited(ref.read(orderSocketProvider.notifier).ensureConnected());
    } catch (e) {
      if (token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to load order details.',
      );
    }
  }

  Future<bool> submitReturn({
    required String reason,
    List<String>? itemIds,
    String? comments,
  }) async {
    state = state.copyWith(isSubmittingAction: true, clearError: true);
    try {
      await ref.read(ordersRepositoryProvider).requestReturn(
            idOrNumber: state.order?.orderNumber ?? orderIdOrNumber,
            reason: reason,
            itemIds: itemIds,
            comments: comments,
          );
      await load(silent: true);
      unawaited(ref.read(customerOrdersProvider.notifier).refreshSilently());
      state = state.copyWith(isSubmittingAction: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmittingAction: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to submit return request.',
      );
      return false;
    }
  }

  Future<bool> submitIssue({
    required String type,
    required String description,
    String? affectedSku,
  }) async {
    state = state.copyWith(isSubmittingAction: true, clearError: true);
    try {
      await ref.read(ordersRepositoryProvider).reportIssue(
            idOrNumber: state.order?.orderNumber ?? orderIdOrNumber,
            type: type,
            description: description,
            affectedSku: affectedSku,
          );
      await load(silent: true);
      state = state.copyWith(isSubmittingAction: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmittingAction: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to submit issue report.',
      );
      return false;
    }
  }

  Future<List<int>?> fetchInvoicePdf(String invoiceId) async {
    state = state.copyWith(isDownloadingPdf: true, clearError: true);
    try {
      final bytes =
          await ref.read(ordersRepositoryProvider).downloadInvoicePdfBytes(
                idOrNumber: state.order?.orderNumber ?? orderIdOrNumber,
                invoiceId: invoiceId,
              );
      state = state.copyWith(isDownloadingPdf: false);
      return bytes;
    } catch (e) {
      state = state.copyWith(
        isDownloadingPdf: false,
        errorMessage: e is OrdersFailure ? e.message : 'PDF download failed.',
      );
      return null;
    }
  }

  Future<List<int>?> fetchSummaryPdf() async {
    state = state.copyWith(isDownloadingPdf: true, clearError: true);
    try {
      final bytes =
          await ref.read(ordersRepositoryProvider).downloadOrderSummaryPdfBytes(
                state.order?.orderNumber ?? orderIdOrNumber,
              );
      state = state.copyWith(isDownloadingPdf: false);
      return bytes;
    } catch (e) {
      state = state.copyWith(
        isDownloadingPdf: false,
        errorMessage: e is OrdersFailure ? e.message : 'Summary PDF failed.',
      );
      return null;
    }
  }
}

final orderDetailsProvider = NotifierProvider.autoDispose
    .family<OrderDetailsController, OrderDetailsUiState, String>(
  OrderDetailsController.new,
);

// ---------------------------------------------------------------------------
// Live Order Tracking State + Fallback Controlled Polling
// ---------------------------------------------------------------------------

class OrderTrackingUiState {
  final OrderTrackingSnapshot? tracking;
  final int selectedSplitIndex;
  final bool isLoading;
  final bool isRefreshing;
  final bool isSocketLive;
  final String? lastRealtimeStatus;
  final String? errorMessage;

  const OrderTrackingUiState({
    this.tracking,
    this.selectedSplitIndex = 0,
    this.isLoading = true,
    this.isRefreshing = false,
    this.isSocketLive = false,
    this.lastRealtimeStatus,
    this.errorMessage,
  });

  VendorFulfilmentSplit? get activeSplit {
    final splits = tracking?.vendorSplits ?? const [];
    if (splits.isEmpty) return null;
    final idx = selectedSplitIndex.clamp(0, splits.length - 1);
    return splits[idx];
  }

  OrderShipmentSnapshot? get activeShipment {
    final splitShipment = activeSplit?.shipment;
    if (splitShipment != null) return splitShipment;
    final list = tracking?.shipments ?? const [];
    return list.isNotEmpty ? list.first : null;
  }

  OrderTrackingUiState copyWith({
    OrderTrackingSnapshot? tracking,
    int? selectedSplitIndex,
    bool? isLoading,
    bool? isRefreshing,
    bool? isSocketLive,
    String? lastRealtimeStatus,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OrderTrackingUiState(
      tracking: tracking ?? this.tracking,
      selectedSplitIndex: selectedSplitIndex ?? this.selectedSplitIndex,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isSocketLive: isSocketLive ?? this.isSocketLive,
      lastRealtimeStatus: lastRealtimeStatus ?? this.lastRealtimeStatus,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OrderTrackingController extends Notifier<OrderTrackingUiState> {
  final String orderIdOrNumber;
  CancelToken? _cancelToken;
  Timer? _fallbackPollTimer;
  String? _lastStatusApplied;

  OrderTrackingController(this.orderIdOrNumber);

  @override
  OrderTrackingUiState build() {
    ref.listen<OrderSocketConnectionStatus>(
      orderSocketProvider.select((s) => s.status),
      (prev, next) {
        final isLive = next == OrderSocketConnectionStatus.connected;
        state = state.copyWith(isSocketLive: isLive);
        if (isLive && prev != next && state.tracking != null) {
          // Reconnect refreshes authoritative state
          load(silent: true);
        }
        _syncPollingTimer();
      },
    );

    ref.listen<int>(
      orderSocketProvider.select((s) => s.eventSequence),
      (prev, next) {
        if (next == prev) return;
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null) return;
        _handleSocketEvent(evt);
      },
    );

    ref.onDispose(() {
      _fallbackPollTimer?.cancel();
      _fallbackPollTimer = null;
      _cancelToken?.cancel('OrderTrackingController disposed');
    });

    Future.microtask(() => load());
    return OrderTrackingUiState(
      isLoading: true,
      isSocketLive: ref.read(orderSocketProvider).isConnected,
    );
  }

  void _handleSocketEvent(OrderRealtimeEvent evt) {
    final targetNum =
        (state.tracking?.orderNumber ?? orderIdOrNumber).toLowerCase();
    final evtNum = evt.orderNumber?.toLowerCase();
    if (evtNum == null || evtNum != targetNum) return;

    final incomingStatus = evt.status;
    if (incomingStatus != null && incomingStatus.isNotEmpty) {
      // Out-of-order protection: reject lower-rank non-terminal status after progression
      final currentRank = orderProgressionRank(
          _lastStatusApplied ?? state.tracking?.status ?? '');
      final nextRank = orderProgressionRank(incomingStatus);
      if (nextRank < currentRank && !isTerminalOrderStatus(incomingStatus)) {
        return;
      }
      _lastStatusApplied = incomingStatus;
      state = state.copyWith(lastRealtimeStatus: incomingStatus);
    }

    // Backend remains single source of truth: fetch latest snapshot cleanly
    load(silent: true);
  }

  void _syncPollingTimer() {
    _fallbackPollTimer?.cancel();
    _fallbackPollTimer = null;

    final snap = state.tracking;
    if (snap == null || snap.isCompletedOrCancelled) return;
    if (state.isSocketLive) return;

    // Controlled 20s fallback polling when Socket.IO is unavailable and order is active
    _fallbackPollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      final current = state.tracking;
      if (current == null || current.isCompletedOrCancelled) {
        _fallbackPollTimer?.cancel();
        _fallbackPollTimer = null;
        return;
      }
      load(silent: true);
    });
  }

  void selectSplit(int index) {
    state = state.copyWith(selectedSplitIndex: index);
  }

  Future<void> load({bool silent = false}) async {
    _cancelToken?.cancel('Superseded tracking fetch');
    final token = CancelToken();
    _cancelToken = token;

    if (!silent) {
      state =
          state.copyWith(isLoading: state.tracking == null, clearError: true);
    } else {
      state = state.copyWith(isRefreshing: true);
    }

    try {
      final snap = await ref
          .read(ordersRepositoryProvider)
          .fetchOrderTracking(orderIdOrNumber, cancelToken: token);
      if (token.isCancelled) return;
      _lastStatusApplied = snap.status;
      state = state.copyWith(
        tracking: snap,
        isLoading: false,
        isRefreshing: false,
        clearError: true,
      );
      unawaited(ref.read(orderSocketProvider.notifier).ensureConnected());
      _syncPollingTimer();
    } catch (e) {
      if (token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to refresh tracking.',
      );
    }
  }
}

final orderTrackingProvider = NotifierProvider.autoDispose
    .family<OrderTrackingController, OrderTrackingUiState, String>(
  OrderTrackingController.new,
);

final orderTimelineProvider =
    Provider.autoDispose.family<List<OrderTimelineEntry>, String>((ref, id) {
  final trackState = ref.watch(orderTrackingProvider(id));
  final activeSplit = trackState.activeSplit;
  if (activeSplit != null && activeSplit.timeline.isNotEmpty) {
    return activeSplit.timeline;
  }
  return trackState.tracking?.timeline ?? const [];
});

final deliveryLocationProvider = Provider.autoDispose.family<
    ({
      GeoCoordinatePoint? pickup,
      GeoCoordinatePoint? destination,
      GeoCoordinatePoint? liveDriver,
      String? lastKnownLocationText,
      String? lastUpdatedAt,
      bool isLiveStale,
      bool isOrderCompleted,
    }),
    String>((ref, id) {
  final trackState = ref.watch(orderTrackingProvider(id));
  final snap = trackState.tracking;
  final split = trackState.activeSplit;
  final shipment = trackState.activeShipment;
  final completed = snap?.isCompletedOrCancelled ?? false;

  return (
    pickup: split?.pickupCoordinates ?? shipment?.pickupCoordinates,
    destination: snap?.destinationCoordinates,
    liveDriver: completed ? null : shipment?.liveCoordinates,
    lastKnownLocationText: shipment?.lastKnownLocation,
    lastUpdatedAt: shipment?.lastLocationUpdatedAt,
    isLiveStale: completed ? true : (shipment?.isLiveLocationStale ?? true),
    isOrderCompleted: completed,
  );
});

// ---------------------------------------------------------------------------
// Order Cancellation & Refund State
// ---------------------------------------------------------------------------

class OrderCancellationUiState {
  final bool isCheckingEligibility;
  final bool isSubmitting;
  final CancelEligibilitySnapshot? eligibility;
  final CustomerOrderEntity? cancelledOrder;
  final String? errorMessage;

  const OrderCancellationUiState({
    this.isCheckingEligibility = false,
    this.isSubmitting = false,
    this.eligibility,
    this.cancelledOrder,
    this.errorMessage,
  });

  OrderCancellationUiState copyWith({
    bool? isCheckingEligibility,
    bool? isSubmitting,
    CancelEligibilitySnapshot? eligibility,
    bool clearEligibility = false,
    CustomerOrderEntity? cancelledOrder,
    bool clearCancelledOrder = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OrderCancellationUiState(
      isCheckingEligibility:
          isCheckingEligibility ?? this.isCheckingEligibility,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      eligibility: clearEligibility ? null : (eligibility ?? this.eligibility),
      cancelledOrder:
          clearCancelledOrder ? null : (cancelledOrder ?? this.cancelledOrder),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OrderCancellationNotifier extends Notifier<OrderCancellationUiState> {
  @override
  OrderCancellationUiState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated || prev?.customerId != next.customerId) {
        state = const OrderCancellationUiState();
      }
    });
    return const OrderCancellationUiState();
  }

  void reset() {
    state = const OrderCancellationUiState();
  }

  Future<CancelEligibilitySnapshot?> checkEligibility(String idOrNumber) async {
    state = state.copyWith(
      isCheckingEligibility: true,
      clearEligibility: true,
      clearCancelledOrder: true,
      clearError: true,
    );
    try {
      final elig = await ref
          .read(ordersRepositoryProvider)
          .checkCancelEligibility(idOrNumber);
      state = state.copyWith(isCheckingEligibility: false, eligibility: elig);
      return elig;
    } catch (e) {
      state = state.copyWith(
        isCheckingEligibility: false,
        errorMessage: e is OrdersFailure
            ? e.message
            : 'Unable to verify cancellation eligibility.',
      );
      return null;
    }
  }

  Future<CustomerOrderEntity?> confirmCancellation({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final updated = await ref.read(ordersRepositoryProvider).cancelOrder(
            idOrNumber: idOrNumber,
            reasonCode: reasonCode,
            reasonLabel: reasonLabel,
            comments: comments,
          );
      state = state.copyWith(isSubmitting: false, cancelledOrder: updated);

      unawaited(ref.read(customerOrdersProvider.notifier).refreshSilently());
      if (updated.refundSummary.walletRefundAmount > 0) {
        unawaited(
          ref
              .read(walletProvider.notifier)
              .loadWallet(forceRefresh: true)
              .catchError((_) {}),
        );
      }
      return updated;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage:
            e is OrdersFailure ? e.message : 'Unable to cancel this order.',
      );
      return null;
    }
  }
}

final orderCancellationProvider =
    NotifierProvider<OrderCancellationNotifier, OrderCancellationUiState>(
  OrderCancellationNotifier.new,
);

final orderRefundStatusProvider =
    FutureProvider.autoDispose.family<OrderRefundSummary, String>(
  (ref, orderIdOrNumber) async {
    return ref
        .read(ordersRepositoryProvider)
        .fetchOrderRefunds(orderIdOrNumber);
  },
);
