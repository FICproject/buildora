import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import 'models/dashboard_models.dart';

class DashboardApiService {
  DashboardApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<AnalyticsOverviewData> getAnalyticsOverview(DashboardFilters filters) {
    final query = <String, dynamic>{
      'ordersFilter': filters.ordersGranularity.apiValue,
      'salesFilter': filters.salesGranularity.apiValue,
      if (filters.hasCustomOrdersRange) ...<String, dynamic>{
        'ordersStartDate': filters.ordersStartDate,
        'ordersEndDate': filters.ordersEndDate,
      },
      if (filters.hasCustomSalesRange) ...<String, dynamic>{
        'salesStartDate': filters.salesStartDate,
        'salesEndDate': filters.salesEndDate,
      },
    };

    return _apiClient.get<AnalyticsOverviewData>(
      ApiEndpoints.analyticsOverview,
      queryParameters: query,
      parser: (dynamic data) => AnalyticsOverviewData.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<Map<String, dynamic>> getDashboardMetrics({String period = 'all'}) {
    return _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.dashboardMetrics,
      queryParameters: <String, dynamic>{'period': period},
      parser: (dynamic data) => Map<String, dynamic>.from(data as Map),
    );
  }

  Future<AnalyticsBucketDetailsPage> getBucketDetails({
    required BucketTarget target,
    int page = 1,
    int limit = 8,
  }) {
    return _apiClient.get<AnalyticsBucketDetailsPage>(
      ApiEndpoints.analyticsBucketDetails,
      queryParameters: <String, dynamic>{
        'startIso': target.startIso,
        'endIso': target.endIso,
        'metric': target.metric,
        'page': page,
        'limit': limit,
      },
      parser: (dynamic data) => AnalyticsBucketDetailsPage.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<List<RecentOrderSummary>> getRecentOrders({int limit = 5}) {
    return _apiClient.get<List<RecentOrderSummary>>(
      ApiEndpoints.vendorOrders,
      queryParameters: <String, dynamic>{'page': 1, 'limit': limit},
      parser: (dynamic data) {
        if (data is List) {
          return data
              .whereType<Map>()
              .map(
                (m) =>
                    RecentOrderSummary.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false);
        }
        return const <RecentOrderSummary>[];
      },
    );
  }

  Future<List<RecentProductActivityItem>> getRecentProducts({int limit = 6}) {
    return _apiClient.get<List<RecentProductActivityItem>>(
      ApiEndpoints.vendorProducts,
      queryParameters: <String, dynamic>{'page': 1, 'limit': limit},
      parser: (dynamic data) {
        if (data is List) {
          return data
              .whereType<Map>()
              .map(
                (m) => RecentProductActivityItem.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList(growable: false);
        }
        return const <RecentProductActivityItem>[];
      },
    );
  }

  Future<List<RecentSettlementItem>> getRecentSettlements({int limit = 4}) {
    return _apiClient.get<List<RecentSettlementItem>>(
      ApiEndpoints.vendorSettlements,
      parser: (dynamic data) {
        if (data is List) {
          return data
              .take(limit)
              .whereType<Map>()
              .map(
                (m) => RecentSettlementItem.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList(growable: false);
        }
        return const <RecentSettlementItem>[];
      },
    );
  }

  Future<int> getUnreadNotificationsCount() async {
    return _apiClient.get<int>(
      ApiEndpoints.vendorNotifications,
      parser: (dynamic data) {
        if (data is List) {
          return data.whereType<Map>().where((m) => m['read'] != true).length;
        }
        return 0;
      },
    );
  }
}
