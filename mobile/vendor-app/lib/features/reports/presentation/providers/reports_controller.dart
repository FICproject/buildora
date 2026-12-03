import 'dart:async';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../../earnings/data/models/earnings_models.dart';
import '../../../inventory/data/models/inventory_models.dart';
import '../../../orders/data/models/order_models.dart';
import '../../data/models/reports_models.dart';
import 'reports_providers.dart';

class ReportsState extends Equatable {
  const ReportsState({
    this.activeTab = ReportDomainTab.overview,
    this.period = ReportPeriodPreset.all,
    this.dateFrom,
    this.dateTo,
    this.overview = const AnalyticsOverviewReport(),
    this.salesReport = const SalesReportData(),
    this.orderPage = const OrderListPage(
      summaryCounts: OrderSummaryCounts(),
      items: <VendorOrderModel>[],
      total: 0,
    ),
    this.financialSummary = const FinancialSummaryModel(),
    this.settlementsPage = const SettlementListPage(
      items: <VendorSettlementModel>[],
      total: 0,
    ),
    this.productReport = const ProductPerformanceReport(),
    this.inventoryPage = const InventoryListPage(
      summary: InventorySummary(),
      items: <VendorInventoryItem>[],
      total: 0,
    ),
    this.movementsPage = const StockMovementListPage(
      items: <StockMovementRecord>[],
      total: 0,
    ),
    this.warehouseReport = const WarehouseReportData(),
    this.cancellationReport = const CancellationRefundReport(),
    this.salesGranularity = ReportSalesGranularity.daily,
    this.salesCategory = 'ALL',
    this.salesWarehouseId = 'ALL',
    this.orderStatusFilter = OrderStatusBucket.all,
    this.orderSearch = '',
    this.productCategory = 'ALL',
    this.productStatus = 'ALL',
    this.productSearch = '',
    this.productSort = 'sales',
    this.inventoryStatus = StockHealthStatus.all,
    this.inventoryWarehouseId = 'ALL',
    this.inventorySearch = '',
    this.cancellationType = 'ALL',
    this.cancellationRefundStatus = 'ALL',
    this.cancellationSearch = '',
    this.isOverviewLoading = false,
    this.isTabLoading = false,
    this.isLoadingMore = false,
    this.isExporting = false,
    this.hasInitialized = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ReportDomainTab activeTab;
  final ReportPeriodPreset period;
  final String? dateFrom;
  final String? dateTo;

  final AnalyticsOverviewReport overview;
  final SalesReportData salesReport;
  final OrderListPage orderPage;
  final FinancialSummaryModel financialSummary;
  final SettlementListPage settlementsPage;
  final ProductPerformanceReport productReport;
  final InventoryListPage inventoryPage;
  final StockMovementListPage movementsPage;
  final WarehouseReportData warehouseReport;
  final CancellationRefundReport cancellationReport;

  final ReportSalesGranularity salesGranularity;
  final String salesCategory;
  final String salesWarehouseId;
  final OrderStatusBucket orderStatusFilter;
  final String orderSearch;
  final String productCategory;
  final String productStatus;
  final String productSearch;
  final String productSort;
  final StockHealthStatus inventoryStatus;
  final String inventoryWarehouseId;
  final String inventorySearch;
  final String cancellationType;
  final String cancellationRefundStatus;
  final String cancellationSearch;

  final bool isOverviewLoading;
  final bool isTabLoading;
  final bool isLoadingMore;
  final bool isExporting;
  final bool hasInitialized;
  final String? errorMessage;
  final String? feedbackMessage;

  ReportsState copyWith({
    ReportDomainTab? activeTab,
    ReportPeriodPreset? period,
    String? dateFrom,
    bool clearDates = false,
    String? dateTo,
    AnalyticsOverviewReport? overview,
    SalesReportData? salesReport,
    OrderListPage? orderPage,
    FinancialSummaryModel? financialSummary,
    SettlementListPage? settlementsPage,
    ProductPerformanceReport? productReport,
    InventoryListPage? inventoryPage,
    StockMovementListPage? movementsPage,
    WarehouseReportData? warehouseReport,
    CancellationRefundReport? cancellationReport,
    ReportSalesGranularity? salesGranularity,
    String? salesCategory,
    String? salesWarehouseId,
    OrderStatusBucket? orderStatusFilter,
    String? orderSearch,
    String? productCategory,
    String? productStatus,
    String? productSearch,
    String? productSort,
    StockHealthStatus? inventoryStatus,
    String? inventoryWarehouseId,
    String? inventorySearch,
    String? cancellationType,
    String? cancellationRefundStatus,
    String? cancellationSearch,
    bool? isOverviewLoading,
    bool? isTabLoading,
    bool? isLoadingMore,
    bool? isExporting,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return ReportsState(
      activeTab: activeTab ?? this.activeTab,
      period: period ?? this.period,
      dateFrom: clearDates ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDates ? null : (dateTo ?? this.dateTo),
      overview: overview ?? this.overview,
      salesReport: salesReport ?? this.salesReport,
      orderPage: orderPage ?? this.orderPage,
      financialSummary: financialSummary ?? this.financialSummary,
      settlementsPage: settlementsPage ?? this.settlementsPage,
      productReport: productReport ?? this.productReport,
      inventoryPage: inventoryPage ?? this.inventoryPage,
      movementsPage: movementsPage ?? this.movementsPage,
      warehouseReport: warehouseReport ?? this.warehouseReport,
      cancellationReport: cancellationReport ?? this.cancellationReport,
      salesGranularity: salesGranularity ?? this.salesGranularity,
      salesCategory: salesCategory ?? this.salesCategory,
      salesWarehouseId: salesWarehouseId ?? this.salesWarehouseId,
      orderStatusFilter: orderStatusFilter ?? this.orderStatusFilter,
      orderSearch: orderSearch ?? this.orderSearch,
      productCategory: productCategory ?? this.productCategory,
      productStatus: productStatus ?? this.productStatus,
      productSearch: productSearch ?? this.productSearch,
      productSort: productSort ?? this.productSort,
      inventoryStatus: inventoryStatus ?? this.inventoryStatus,
      inventoryWarehouseId: inventoryWarehouseId ?? this.inventoryWarehouseId,
      inventorySearch: inventorySearch ?? this.inventorySearch,
      cancellationType: cancellationType ?? this.cancellationType,
      cancellationRefundStatus:
          cancellationRefundStatus ?? this.cancellationRefundStatus,
      cancellationSearch: cancellationSearch ?? this.cancellationSearch,
      isOverviewLoading: isOverviewLoading ?? this.isOverviewLoading,
      isTabLoading: isTabLoading ?? this.isTabLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isExporting: isExporting ?? this.isExporting,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        activeTab,
        period,
        dateFrom,
        dateTo,
        overview,
        salesReport,
        orderPage,
        financialSummary,
        settlementsPage,
        productReport,
        inventoryPage,
        movementsPage,
        warehouseReport,
        cancellationReport,
        salesGranularity,
        salesCategory,
        salesWarehouseId,
        orderStatusFilter,
        orderSearch,
        productCategory,
        productStatus,
        productSearch,
        productSort,
        inventoryStatus,
        inventoryWarehouseId,
        inventorySearch,
        cancellationType,
        cancellationRefundStatus,
        cancellationSearch,
        isOverviewLoading,
        isTabLoading,
        isLoadingMore,
        isExporting,
        hasInitialized,
        errorMessage,
        feedbackMessage,
      ];
}

class ReportsController extends Notifier<ReportsState> {
  final Map<String, CancelToken> _cancelTokens = <String, CancelToken>{};
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Timer? _debounceTimer;

  @override
  ReportsState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _bindRealtime();
      ref.onDispose(() {
        _debounceTimer?.cancel();
        for (final token in _cancelTokens.values) {
          if (!token.isCancelled) token.cancel('disposed');
        }
        _cancelTokens.clear();
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const ReportsState();
  }

  CancelToken _nextToken(String key) {
    final prev = _cancelTokens[key];
    if (prev != null && !prev.isCancelled) {
      prev.cancel('superseded_by_new_filter');
    }
    final next = CancelToken();
    _cancelTokens[key] = next;
    return next;
  }

  (String?, String?) _resolvedDateBounds() {
    if (state.period == ReportPeriodPreset.custom) {
      return (state.dateFrom, state.dateTo);
    }
    if (state.overview.dateFrom != null || state.overview.dateTo != null) {
      return (state.overview.dateFrom, state.overview.dateTo);
    }
    return _computeLocalDateWindow(state.period);
  }

  static (String?, String?) _computeLocalDateWindow(ReportPeriodPreset preset) {
    String fmt(DateTime d) => d.toIso8601String().substring(0, 10);
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    switch (preset) {
      case ReportPeriodPreset.today:
        final t = fmt(today);
        return (t, t);
      case ReportPeriodPreset.yesterday:
        final y = fmt(today.subtract(const Duration(days: 1)));
        return (y, y);
      case ReportPeriodPreset.last7d:
        return (fmt(today.subtract(const Duration(days: 6))), fmt(today));
      case ReportPeriodPreset.last30d:
        return (fmt(today.subtract(const Duration(days: 29))), fmt(today));
      case ReportPeriodPreset.thisMonth:
        return (fmt(DateTime.utc(today.year, today.month, 1)), fmt(today));
      case ReportPeriodPreset.prevMonth:
        final firstThis = DateTime.utc(today.year, today.month, 1);
        final lastPrev = firstThis.subtract(const Duration(days: 1));
        final firstPrev = DateTime.utc(lastPrev.year, lastPrev.month, 1);
        return (fmt(firstPrev), fmt(lastPrev));
      case ReportPeriodPreset.custom:
      case ReportPeriodPreset.all:
        return (null, null);
    }
  }

  Future<void> initialize({ReportDomainTab? initialTab}) async {
    _bindRealtime();
    final targetTab = initialTab ?? state.activeTab;
    if (state.hasInitialized && initialTab == null) {
      await refreshAll();
      return;
    }
    state = state.copyWith(activeTab: targetTab, hasInitialized: true);
    await refreshAll();
  }

  void _bindRealtime() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name == SocketEvents.orderStatusUpdated ||
            name == SocketEvents.settlementStatusUpdated ||
            name == SocketEvents.paymentStatusUpdated ||
            name == SocketEvents.inventoryUpdated) {
          refreshAll();
        }
      });
    } catch (_) {
      // Safe no-op in widget tests without live SocketService stream.
    }
  }

  Future<void> refreshAll() async {
    await loadOverview();
    await loadActiveTab(page: 1);
  }

  Future<void> loadOverview() async {
    final token = _nextToken('overview');
    state = state.copyWith(isOverviewLoading: true, clearError: true);
    try {
      final ov = await ref.read(reportsRepositoryProvider).fetchOverviewReport(
            period: state.period,
            dateFrom: state.dateFrom,
            dateTo: state.dateTo,
            cancelToken: token,
          );
      state = state.copyWith(overview: ov, isOverviewLoading: false);
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isOverviewLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isOverviewLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> selectTab(ReportDomainTab tab) async {
    if (state.activeTab == tab && !state.isTabLoading) return;
    state = state.copyWith(activeTab: tab, clearError: true);
    await loadActiveTab(page: 1);
  }

  Future<void> setPeriod(
    ReportPeriodPreset preset, {
    String? dateFrom,
    String? dateTo,
  }) async {
    state = state.copyWith(
      period: preset,
      dateFrom: preset == ReportPeriodPreset.custom ? dateFrom : null,
      dateTo: preset == ReportPeriodPreset.custom ? dateTo : null,
      clearDates: preset != ReportPeriodPreset.custom,
      clearError: true,
    );
    await refreshAll();
  }

  Future<void> setSalesGranularity(ReportSalesGranularity granularity) async {
    state = state.copyWith(salesGranularity: granularity);
    await loadSalesTab(page: 1);
  }

  Future<void> setSalesFilters({
    String? category,
    String? warehouseId,
  }) async {
    state = state.copyWith(
      salesCategory: category ?? state.salesCategory,
      salesWarehouseId: warehouseId ?? state.salesWarehouseId,
    );
    await loadSalesTab(page: 1);
  }

  Future<void> setOrderFilters({
    OrderStatusBucket? status,
    String? search,
  }) async {
    state = state.copyWith(
      orderStatusFilter: status ?? state.orderStatusFilter,
      orderSearch: search ?? state.orderSearch,
    );
    if (search != null) {
      _debounce(() => loadOrdersTab(page: 1));
    } else {
      await loadOrdersTab(page: 1);
    }
  }

  Future<void> setProductFilters({
    String? category,
    String? status,
    String? search,
    String? sort,
  }) async {
    state = state.copyWith(
      productCategory: category ?? state.productCategory,
      productStatus: status ?? state.productStatus,
      productSearch: search ?? state.productSearch,
      productSort: sort ?? state.productSort,
    );
    if (search != null) {
      _debounce(() => loadProductsTab(page: 1));
    } else {
      await loadProductsTab(page: 1);
    }
  }

  Future<void> setInventoryFilters({
    StockHealthStatus? status,
    String? warehouseId,
    String? search,
  }) async {
    state = state.copyWith(
      inventoryStatus: status ?? state.inventoryStatus,
      inventoryWarehouseId: warehouseId ?? state.inventoryWarehouseId,
      inventorySearch: search ?? state.inventorySearch,
    );
    if (search != null) {
      _debounce(() => loadInventoryTab(page: 1));
    } else {
      await loadInventoryTab(page: 1);
    }
  }

  Future<void> setCancellationFilters({
    String? type,
    String? refundStatus,
    String? search,
  }) async {
    state = state.copyWith(
      cancellationType: type ?? state.cancellationType,
      cancellationRefundStatus: refundStatus ?? state.cancellationRefundStatus,
      cancellationSearch: search ?? state.cancellationSearch,
    );
    if (search != null) {
      _debounce(() => loadCancellationsTab(page: 1));
    } else {
      await loadCancellationsTab(page: 1);
    }
  }

  void _debounce(Future<void> Function() action) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 280), () {
      unawaited(action());
    });
  }

  Future<void> loadActiveTab({int page = 1}) async {
    switch (state.activeTab) {
      case ReportDomainTab.overview:
        // Overview tab also preloads Sales trend + Order summary cleanly
        await Future.wait(<Future<void>>[
          loadSalesTab(page: 1),
          loadOrdersTab(page: 1),
        ]);
        break;
      case ReportDomainTab.sales:
        await loadSalesTab(page: page);
        break;
      case ReportDomainTab.orders:
        await loadOrdersTab(page: page);
        break;
      case ReportDomainTab.revenue:
        await loadRevenueTab(page: page);
        break;
      case ReportDomainTab.products:
        await loadProductsTab(page: page);
        break;
      case ReportDomainTab.inventory:
        await loadInventoryTab(page: page);
        break;
      case ReportDomainTab.cancellations:
        await loadCancellationsTab(page: page);
        break;
    }
  }

  Future<void> loadSalesTab({int page = 1}) async {
    final token = _nextToken('sales');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final (from, to) = _resolvedDateBounds();
      final res = await ref.read(reportsRepositoryProvider).fetchSalesReport(
            period: state.period,
            dateFrom: from,
            dateTo: to,
            granularity: state.salesGranularity,
            category: state.salesCategory,
            warehouseId: state.salesWarehouseId,
            page: page,
            limit: 15,
            cancelToken: token,
          );
      final combinedRecords = isAppend
          ? _mergeById<SalesOrderRecord>(
              state.salesReport.records,
              res.records,
              (r) => r.orderId,
            )
          : res.records;
      state = state.copyWith(
        salesReport: SalesReportData(
          period: res.period,
          periodLabel: res.periodLabel,
          granularity: res.granularity,
          lastUpdated: res.lastUpdated,
          totalSales: res.totalSales,
          grossOrderValue: res.grossOrderValue,
          totalOrders: res.totalOrders,
          averageOrderValue: res.averageOrderValue,
          topCategories: res.topCategories,
          dailySummary: res.dailySummary,
          salesByProduct: res.salesByProduct,
          salesByWarehouse: res.salesByWarehouse,
          records: combinedRecords,
          page: res.page,
          limit: res.limit,
          total: res.total,
          totalPages: res.totalPages,
        ),
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadOrdersTab({int page = 1}) async {
    final token = _nextToken('orders');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final (from, to) = _resolvedDateBounds();
      final res = await ref.read(reportsRepositoryProvider).fetchOrderReport(
            status: state.orderStatusFilter,
            search: state.orderSearch,
            dateFrom: from,
            dateTo: to,
            page: page,
            limit: 20,
            cancelToken: token,
          );
      final merged = isAppend
          ? _mergeById<VendorOrderModel>(
              state.orderPage.items,
              res.items,
              (o) => o.id,
            )
          : res.items;
      state = state.copyWith(
        orderPage: OrderListPage(
          summaryCounts: res.summaryCounts,
          items: merged,
          total: res.total,
          page: res.page,
          limit: res.limit,
          totalPages: res.totalPages,
        ),
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadRevenueTab({int page = 1}) async {
    final token = _nextToken('revenue');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final repo = ref.read(reportsRepositoryProvider);
      final (from, to) = _resolvedDateBounds();
      final finFuture = isAppend
          ? Future<FinancialSummaryModel>.value(state.financialSummary)
          : repo.fetchFinancialSummary(
              period: state.period,
              dateFrom: from,
              dateTo: to,
              cancelToken: token,
            );
      final stlFuture = repo.fetchSettlements(
        dateFrom: from,
        dateTo: to,
        page: page,
        limit: 15,
        cancelToken: token,
      );
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        finFuture,
        stlFuture,
      ]);
      final fin = results[0] as FinancialSummaryModel;
      final stl = results[1] as SettlementListPage;
      final merged = isAppend
          ? _mergeById<VendorSettlementModel>(
              state.settlementsPage.items,
              stl.items,
              (s) => s.id,
            )
          : stl.items;
      state = state.copyWith(
        financialSummary: fin,
        settlementsPage: SettlementListPage(
          items: merged,
          total: stl.total,
          page: stl.page,
          limit: stl.limit,
          totalPages: stl.totalPages,
        ),
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadProductsTab({int page = 1}) async {
    final token = _nextToken('products');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final (from, to) = _resolvedDateBounds();
      final res =
          await ref.read(reportsRepositoryProvider).fetchProductPerformance(
                period: state.period,
                dateFrom: from,
                dateTo: to,
                category: state.productCategory,
                status: state.productStatus,
                search: state.productSearch,
                sort: state.productSort,
                page: page,
                limit: 20,
                cancelToken: token,
              );
      final merged = isAppend
          ? _mergeById<ProductPerformanceRow>(
              state.productReport.items,
              res.items,
              (p) => p.productId,
            )
          : res.items;
      state = state.copyWith(
        productReport: ProductPerformanceReport(
          summary: res.summary,
          categories: res.categories,
          items: merged,
          total: res.total,
          page: res.page,
          limit: res.limit,
          totalPages: res.totalPages,
        ),
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadInventoryTab({int page = 1}) async {
    final token = _nextToken('inventory');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final repo = ref.read(reportsRepositoryProvider);
      final (from, to) = _resolvedDateBounds();
      final whFuture = isAppend
          ? Future<WarehouseReportData>.value(state.warehouseReport)
          : repo.fetchWarehouseReport(
              period: state.period,
              dateFrom: from,
              dateTo: to,
              cancelToken: token,
            );
      final invFuture = repo.fetchInventoryReport(
        status: state.inventoryStatus,
        warehouseId: state.inventoryWarehouseId,
        search: state.inventorySearch,
        page: page,
        limit: 20,
        cancelToken: token,
      );
      final movFuture = isAppend
          ? Future<StockMovementListPage>.value(state.movementsPage)
          : repo.fetchStockMovements(
              warehouseId: state.inventoryWarehouseId,
              fromDateIso: from,
              toDateIso: to,
              page: 1,
              limit: 12,
              cancelToken: token,
            );

      final res = await Future.wait<dynamic>(<Future<dynamic>>[
        whFuture,
        invFuture,
        movFuture,
      ]);
      final wh = res[0] as WarehouseReportData;
      final inv = res[1] as InventoryListPage;
      final mov = res[2] as StockMovementListPage;

      final mergedInv = isAppend
          ? _mergeById<VendorInventoryItem>(
              state.inventoryPage.items,
              inv.items,
              (i) => i.productId,
            )
          : inv.items;

      state = state.copyWith(
        warehouseReport: wh,
        inventoryPage: InventoryListPage(
          summary: inv.summary,
          items: mergedInv,
          total: inv.total,
          page: inv.page,
          limit: inv.limit,
          totalPages: inv.totalPages,
        ),
        movementsPage: mov,
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadCancellationsTab({int page = 1}) async {
    final token = _nextToken('cancellations');
    final isAppend = page > 1;
    state = state.copyWith(
      isTabLoading: !isAppend,
      isLoadingMore: isAppend,
      clearError: true,
    );
    try {
      final (from, to) = _resolvedDateBounds();
      final res = await ref
          .read(reportsRepositoryProvider)
          .fetchCancellationRefundReport(
            period: state.period,
            dateFrom: from,
            dateTo: to,
            type: state.cancellationType,
            refundStatus: state.cancellationRefundStatus,
            search: state.cancellationSearch,
            page: page,
            limit: 20,
            cancelToken: token,
          );
      final merged = isAppend
          ? _mergeById<CancellationRefundRow>(
              state.cancellationReport.items,
              res.items,
              (r) => r.id,
            )
          : res.items;
      state = state.copyWith(
        cancellationReport: CancellationRefundReport(
          summary: res.summary,
          items: merged,
          total: res.total,
          page: res.page,
          limit: res.limit,
          totalPages: res.totalPages,
        ),
        isTabLoading: false,
        isLoadingMore: false,
      );
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.cancelled) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      state = state.copyWith(
        isTabLoading: false,
        isLoadingMore: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadMoreActiveTab() async {
    if (state.isLoadingMore || state.isTabLoading) return;
    switch (state.activeTab) {
      case ReportDomainTab.overview:
        break;
      case ReportDomainTab.sales:
        if (state.salesReport.hasMore) {
          await loadSalesTab(page: state.salesReport.page + 1);
        }
        break;
      case ReportDomainTab.orders:
        if (state.orderPage.page < state.orderPage.totalPages) {
          await loadOrdersTab(page: state.orderPage.page + 1);
        }
        break;
      case ReportDomainTab.revenue:
        if (state.settlementsPage.page < state.settlementsPage.totalPages) {
          await loadRevenueTab(page: state.settlementsPage.page + 1);
        }
        break;
      case ReportDomainTab.products:
        if (state.productReport.page < state.productReport.totalPages) {
          await loadProductsTab(page: state.productReport.page + 1);
        }
        break;
      case ReportDomainTab.inventory:
        if (state.inventoryPage.page < state.inventoryPage.totalPages) {
          await loadInventoryTab(page: state.inventoryPage.page + 1);
        }
        break;
      case ReportDomainTab.cancellations:
        if (state.cancellationReport.page <
            state.cancellationReport.totalPages) {
          await loadCancellationsTab(
            page: state.cancellationReport.page + 1,
          );
        }
        break;
    }
  }

  Future<void> exportSalesCsv() async {
    if (state.isExporting) return;
    state = state.copyWith(isExporting: true, clearError: true);
    try {
      SalesReportData data = state.salesReport;
      if (data.dailySummary.isEmpty && data.records.isEmpty) {
        final (from, to) = _resolvedDateBounds();
        data = await ref.read(reportsRepositoryProvider).fetchSalesReport(
              period: state.period,
              dateFrom: from,
              dateTo: to,
              granularity: state.salesGranularity,
              category: state.salesCategory,
              warehouseId: state.salesWarehouseId,
              page: 1,
              limit: 100,
            );
      }
      final filename = 'buildora_sales_report_${state.period.apiValue}.csv';
      final path = await ref.read(reportsRepositoryProvider).exportSalesCsv(
            salesReport: data,
            filename: filename,
          );
      state = state.copyWith(
        isExporting: false,
        feedbackMessage: 'Exported sales CSV to $path',
      );
    } catch (e) {
      state = state.copyWith(
        isExporting: false,
        errorMessage: 'CSV export failed: $e',
      );
    }
  }

  void clearFeedback() => state = state.copyWith(clearFeedback: true);

  List<T> _mergeById<T>(
    List<T> existing,
    List<T> incoming,
    String Function(T) idOf,
  ) {
    final map = <String, T>{for (final item in existing) idOf(item): item};
    for (final item in incoming) {
      map[idOf(item)] = item;
    }
    return map.values.toList();
  }
}
