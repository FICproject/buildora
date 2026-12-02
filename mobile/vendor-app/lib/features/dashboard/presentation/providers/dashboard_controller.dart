import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/dashboard_api_service.dart';
import '../../data/dashboard_repository.dart';
import '../../data/models/dashboard_models.dart';

final dashboardApiServiceProvider = Provider<DashboardApiService>((ref) {
  return DashboardApiService(ref.watch(apiClientProvider));
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return RemoteDashboardRepository(ref.watch(dashboardApiServiceProvider));
});

class DashboardState extends Equatable {
  const DashboardState({
    this.bundle,
    this.filters = const DashboardFilters(),
    this.isLoading = false,
    this.isRefreshing = false,
    this.isFilteringAnalytics = false,
    this.errorMessage,
    this.errorKind,
    this.activeDrilldown,
    this.isDrilldownLoading = false,
    this.drilldownPage,
    this.drilldownError,
  });

  final VendorDashboardBundle? bundle;
  final DashboardFilters filters;
  final bool isLoading;
  final bool isRefreshing;
  final bool isFilteringAnalytics;
  final String? errorMessage;
  final AppErrorKind? errorKind;

  final BucketTarget? activeDrilldown;
  final bool isDrilldownLoading;
  final AnalyticsBucketDetailsPage? drilldownPage;
  final String? drilldownError;

  bool get hasData => bundle != null;

  DashboardState copyWith({
    VendorDashboardBundle? bundle,
    DashboardFilters? filters,
    bool? isLoading,
    bool? isRefreshing,
    bool? isFilteringAnalytics,
    String? errorMessage,
    bool clearError = false,
    AppErrorKind? errorKind,
    BucketTarget? activeDrilldown,
    bool clearDrilldown = false,
    bool? isDrilldownLoading,
    AnalyticsBucketDetailsPage? drilldownPage,
    bool clearDrilldownPage = false,
    String? drilldownError,
    bool clearDrilldownError = false,
  }) {
    return DashboardState(
      bundle: bundle ?? this.bundle,
      filters: filters ?? this.filters,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isFilteringAnalytics: isFilteringAnalytics ?? this.isFilteringAnalytics,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      activeDrilldown:
          clearDrilldown ? null : (activeDrilldown ?? this.activeDrilldown),
      isDrilldownLoading: isDrilldownLoading ?? this.isDrilldownLoading,
      drilldownPage:
          clearDrilldownPage ? null : (drilldownPage ?? this.drilldownPage),
      drilldownError:
          clearDrilldownError ? null : (drilldownError ?? this.drilldownError),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        bundle,
        filters,
        isLoading,
        isRefreshing,
        isFilteringAnalytics,
        errorMessage,
        errorKind,
        activeDrilldown,
        isDrilldownLoading,
        drilldownPage,
        drilldownError,
      ];
}

class DashboardController extends Notifier<DashboardState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;
  Future<void>? _inFlightFetch;
  int _analyticsRequestCounter = 0;

  @override
  DashboardState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      _attachRealtimeListener();
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketSub = null;
        _socketAttached = false;
      });
    }
    return const DashboardState();
  }

  void _attachRealtimeListener() {
    try {
      final socket = ref.read(socketServiceProvider);
      _socketSub = socket.events.listen((SocketEventEnvelope event) {
        final name = event.eventName;
        if (name.startsWith('order.') ||
            name.startsWith('product.') ||
            name == SocketEvents.inventoryUpdated ||
            name == SocketEvents.settlementStatusUpdated ||
            name == SocketEvents.notificationCreated ||
            name.startsWith('vendor.application.')) {
          refresh();
        }
      });
    } catch (_) {
      // Safe no-op when SocketService mock in unit tests has no events stub.
    }
  }

  Future<void> loadInitial() async {
    if (state.hasData || _inFlightFetch != null) {
      return _inFlightFetch ?? Future<void>.value();
    }
    state = state.copyWith(isLoading: true, clearError: true);
    return _executeFullFetch();
  }

  Future<void> refresh() async {
    if (_inFlightFetch != null) {
      return _inFlightFetch!;
    }
    state = state.copyWith(
      isRefreshing: true,
      isLoading: !state.hasData,
      clearError: true,
    );
    return _executeFullFetch();
  }

  Future<void> _executeFullFetch() async {
    final future = _doFullFetch();
    _inFlightFetch = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightFetch, future)) {
        _inFlightFetch = null;
      }
    }
  }

  Future<void> _doFullFetch() async {
    final vendor = ref.read(authSessionProvider).vendor;
    if (vendor == null) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Please sign in to access Vendor Dashboard.',
        errorKind: AppErrorKind.unauthorized,
      );
      return;
    }

    try {
      final repo = ref.read(dashboardRepositoryProvider);
      final bundle = await repo.fetchDashboard(
        vendor: vendor,
        filters: state.filters,
      );
      state = state.copyWith(
        bundle: bundle,
        isLoading: false,
        isRefreshing: false,
        clearError: true,
      );
    } on AppException catch (error) {
      if (error.kind == AppErrorKind.forbidden) {
        unawaited(
            ref.read(authSessionProvider.notifier).refreshVendorProfile());
      }
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: error.message,
        errorKind: error.kind,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Unable to load dashboard analytics. Pull down to retry.',
        errorKind: AppErrorKind.unknown,
      );
    }
  }

  Future<void> updateMetricsPeriod(String period) async {
    if (state.filters.metricsPeriod == period) return;
    state = state.copyWith(
      filters: state.filters.copyWith(metricsPeriod: period),
    );
    await refresh();
  }

  Future<void> updateOrdersFilter({
    AnalyticsGranularity? granularity,
    String? startDate,
    String? endDate,
  }) async {
    final nextFilters = state.filters.copyWith(
      ordersGranularity: granularity,
      ordersStartDate: startDate,
      ordersEndDate: endDate,
    );
    await _reloadAnalyticsWithFilters(nextFilters);
  }

  Future<void> updateSalesFilter({
    AnalyticsGranularity? granularity,
    String? startDate,
    String? endDate,
  }) async {
    final nextFilters = state.filters.copyWith(
      salesGranularity: granularity,
      salesStartDate: startDate,
      salesEndDate: endDate,
    );
    await _reloadAnalyticsWithFilters(nextFilters);
  }

  Future<void> _reloadAnalyticsWithFilters(DashboardFilters nextFilters) async {
    final vendor = ref.read(authSessionProvider).vendor;
    if (vendor == null) return;

    final reqSeq = ++_analyticsRequestCounter;
    state = state.copyWith(
      filters: nextFilters,
      isFilteringAnalytics: true,
      clearError: true,
    );

    try {
      final repo = ref.read(dashboardRepositoryProvider);
      final analytics = await repo.fetchAnalyticsOnly(
        vendor: vendor,
        filters: nextFilters,
      );
      if (reqSeq != _analyticsRequestCounter) return;

      final current = state.bundle;
      if (current == null) {
        await refresh();
        return;
      }

      final updatedBundle = VendorDashboardBundle(
        kpis: DashboardKpis.fromSources(
          overviewKpis: analytics.kpisJson,
          metrics: <String, dynamic>{
            'totalProducts': current.kpis.totalProducts,
            'activeProducts': current.kpis.activeProducts,
            'pendingApprovalProducts': current.kpis.pendingApprovalProducts,
            'rejectedProducts': current.kpis.rejectedProducts,
            'totalOrders': analytics.ordersOverview.totalOrders,
            'newOrders': current.kpis.newOrders,
            'processingOrders': current.kpis.processingOrders,
            'dispatchedOrders': current.kpis.dispatchedOrders,
            'deliveredOrders': current.kpis.deliveredOrders,
            'cancelledOrders': current.kpis.cancelledOrders,
            'grossRevenue': analytics.salesOverview.totalRevenue,
            'netEarnings': current.kpis.netEarnings,
            'pendingSettlement': current.kpis.pendingSettlement,
            'completedPayouts': current.kpis.completedPayouts,
            'lowStockCount': current.kpis.lowStockCount,
            'outOfStockCount': current.kpis.outOfStockCount,
          },
        ),
        analytics: analytics,
        recentOrders: current.recentOrders,
        recentProducts: current.recentProducts,
        recentSettlements: current.recentSettlements,
        unreadNotificationsCount: current.unreadNotificationsCount,
        fetchedAt: DateTime.now(),
      );

      state = state.copyWith(
        bundle: updatedBundle,
        isFilteringAnalytics: false,
      );
    } on AppException catch (error) {
      if (reqSeq != _analyticsRequestCounter) return;
      state = state.copyWith(
        isFilteringAnalytics: false,
        errorMessage: error.message,
        errorKind: error.kind,
      );
    } catch (_) {
      if (reqSeq != _analyticsRequestCounter) return;
      state = state.copyWith(
        isFilteringAnalytics: false,
        errorMessage: 'Unable to apply analytics filter.',
        errorKind: AppErrorKind.unknown,
      );
    }
  }

  Future<void> openDrilldown(BucketTarget target) async {
    state = state.copyWith(
      activeDrilldown: target,
      isDrilldownLoading: true,
      clearDrilldownPage: true,
      clearDrilldownError: true,
    );
    await loadDrilldownPage(1);
  }

  Future<void> loadDrilldownPage(int page) async {
    final target = state.activeDrilldown;
    final vendor = ref.read(authSessionProvider).vendor;
    if (target == null || vendor == null) return;

    state = state.copyWith(
      isDrilldownLoading: true,
      clearDrilldownError: true,
    );

    try {
      final result =
          await ref.read(dashboardRepositoryProvider).fetchBucketDetails(
                vendor: vendor,
                target: target,
                page: page,
                limit: 8,
              );
      state = state.copyWith(
        isDrilldownLoading: false,
        drilldownPage: result,
      );
    } on AppException catch (error) {
      state = state.copyWith(
        isDrilldownLoading: false,
        drilldownError: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isDrilldownLoading: false,
        drilldownError: 'Unable to load bucket orders.',
      );
    }
  }

  void closeDrilldown() {
    state = state.copyWith(
      clearDrilldown: true,
      clearDrilldownPage: true,
      clearDrilldownError: true,
    );
  }
}

final dashboardControllerProvider =
    NotifierProvider<DashboardController, DashboardState>(
  DashboardController.new,
);
