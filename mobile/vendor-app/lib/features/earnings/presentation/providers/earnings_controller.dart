import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/earnings_models.dart';
import 'earnings_providers.dart';

class EarningsState extends Equatable {
  const EarningsState({
    this.summary = const FinancialSummaryModel(),
    this.settlements = const <VendorSettlementModel>[],
    this.selectedPeriod = FinancialPeriodFilter.all,
    this.dateFrom,
    this.dateTo,
    this.settlementStatus = SettlementStatusFilter.all,
    this.settlementSearch = '',
    this.settlementDateFrom,
    this.settlementDateTo,
    this.orderLedgerSearch = '',
    this.orderLedgerStatusFilter = 'ALL',
    this.orderLedgerNewestFirst = true,
    this.settlementPage = 1,
    this.settlementTotal = 0,
    this.settlementTotalPages = 1,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMoreSettlements = false,
    this.isRequestingPayout = false,
    this.isUpdatingBank = false,
    this.hasLoadedOnce = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final FinancialSummaryModel summary;
  final List<VendorSettlementModel> settlements;
  final FinancialPeriodFilter selectedPeriod;
  final String? dateFrom;
  final String? dateTo;
  final SettlementStatusFilter settlementStatus;
  final String settlementSearch;
  final String? settlementDateFrom;
  final String? settlementDateTo;
  final String orderLedgerSearch;
  final String orderLedgerStatusFilter;
  final bool orderLedgerNewestFirst;
  final int settlementPage;
  final int settlementTotal;
  final int settlementTotalPages;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMoreSettlements;
  final bool isRequestingPayout;
  final bool isUpdatingBank;
  final bool hasLoadedOnce;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get hasMoreSettlements => settlementPage < settlementTotalPages;

  List<OrderFinancialBreakdown> get filteredOrderBreakdowns {
    var list = List<OrderFinancialBreakdown>.from(summary.orderBreakdowns);
    if (orderLedgerStatusFilter != 'ALL') {
      list = list
          .where(
            (o) =>
                o.settlementStatus.toUpperCase() ==
                    orderLedgerStatusFilter.toUpperCase() ||
                o.paymentStatus.toUpperCase() ==
                    orderLedgerStatusFilter.toUpperCase(),
          )
          .toList();
    }
    final q = orderLedgerSearch.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (o) =>
                o.orderNumber.toLowerCase().contains(q) ||
                o.orderId.toLowerCase().contains(q) ||
                o.items.any(
                  (i) =>
                      i.name.toLowerCase().contains(q) ||
                      i.sku.toLowerCase().contains(q),
                ),
          )
          .toList();
    }
    list.sort(
      (a, b) => orderLedgerNewestFirst
          ? b.orderDate.compareTo(a.orderDate)
          : a.orderDate.compareTo(b.orderDate),
    );
    return list;
  }

  EarningsState copyWith({
    FinancialSummaryModel? summary,
    List<VendorSettlementModel>? settlements,
    FinancialPeriodFilter? selectedPeriod,
    String? dateFrom,
    String? dateTo,
    bool clearPeriodDates = false,
    SettlementStatusFilter? settlementStatus,
    String? settlementSearch,
    String? settlementDateFrom,
    String? settlementDateTo,
    bool clearSettlementDates = false,
    String? orderLedgerSearch,
    String? orderLedgerStatusFilter,
    bool? orderLedgerNewestFirst,
    int? settlementPage,
    int? settlementTotal,
    int? settlementTotalPages,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMoreSettlements,
    bool? isRequestingPayout,
    bool? isUpdatingBank,
    bool? hasLoadedOnce,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return EarningsState(
      summary: summary ?? this.summary,
      settlements: settlements ?? this.settlements,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      dateFrom: clearPeriodDates ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearPeriodDates ? null : (dateTo ?? this.dateTo),
      settlementStatus: settlementStatus ?? this.settlementStatus,
      settlementSearch: settlementSearch ?? this.settlementSearch,
      settlementDateFrom: clearSettlementDates
          ? null
          : (settlementDateFrom ?? this.settlementDateFrom),
      settlementDateTo: clearSettlementDates
          ? null
          : (settlementDateTo ?? this.settlementDateTo),
      orderLedgerSearch: orderLedgerSearch ?? this.orderLedgerSearch,
      orderLedgerStatusFilter:
          orderLedgerStatusFilter ?? this.orderLedgerStatusFilter,
      orderLedgerNewestFirst:
          orderLedgerNewestFirst ?? this.orderLedgerNewestFirst,
      settlementPage: settlementPage ?? this.settlementPage,
      settlementTotal: settlementTotal ?? this.settlementTotal,
      settlementTotalPages: settlementTotalPages ?? this.settlementTotalPages,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMoreSettlements:
          isLoadingMoreSettlements ?? this.isLoadingMoreSettlements,
      isRequestingPayout: isRequestingPayout ?? this.isRequestingPayout,
      isUpdatingBank: isUpdatingBank ?? this.isUpdatingBank,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        summary,
        settlements,
        selectedPeriod,
        dateFrom,
        dateTo,
        settlementStatus,
        settlementSearch,
        settlementDateFrom,
        settlementDateTo,
        orderLedgerSearch,
        orderLedgerStatusFilter,
        orderLedgerNewestFirst,
        settlementPage,
        settlementTotal,
        settlementTotalPages,
        isLoading,
        isRefreshing,
        isLoadingMoreSettlements,
        isRequestingPayout,
        isUpdatingBank,
        hasLoadedOnce,
        errorMessage,
        feedbackMessage,
      ];
}

class EarningsController extends Notifier<EarningsState> {
  static const Uuid _uuid = Uuid();
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _searchDebounce;
  int _loadToken = 0;

  @override
  EarningsState build() {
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
    return const EarningsState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.settlementStatusUpdated ||
            name == SocketEvents.paymentStatusUpdated ||
            name == SocketEvents.orderStatusUpdated ||
            name == SocketEvents.vendorDocumentReviewed) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op in widget tests without live SocketService stream.
    }
  }

  Future<void> initialize() async {
    if (state.hasLoadedOnce) return;
    state = state.copyWith(isLoading: true, clearError: true);
    await _loadAll();
  }

  Future<void> refresh() async {
    state = state.copyWith(
      isRefreshing: true,
      isLoading: !state.hasLoadedOnce,
      clearError: true,
    );
    await _loadAll();
  }

  Future<void> setPeriod(
    FinancialPeriodFilter period, {
    String? dateFrom,
    String? dateTo,
  }) async {
    state = state.copyWith(
      selectedPeriod: period,
      dateFrom: dateFrom,
      dateTo: dateTo,
      clearPeriodDates: period != FinancialPeriodFilter.custom,
      isLoading: true,
      clearError: true,
    );
    await _loadSummaryOnly();
  }

  Future<void> setSettlementStatus(SettlementStatusFilter status) async {
    if (state.settlementStatus == status && state.hasLoadedOnce) return;
    state = state.copyWith(
      settlementStatus: status,
      isLoading: true,
      clearError: true,
    );
    await _loadSettlementsPage(page: 1, replace: true);
  }

  void setSettlementSearch(String query) {
    state = state.copyWith(settlementSearch: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _loadSettlementsPage(page: 1, replace: true);
    });
  }

  Future<void> setSettlementDateRange(
      {String? dateFrom, String? dateTo}) async {
    state = state.copyWith(
      settlementDateFrom: dateFrom,
      settlementDateTo: dateTo,
      clearSettlementDates: dateFrom == null && dateTo == null,
      isLoading: true,
      clearError: true,
    );
    await _loadSettlementsPage(page: 1, replace: true);
  }

  Future<void> loadMoreSettlements() async {
    if (state.isLoading ||
        state.isLoadingMoreSettlements ||
        !state.hasMoreSettlements) {
      return;
    }
    state = state.copyWith(isLoadingMoreSettlements: true, clearError: true);
    await _loadSettlementsPage(page: state.settlementPage + 1, replace: false);
  }

  void setOrderLedgerFilters({
    String? search,
    String? statusFilter,
    bool? newestFirst,
  }) {
    state = state.copyWith(
      orderLedgerSearch: search ?? state.orderLedgerSearch,
      orderLedgerStatusFilter: statusFilter ?? state.orderLedgerStatusFilter,
      orderLedgerNewestFirst: newestFirst ?? state.orderLedgerNewestFirst,
    );
  }

  Future<bool> requestPayout({double? amount}) async {
    if (state.isRequestingPayout) return false;
    state = state.copyWith(
      isRequestingPayout: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final res = await ref.read(earningsRepositoryProvider).requestPayout(
            amount: amount,
            idempotencyKey: 'payout-req-${_uuid.v4()}',
          );
      state = state.copyWith(
        isRequestingPayout: false,
        feedbackMessage: res.message,
      );
      await _loadAll();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(
        isRequestingPayout: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isRequestingPayout: false,
        errorMessage: 'Unable to submit payout request right now.',
      );
      return false;
    }
  }

  Future<bool> updateBankDetails({
    required String accountHolderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
    required String accountType,
  }) async {
    if (state.isUpdatingBank) return false;
    state = state.copyWith(
      isUpdatingBank: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final masked =
          await ref.read(earningsRepositoryProvider).updateBankDetails(
                accountHolderName: accountHolderName,
                bankName: bankName,
                accountNumber: accountNumber,
                ifsc: ifsc,
                accountType: accountType,
              );
      state = state.copyWith(
        isUpdatingBank: false,
        feedbackMessage:
            'Bank details updated (${masked.accountNumberMasked}) — Verification pending review.',
      );
      await _loadAll();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isUpdatingBank: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isUpdatingBank: false,
        errorMessage: 'Unable to update bank details.',
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearFeedback: true);
  }

  Future<void> _loadAll() async {
    final token = ++_loadToken;
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchFinancialSummary(
          period: state.selectedPeriod,
          dateFrom: state.dateFrom,
          dateTo: state.dateTo,
        ),
        repo.fetchSettlements(
          status: state.settlementStatus,
          search: state.settlementSearch,
          dateFrom: state.settlementDateFrom,
          dateTo: state.settlementDateTo,
          page: 1,
          limit: 20,
        ),
      ]);
      if (token != _loadToken) return;
      final summary = results[0] as FinancialSummaryModel;
      final pageData = results[1] as SettlementListPage;
      state = state.copyWith(
        summary: summary,
        settlements: pageData.items,
        settlementPage: pageData.page,
        settlementTotal: pageData.total,
        settlementTotalPages: pageData.totalPages,
        isLoading: false,
        isRefreshing: false,
        hasLoadedOnce: true,
        clearError: true,
      );
    } on AppException catch (e) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Unable to load payment and settlement records.',
      );
    }
  }

  Future<void> _loadSummaryOnly() async {
    final token = ++_loadToken;
    try {
      final summary =
          await ref.read(earningsRepositoryProvider).fetchFinancialSummary(
                period: state.selectedPeriod,
                dateFrom: state.dateFrom,
                dateTo: state.dateTo,
              );
      if (token != _loadToken) return;
      state = state.copyWith(
        summary: summary,
        isLoading: false,
        isRefreshing: false,
        hasLoadedOnce: true,
        clearError: true,
      );
    } on AppException catch (e) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Failed to update financial summary.',
      );
    }
  }

  Future<void> _loadSettlementsPage({
    required int page,
    required bool replace,
  }) async {
    final token = ++_loadToken;
    try {
      final res = await ref.read(earningsRepositoryProvider).fetchSettlements(
            status: state.settlementStatus,
            search: state.settlementSearch,
            dateFrom: state.settlementDateFrom,
            dateTo: state.settlementDateTo,
            page: page,
            limit: 20,
          );
      if (token != _loadToken) return;
      final merged = replace
          ? res.items
          : <VendorSettlementModel>[
              ...state.settlements,
              ...res.items.where(
                (n) => !state.settlements.any((e) => e.id == n.id),
              ),
            ];
      state = state.copyWith(
        settlements: merged,
        settlementPage: res.page,
        settlementTotal: res.total,
        settlementTotalPages: res.totalPages,
        isLoading: false,
        isRefreshing: false,
        isLoadingMoreSettlements: false,
        clearError: true,
      );
    } on AppException catch (e) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        isLoadingMoreSettlements: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (token != _loadToken) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        isLoadingMoreSettlements: false,
        errorMessage: 'Unable to load settlement history.',
      );
    }
  }
}

class SettlementDetailController
    extends Notifier<AsyncValue<VendorSettlementModel>> {
  SettlementDetailController(this.settlementId);

  final String settlementId;

  @override
  AsyncValue<VendorSettlementModel> build() {
    return const AsyncValue<VendorSettlementModel>.loading();
  }

  Future<void> load() async {
    state = const AsyncValue<VendorSettlementModel>.loading();
    try {
      final item = await ref
          .read(earningsRepositoryProvider)
          .fetchSettlementById(settlementId);
      state = AsyncValue<VendorSettlementModel>.data(item);
    } catch (e, st) {
      state = AsyncValue<VendorSettlementModel>.error(e, st);
    }
  }
}
