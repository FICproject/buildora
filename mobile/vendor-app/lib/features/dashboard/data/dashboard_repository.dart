import '../../../core/auth/auth_state.dart';
import '../../../core/errors/app_exception.dart';
import 'dashboard_api_service.dart';
import 'models/dashboard_models.dart';

abstract class DashboardRepository {
  Future<VendorDashboardBundle> fetchDashboard({
    required VendorSessionSummary vendor,
    required DashboardFilters filters,
  });

  Future<AnalyticsOverviewData> fetchAnalyticsOnly({
    required VendorSessionSummary vendor,
    required DashboardFilters filters,
  });

  Future<AnalyticsBucketDetailsPage> fetchBucketDetails({
    required VendorSessionSummary vendor,
    required BucketTarget target,
    int page = 1,
    int limit = 8,
  });
}

class RemoteDashboardRepository implements DashboardRepository {
  RemoteDashboardRepository(this._apiService);

  final DashboardApiService _apiService;

  void _ensureOperationalVendor(VendorSessionSummary vendor) {
    if (!vendor.accountStatus.isOperational) {
      throw AppException(
        kind: AppErrorKind.forbidden,
        statusCode: 403,
        message: vendor.accountStatus.isRestricted
            ? 'Your vendor account is ${vendor.accountStatus.displayLabel.toLowerCase()}. Access to business insights is restricted.'
            : 'Complete KYC and await Admin approval before accessing Vendor Dashboard analytics.',
      );
    }
  }

  @override
  Future<VendorDashboardBundle> fetchDashboard({
    required VendorSessionSummary vendor,
    required DashboardFilters filters,
  }) async {
    _ensureOperationalVendor(vendor);

    final analyticsFuture = _apiService.getAnalyticsOverview(filters);
    final metricsFuture = _apiService.getDashboardMetrics(
      period: filters.metricsPeriod,
    );
    final ordersFuture = _apiService.getRecentOrders(limit: 5);
    final productsFuture = _apiService.getRecentProducts(limit: 6);
    final settlementsFuture = _safeOptional(
      () => _apiService.getRecentSettlements(limit: 4),
      const <RecentSettlementItem>[],
    );
    final notifFuture = _safeOptional(
      () => _apiService.getUnreadNotificationsCount(),
      0,
    );

    final results = await Future.wait<Object>(<Future<Object>>[
      analyticsFuture,
      metricsFuture,
      ordersFuture,
      productsFuture,
      settlementsFuture,
      notifFuture,
    ]);

    final analytics = results[0] as AnalyticsOverviewData;
    final metrics = results[1] as Map<String, dynamic>;
    final orders = results[2] as List<RecentOrderSummary>;
    final products = results[3] as List<RecentProductActivityItem>;
    final settlements = results[4] as List<RecentSettlementItem>;
    final unreadCount = results[5] as int;

    final mergedKpis = DashboardKpis.fromSources(
      overviewKpis: analytics.kpisJson,
      metrics: metrics,
    );

    return VendorDashboardBundle(
      kpis: mergedKpis,
      analytics: analytics,
      recentOrders: orders,
      recentProducts: products,
      recentSettlements: settlements,
      unreadNotificationsCount: unreadCount,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<AnalyticsOverviewData> fetchAnalyticsOnly({
    required VendorSessionSummary vendor,
    required DashboardFilters filters,
  }) async {
    _ensureOperationalVendor(vendor);
    return _apiService.getAnalyticsOverview(filters);
  }

  @override
  Future<AnalyticsBucketDetailsPage> fetchBucketDetails({
    required VendorSessionSummary vendor,
    required BucketTarget target,
    int page = 1,
    int limit = 8,
  }) async {
    _ensureOperationalVendor(vendor);
    return _apiService.getBucketDetails(
      target: target,
      page: page,
      limit: limit,
    );
  }

  Future<T> _safeOptional<T>(Future<T> Function() loader, T fallback) async {
    try {
      return await loader();
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.unauthorized ||
          e.kind == AppErrorKind.forbidden) {
        rethrow;
      }
      return fallback;
    } catch (_) {
      return fallback;
    }
  }
}
