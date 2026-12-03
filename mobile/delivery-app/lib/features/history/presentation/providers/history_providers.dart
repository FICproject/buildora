import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/delivery_history_remote_datasource.dart';
import '../../data/repositories/delivery_history_repository_impl.dart';
import '../../domain/entities/delivery_history_entities.dart';
import '../../domain/repositories/delivery_history_repository.dart';

final deliveryHistoryRemoteDataSourceProvider =
    Provider<DeliveryHistoryRemoteDataSource>((ref) {
  return DeliveryHistoryRemoteDataSource(ref.watch(apiClientProvider));
});

final deliveryHistoryRepositoryProvider =
    Provider<DeliveryHistoryRepository>((ref) {
  return DeliveryHistoryRepositoryImpl(
    ref.watch(deliveryHistoryRemoteDataSourceProvider),
  );
});

final historyEnableSocketProvider = Provider<bool>((ref) => true);

class HistoryState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool isLoadingDetail;
  final DeliveryHistoryQueryParams query;
  final List<DeliveryHistoryItem> items;
  final HistoryCounts? counts;
  final HistoryPagination? pagination;
  final bool earningsConfigured;
  final bool distanceConfigured;
  final DateTime? syncedAt;
  final DeliveryHistoryItem? selectedDetail;
  final String? errorMessage;
  final String? loadMoreErrorMessage;
  final String? detailErrorMessage;
  final SocketConnectionState socketState;

  const HistoryState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.isLoadingDetail = false,
    this.query = const DeliveryHistoryQueryParams(),
    this.items = const <DeliveryHistoryItem>[],
    this.counts,
    this.pagination,
    this.earningsConfigured = false,
    this.distanceConfigured = false,
    this.syncedAt,
    this.selectedDetail,
    this.errorMessage,
    this.loadMoreErrorMessage,
    this.detailErrorMessage,
    this.socketState = SocketConnectionState.disconnected,
  });

  bool get hasMore => pagination?.hasNextPage == true;

  HistoryState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? isLoadingDetail,
    DeliveryHistoryQueryParams? query,
    List<DeliveryHistoryItem>? items,
    HistoryCounts? counts,
    HistoryPagination? pagination,
    bool? earningsConfigured,
    bool? distanceConfigured,
    DateTime? syncedAt,
    DeliveryHistoryItem? selectedDetail,
    bool clearSelectedDetail = false,
    String? errorMessage,
    bool clearError = false,
    String? loadMoreErrorMessage,
    bool clearLoadMoreError = false,
    String? detailErrorMessage,
    bool clearDetailError = false,
    SocketConnectionState? socketState,
  }) {
    return HistoryState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      query: query ?? this.query,
      items: items ?? this.items,
      counts: counts ?? this.counts,
      pagination: pagination ?? this.pagination,
      earningsConfigured: earningsConfigured ?? this.earningsConfigured,
      distanceConfigured: distanceConfigured ?? this.distanceConfigured,
      syncedAt: syncedAt ?? this.syncedAt,
      selectedDetail:
          clearSelectedDetail ? null : (selectedDetail ?? this.selectedDetail),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      loadMoreErrorMessage: clearLoadMoreError
          ? null
          : (loadMoreErrorMessage ?? this.loadMoreErrorMessage),
      detailErrorMessage: clearDetailError
          ? null
          : (detailErrorMessage ?? this.detailErrorMessage),
      socketState: socketState ?? this.socketState,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isLoadingMore,
        isLoadingDetail,
        query,
        items,
        counts,
        pagination,
        earningsConfigured,
        distanceConfigured,
        syncedAt,
        selectedDetail,
        errorMessage,
        loadMoreErrorMessage,
        detailErrorMessage,
        socketState,
      ];
}

class HistoryController extends Notifier<HistoryState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;
  Timer? _searchDebounce;
  int _requestGeneration = 0;

  static const _subscribedEvents = <String>[
    SocketConfig.eventDeliveryAssignmentUpdated,
    SocketConfig.eventDeliveryRequestCancelled,
    SocketConfig.eventDeliveryRequestExpired,
    SocketConfig.eventDeliveryRequestRejected,
    SocketConfig.eventOrderStatusUpdated,
  ];

  @override
  HistoryState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        _searchDebounce?.cancel();
        _detachSocketListeners();
        state = const HistoryState();
      }
    });

    ref.onDispose(() {
      _searchDebounce?.cancel();
      _detachSocketListeners();
    });

    return const HistoryState();
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    await _fetchPage1(showLoadingSpinner: state.counts == null);
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refresh({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;
    await _fetchPage1(
      showLoadingSpinner: false,
      markRefreshing: !silent,
      clearError: !silent,
    );
  }

  Future<void> setCategory(DeliveryHistoryCategory category) async {
    if (state.query.status == category) return;
    state = state.copyWith(
      query: state.query.copyWith(status: category, page: 1),
      clearError: true,
      clearLoadMoreError: true,
    );
    await _fetchPage1(showLoadingSpinner: true);
  }

  void setSearchQuery(String value) {
    _searchDebounce?.cancel();
    state = state.copyWith(
      query: state.query.copyWith(search: value, page: 1),
      clearError: true,
    );
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!ref.mounted) return;
      unawaited(_fetchPage1(showLoadingSpinner: true));
    });
  }

  Future<void> applySearchImmediately(String value) async {
    _searchDebounce?.cancel();
    state = state.copyWith(
      query: state.query.copyWith(search: value, page: 1),
      clearError: true,
    );
    await _fetchPage1(showLoadingSpinner: true);
  }

  Future<void> setDateRange(DateTime? from, DateTime? to) async {
    state = state.copyWith(
      query: state.query.copyWith(
        fromDate: from,
        clearFromDate: from == null,
        toDate: to,
        clearToDate: to == null,
        page: 1,
      ),
      clearError: true,
    );
    await _fetchPage1(showLoadingSpinner: true);
  }

  Future<void> setSort(DeliveryHistorySort sort) async {
    if (state.query.sort == sort) return;
    state = state.copyWith(
      query: state.query.copyWith(sort: sort, page: 1),
      clearError: true,
    );
    await _fetchPage1(showLoadingSpinner: true);
  }

  Future<void> clearFilters() async {
    _searchDebounce?.cancel();
    state = state.copyWith(
      query: const DeliveryHistoryQueryParams(),
      clearError: true,
      clearLoadMoreError: true,
    );
    await _fetchPage1(showLoadingSpinner: true);
  }

  Future<void> loadMore() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final nextPage = (state.pagination?.page ?? state.query.page) + 1;
    final gen = _requestGeneration;

    state = state.copyWith(
      isLoadingMore: true,
      clearLoadMoreError: true,
    );

    try {
      final nextQuery = state.query.copyWith(page: nextPage);
      final snap = await ref
          .read(deliveryHistoryRepositoryProvider)
          .fetchHistory(nextQuery);
      if (!ref.mounted || gen != _requestGeneration) return;

      final existingIds = state.items.map((e) => e.vendorOrderId).toSet();
      final merged = [
        ...state.items,
        ...snap.items
            .where((item) => !existingIds.contains(item.vendorOrderId)),
      ];

      state = state.copyWith(
        isLoadingMore: false,
        query: nextQuery,
        items: merged,
        counts: snap.counts,
        pagination: snap.pagination,
        earningsConfigured: snap.earningsConfigured,
        distanceConfigured: snap.distanceConfigured,
        syncedAt: snap.syncedAt,
      );
    } catch (e) {
      if (!ref.mounted || gen != _requestGeneration) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> loadDetail(String historyId) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    final existingMatch = state.items.where(
      (it) => it.vendorOrderId == historyId || it.shipmentId == historyId,
    );
    state = state.copyWith(
      isLoadingDetail: true,
      selectedDetail:
          existingMatch.isNotEmpty ? existingMatch.first : state.selectedDetail,
      clearDetailError: true,
    );

    try {
      final detail = await ref
          .read(deliveryHistoryRepositoryProvider)
          .fetchHistoryDetail(historyId);
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        selectedDetail: detail,
        clearDetailError: true,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        detailErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _fetchPage1({
    required bool showLoadingSpinner,
    bool markRefreshing = false,
    bool clearError = true,
  }) async {
    final gen = ++_requestGeneration;
    final page1Query = state.query.copyWith(page: 1);

    state = state.copyWith(
      query: page1Query,
      isLoading: showLoadingSpinner,
      isRefreshing: markRefreshing,
      clearError: clearError,
      clearLoadMoreError: true,
    );

    try {
      final snap = await ref
          .read(deliveryHistoryRepositoryProvider)
          .fetchHistory(page1Query);
      if (!ref.mounted || gen != _requestGeneration) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        query: page1Query,
        items: snap.items,
        counts: snap.counts,
        pagination: snap.pagination,
        earningsConfigured: snap.earningsConfigured,
        distanceConfigured: snap.distanceConfigured,
        syncedAt: snap.syncedAt,
        clearError: true,
      );
    } catch (e) {
      if (!ref.mounted || gen != _requestGeneration) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(historyEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocketListeners(socket);

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocketListeners(SocketService socket) {
    if (_socketHandlersAttached) return;
    _socketHandlersAttached = true;
    _attachedSocket = socket;

    _socketStateSub = socket.stateStream.listen((nextState) {
      if (!ref.mounted) return;
      final prevDisconnected = _wasDisconnected;
      _wasDisconnected = nextState == SocketConnectionState.disconnected ||
          nextState == SocketConnectionState.error ||
          nextState == SocketConnectionState.reconnecting;
      state = state.copyWith(socketState: nextState);
      if (prevDisconnected && nextState == SocketConnectionState.connected) {
        unawaited(refresh(silent: true));
      }
    });

    for (final evt in _subscribedEvents) {
      socket.on(evt, _onRealtimeEvent);
    }
  }

  void _onRealtimeEvent(dynamic data) {
    if (!ref.mounted) return;
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final eventPartnerId = map['partnerId']?.toString();
      if (eventPartnerId != null &&
          eventPartnerId.isNotEmpty &&
          auth.partnerId != null &&
          eventPartnerId != auth.partnerId) {
        return;
      }

      // Refresh history whenever a delivery reaches terminal state, cancels, rejects, or expires.
      final statusHint = (map['assignmentStatus'] ??
              map['status'] ??
              map['shipmentStatus'] ??
              '')
          .toString()
          .toUpperCase();
      final isIntermediateActive = const {
        'ASSIGNED',
        'PICKED_UP',
        'IN_TRANSIT',
        'OUT_FOR_DELIVERY',
        'READY_FOR_PICKUP',
        'READY_FOR_DISPATCH',
      }.contains(statusHint);
      if (isIntermediateActive) return;
    }

    unawaited(refresh(silent: true));
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketHandlersAttached && _attachedSocket != null) {
      for (final evt in _subscribedEvents) {
        _attachedSocket!.off(evt, _onRealtimeEvent);
      }
    }
    _attachedSocket = null;
    _socketHandlersAttached = false;
  }
}

final historyControllerProvider =
    NotifierProvider<HistoryController, HistoryState>(
  HistoryController.new,
);
