import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import '../../earnings/data/models/earnings_models.dart';
import '../../inventory/data/models/inventory_models.dart';
import '../../orders/data/models/order_models.dart';
import 'models/reports_models.dart';

/// Backend REST API transport for BUILDORA Phase 12 Reports & Analytics.
class ReportsApiService {
  ReportsApiService(this._apiClient);

  final ApiClient _apiClient;

  Map<String, dynamic> _periodQuery({
    required ReportPeriodPreset period,
    String? dateFrom,
    String? dateTo,
  }) =>
      <String, dynamic>{
        'period': period.apiValue,
        if (dateFrom != null && dateFrom.trim().isNotEmpty)
          'dateFrom': dateFrom.trim(),
        if (dateTo != null && dateTo.trim().isNotEmpty) 'dateTo': dateTo.trim(),
      };

  Future<AnalyticsOverviewReport> fetchOverviewReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.reportsOverview,
        queryParameters: _periodQuery(
          period: period,
          dateFrom: dateFrom,
          dateTo: dateTo,
        ),
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return AnalyticsOverviewReport.fromJson(Map<String, dynamic>.from(raw));
      }
      return const AnalyticsOverviewReport();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<SalesReportData> fetchSalesReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    ReportSalesGranularity granularity = ReportSalesGranularity.daily,
    String? category,
    String? warehouseId,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.reportsSales,
        queryParameters: <String, dynamic>{
          ..._periodQuery(period: period, dateFrom: dateFrom, dateTo: dateTo),
          'granularity': granularity.apiValue,
          if (category != null &&
              category.trim().isNotEmpty &&
              category.trim().toUpperCase() != 'ALL')
            'category': category.trim(),
          if (warehouseId != null &&
              warehouseId.trim().isNotEmpty &&
              warehouseId.trim().toUpperCase() != 'ALL')
            'warehouseId': warehouseId.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return SalesReportData.fromJson(Map<String, dynamic>.from(raw));
      }
      return const SalesReportData();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderListPage> fetchOrderReport({
    OrderStatusBucket status = OrderStatusBucket.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorOrders,
        queryParameters: <String, dynamic>{
          if (status != OrderStatusBucket.all) 'status': status.apiValue,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        final rawList = raw['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map((e) => VendorOrderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final countsMap = raw['periodSummaryCounts'] is Map
            ? Map<String, dynamic>.from(raw['periodSummaryCounts'] as Map)
            : (raw['summaryCounts'] is Map
                ? Map<String, dynamic>.from(raw['summaryCounts'] as Map)
                : null);
        return OrderListPage(
          summaryCounts: countsMap != null
              ? OrderSummaryCounts.fromJson(countsMap)
              : OrderSummaryCounts(totalOrders: items.length),
          items: items,
          total: (raw['total'] as num?)?.toInt() ?? items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const OrderListPage(
        summaryCounts: OrderSummaryCounts(),
        items: <VendorOrderModel>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<FinancialSummaryModel> fetchFinancialSummary({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  }) async {
    try {
      final finPeriod = period == ReportPeriodPreset.all ? 'all' : 'custom';
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorSettlementsSummary,
        queryParameters: <String, dynamic>{
          if (finPeriod != 'all') 'period': finPeriod,
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return FinancialSummaryModel.fromJson(Map<String, dynamic>.from(raw));
      }
      return const FinancialSummaryModel();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorSettlements,
        queryParameters: <String, dynamic>{
          if (status != SettlementStatusFilter.all) 'status': status.apiValue,
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        final list = (raw['data'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (e) =>
                  VendorSettlementModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return SettlementListPage(
          items: list,
          total: (raw['total'] as num?)?.toInt() ?? list.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const SettlementListPage(
          items: <VendorSettlementModel>[], total: 0);
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<ProductPerformanceReport> fetchProductPerformance({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    String? category,
    String? status,
    String? search,
    String sort = 'sales',
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.reportsProducts,
        queryParameters: <String, dynamic>{
          ..._periodQuery(period: period, dateFrom: dateFrom, dateTo: dateTo),
          if (category != null &&
              category.trim().isNotEmpty &&
              category.trim().toUpperCase() != 'ALL')
            'category': category.trim(),
          if (status != null &&
              status.trim().isNotEmpty &&
              status.trim().toUpperCase() != 'ALL')
            'status': status.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'sort': sort,
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return ProductPerformanceReport.fromJson(
            Map<String, dynamic>.from(raw));
      }
      return const ProductPerformanceReport();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<InventoryListPage> fetchInventoryReport({
    StockHealthStatus status = StockHealthStatus.all,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorInventory,
        queryParameters: <String, dynamic>{
          if (status != StockHealthStatus.all) 'status': status.apiValue,
          if (warehouseId != null &&
              warehouseId.trim().isNotEmpty &&
              warehouseId.trim().toUpperCase() != 'ALL')
            'warehouseId': warehouseId.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        final rawList = raw['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map(
              (e) => VendorInventoryItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        final summary = raw['summary'] is Map
            ? InventorySummary.fromJson(
                Map<String, dynamic>.from(raw['summary'] as Map),
              )
            : InventorySummary.fromItems(items);
        return InventoryListPage(
          summary: summary,
          items: items,
          total: (raw['total'] as num?)?.toInt() ?? items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const InventoryListPage(
        summary: InventorySummary(),
        items: <VendorInventoryItem>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<StockMovementListPage> fetchStockMovements({
    String? warehouseId,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 15,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorInventoryMovements,
        queryParameters: <String, dynamic>{
          if (warehouseId != null &&
              warehouseId.trim().isNotEmpty &&
              warehouseId.trim().toUpperCase() != 'ALL')
            'warehouseId': warehouseId.trim(),
          if (fromDateIso != null && fromDateIso.trim().isNotEmpty)
            'from': fromDateIso.trim(),
          if (toDateIso != null && toDateIso.trim().isNotEmpty)
            'to': toDateIso.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        final list = (raw['data'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (e) => StockMovementRecord.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return StockMovementListPage(
          items: list,
          total: (raw['total'] as num?)?.toInt() ?? list.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const StockMovementListPage(
        items: <StockMovementRecord>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<WarehouseReportData> fetchWarehouseReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.reportsWarehouses,
        queryParameters: <String, dynamic>{
          ..._periodQuery(period: period, dateFrom: dateFrom, dateTo: dateTo),
          if (status != null &&
              status.trim().isNotEmpty &&
              status.trim().toUpperCase() != 'ALL')
            'status': status.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return WarehouseReportData.fromJson(Map<String, dynamic>.from(raw));
      }
      return const WarehouseReportData();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<CancellationRefundReport> fetchCancellationRefundReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    String? type,
    String? refundStatus,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.reportsCancellationsRefunds,
        queryParameters: <String, dynamic>{
          ..._periodQuery(period: period, dateFrom: dateFrom, dateTo: dateTo),
          if (type != null &&
              type.trim().isNotEmpty &&
              type.trim().toUpperCase() != 'ALL')
            'type': type.trim(),
          if (refundStatus != null &&
              refundStatus.trim().isNotEmpty &&
              refundStatus.trim().toUpperCase() != 'ALL')
            'refundStatus': refundStatus.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
        cancelToken: cancelToken,
      );
      final raw = response.data;
      if (raw is Map) {
        return CancellationRefundReport.fromJson(
          Map<String, dynamic>.from(raw),
        );
      }
      return const CancellationRefundReport();
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }
}
