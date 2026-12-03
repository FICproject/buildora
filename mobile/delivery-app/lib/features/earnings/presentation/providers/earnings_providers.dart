import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/earnings_remote_datasource.dart';
import '../../data/repositories/earnings_repository_impl.dart';
import '../../domain/entities/earnings_entities.dart';
import '../../domain/repositories/earnings_repository.dart';

final earningsRemoteDataSourceProvider =
    Provider<EarningsRemoteDataSource>((ref) {
  return EarningsRemoteDataSource(ref.watch(apiClientProvider));
});

final earningsRepositoryProvider = Provider<EarningsRepository>((ref) {
  return EarningsRepositoryImpl(ref.watch(earningsRemoteDataSourceProvider));
});

final earningsEnableSocketProvider = Provider<bool>((ref) => true);

class EarningsState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMoreDeliveries;
  final bool isLoadingSettlements;
  final bool isLoadingSettlementDetail;
  final EarningsPeriodFilter period;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String settlementStatusFilter;
  final String settlementSearchQuery;
  final String transactionTypeFilter;
  final int activeTabIndex;
  final EarningsSummarySnapshot? summary;
  final DeliveryEarningsFeedSnapshot? deliveryEarnings;
  final PartnerWalletSnapshot? wallet;
  final SettlementsFeedSnapshot? settlements;
  final SettlementRecordEntity? selectedSettlementDetail;
  final FinancialTransactionsSnapshot? transactions;
  final IncentivesSnapshot? incentives;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? settlementDetailError;

  const EarningsState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMoreDeliveries = false,
    this.isLoadingSettlements = false,
    this.isLoadingSettlementDetail = false,
    this.period = EarningsPeriodFilter.weekly,
    this.fromDate,
    this.toDate,
    this.settlementStatusFilter = 'ALL',
    this.settlementSearchQuery = '',
    this.transactionTypeFilter = 'ALL',
    this.activeTabIndex = 0,
    this.summary,
    this.deliveryEarnings,
    this.wallet,
    this.settlements,
    this.selectedSettlementDetail,
    this.transactions,
    this.incentives,
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.settlementDetailError,
  });

  EarningsState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMoreDeliveries,
    bool? isLoadingSettlements,
    bool? isLoadingSettlementDetail,
    EarningsPeriodFilter? period,
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
    String? settlementStatusFilter,
    String? settlementSearchQuery,
    String? transactionTypeFilter,
    int? activeTabIndex,
    EarningsSummarySnapshot? summary,
    DeliveryEarningsFeedSnapshot? deliveryEarnings,
    PartnerWalletSnapshot? wallet,
    SettlementsFeedSnapshot? settlements,
    SettlementRecordEntity? selectedSettlementDetail,
    FinancialTransactionsSnapshot? transactions,
    IncentivesSnapshot? incentives,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? settlementDetailError,
    bool clearSettlementDetailError = false,
  }) {
    return EarningsState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMoreDeliveries:
          isLoadingMoreDeliveries ?? this.isLoadingMoreDeliveries,
      isLoadingSettlements: isLoadingSettlements ?? this.isLoadingSettlements,
      isLoadingSettlementDetail:
          isLoadingSettlementDetail ?? this.isLoadingSettlementDetail,
      period: period ?? this.period,
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      settlementStatusFilter:
          settlementStatusFilter ?? this.settlementStatusFilter,
      settlementSearchQuery:
          settlementSearchQuery ?? this.settlementSearchQuery,
      transactionTypeFilter:
          transactionTypeFilter ?? this.transactionTypeFilter,
      activeTabIndex: activeTabIndex ?? this.activeTabIndex,
      summary: summary ?? this.summary,
      deliveryEarnings: deliveryEarnings ?? this.deliveryEarnings,
      wallet: wallet ?? this.wallet,
      settlements: settlements ?? this.settlements,
      selectedSettlementDetail:
          selectedSettlementDetail ?? this.selectedSettlementDetail,
      transactions: transactions ?? this.transactions,
      incentives: incentives ?? this.incentives,
      socketState: socketState ?? this.socketState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      settlementDetailError: clearSettlementDetailError
          ? null
          : (settlementDetailError ?? this.settlementDetailError),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isLoadingMoreDeliveries,
        isLoadingSettlements,
        isLoadingSettlementDetail,
        period,
        fromDate,
        toDate,
        settlementStatusFilter,
        settlementSearchQuery,
        transactionTypeFilter,
        activeTabIndex,
        summary,
        deliveryEarnings,
        wallet,
        settlements,
        selectedSettlementDetail,
        transactions,
        incentives,
        socketState,
        errorMessage,
        settlementDetailError,
      ];
}

class EarningsController extends Notifier<EarningsState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;
  int _generation = 0;

  static const _subscribedEvents = <String>[
    SocketConfig.eventDeliveryAssignmentUpdated,
    'delivery_partner.kyc.updated',
    'delivery_partner.earnings.updated',
    'delivery_partner.settlement.updated',
    'settlement.status.updated',
  ];

  @override
  EarningsState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switched = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switched) {
        _detachSocketListeners();
        state = const EarningsState();
      }
    });
    ref.onDispose(_detachSocketListeners);
    return const EarningsState();
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    await _loadAll(showSkeleton: state.summary == null);
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refresh({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;
    await _loadAll(
      showSkeleton: false,
      markRefreshing: !silent,
      clearError: !silent,
    );
  }

  void setTabIndex(int index) {
    state = state.copyWith(activeTabIndex: index);
  }

  Future<void> setPeriod(EarningsPeriodFilter period) async {
    if (state.period == period &&
        state.fromDate == null &&
        state.toDate == null) {
      return;
    }
    state = state.copyWith(
      period: period,
      clearFromDate: true,
      clearToDate: true,
      clearError: true,
    );
    await _loadAll(showSkeleton: false, markRefreshing: true);
  }

  Future<void> setDateRange(DateTime? from, DateTime? to) async {
    state = state.copyWith(
      fromDate: from,
      clearFromDate: from == null,
      toDate: to,
      clearToDate: to == null,
      clearError: true,
    );
    await _loadAll(showSkeleton: false, markRefreshing: true);
  }

  Future<void> loadMoreDeliveries() async {
    final feed = state.deliveryEarnings;
    if (state.isLoadingMoreDeliveries ||
        feed == null ||
        !feed.pagination.hasNextPage) {
      return;
    }

    state = state.copyWith(isLoadingMoreDeliveries: true);
    try {
      final nextPage = feed.pagination.page + 1;
      final next =
          await ref.read(earningsRepositoryProvider).fetchDeliveryEarnings(
                fromDate: state.fromDate,
                toDate: state.toDate,
                page: nextPage,
              );
      if (!ref.mounted) return;
      final seen = feed.items.map((e) => e.vendorOrderId).toSet();
      final merged = [
        ...feed.items,
        ...next.items.where((it) => !seen.contains(it.vendorOrderId)),
      ];
      state = state.copyWith(
        isLoadingMoreDeliveries: false,
        deliveryEarnings: DeliveryEarningsFeedSnapshot(
          configured: next.configured,
          currency: next.currency,
          items: merged,
          pagination: next.pagination,
          unavailableReason: next.unavailableReason,
        ),
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingMoreDeliveries: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> loadSettlements({
    String? status,
    String? search,
  }) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    final nextStatus = status ?? state.settlementStatusFilter;
    final nextSearch = search ?? state.settlementSearchQuery;
    state = state.copyWith(
      isLoadingSettlements: true,
      settlementStatusFilter: nextStatus,
      settlementSearchQuery: nextSearch,
      clearError: true,
    );

    try {
      final res = await ref.read(earningsRepositoryProvider).fetchSettlements(
            status: nextStatus,
            search: nextSearch,
            fromDate: state.fromDate,
            toDate: state.toDate,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingSettlements: false,
        settlements: res,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingSettlements: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> loadSettlementDetail(String settlementId) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    state = state.copyWith(
      isLoadingSettlementDetail: true,
      clearSettlementDetailError: true,
    );
    try {
      final detail = await ref
          .read(earningsRepositoryProvider)
          .fetchSettlementDetail(settlementId);
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingSettlementDetail: false,
        selectedSettlementDetail: detail,
        clearSettlementDetailError: true,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingSettlementDetail: false,
        settlementDetailError: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _loadAll({
    required bool showSkeleton,
    bool markRefreshing = false,
    bool clearError = true,
  }) async {
    final gen = ++_generation;
    state = state.copyWith(
      isLoading: showSkeleton,
      isRefreshing: markRefreshing,
      clearError: clearError,
    );

    try {
      final repo = ref.read(earningsRepositoryProvider);
      final results = await Future.wait([
        repo.fetchSummary(
          period: state.period,
          fromDate: state.fromDate,
          toDate: state.toDate,
        ),
        repo.fetchDeliveryEarnings(
          fromDate: state.fromDate,
          toDate: state.toDate,
          page: 1,
        ),
        repo.fetchWallet(
          fromDate: state.fromDate,
          toDate: state.toDate,
          page: 1,
        ),
        repo.fetchSettlements(
          status: state.settlementStatusFilter,
          search: state.settlementSearchQuery,
          fromDate: state.fromDate,
          toDate: state.toDate,
          page: 1,
        ),
        repo.fetchTransactions(
          type: state.transactionTypeFilter,
          fromDate: state.fromDate,
          toDate: state.toDate,
          page: 1,
        ),
        repo.fetchIncentives(),
      ]);

      if (!ref.mounted || gen != _generation) return;

      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        summary: results[0] as EarningsSummarySnapshot,
        deliveryEarnings: results[1] as DeliveryEarningsFeedSnapshot,
        wallet: results[2] as PartnerWalletSnapshot,
        settlements: results[3] as SettlementsFeedSnapshot,
        transactions: results[4] as FinancialTransactionsSnapshot,
        incentives: results[5] as IncentivesSnapshot,
        clearError: true,
      );
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(earningsEnableSocketProvider)) return;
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
      socket.on(evt, _onRealtimeFinancialEvent);
    }
  }

  void _onRealtimeFinancialEvent(dynamic data) {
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
    }

    // Never trust Socket.IO payload to mutate balances locally — always re-fetch authoritative backend state.
    unawaited(refresh(silent: true));
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketHandlersAttached && _attachedSocket != null) {
      for (final evt in _subscribedEvents) {
        _attachedSocket!.off(evt, _onRealtimeFinancialEvent);
      }
    }
    _attachedSocket = null;
    _socketHandlersAttached = false;
  }
}

final earningsControllerProvider =
    NotifierProvider<EarningsController, EarningsState>(
  EarningsController.new,
);
