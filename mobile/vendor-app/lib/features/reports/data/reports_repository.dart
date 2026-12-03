import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../earnings/data/models/earnings_models.dart';
import '../../inventory/data/models/inventory_models.dart';
import '../../orders/data/models/order_models.dart';
import 'models/reports_models.dart';
import 'reports_api_service.dart';

abstract class ReportsRepository {
  Future<AnalyticsOverviewReport> fetchOverviewReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  });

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
  });

  Future<OrderListPage> fetchOrderReport({
    OrderStatusBucket status = OrderStatusBucket.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

  Future<FinancialSummaryModel> fetchFinancialSummary({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  });

  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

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
  });

  Future<InventoryListPage> fetchInventoryReport({
    StockHealthStatus status = StockHealthStatus.all,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

  Future<StockMovementListPage> fetchStockMovements({
    String? warehouseId,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 15,
    CancelToken? cancelToken,
  });

  Future<WarehouseReportData> fetchWarehouseReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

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
  });

  Future<String> exportSalesCsv({
    required SalesReportData salesReport,
    required String filename,
  });
}

class RemoteReportsRepository implements ReportsRepository {
  RemoteReportsRepository(this._apiService);

  final ReportsApiService _apiService;

  @override
  Future<AnalyticsOverviewReport> fetchOverviewReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchOverviewReport(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        cancelToken: cancelToken,
      );

  @override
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
  }) =>
      _apiService.fetchSalesReport(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        granularity: granularity,
        category: category,
        warehouseId: warehouseId,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<OrderListPage> fetchOrderReport({
    OrderStatusBucket status = OrderStatusBucket.all,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchOrderReport(
        status: status,
        search: search,
        dateFrom: dateFrom,
        dateTo: dateTo,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<FinancialSummaryModel> fetchFinancialSummary({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchFinancialSummary(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        cancelToken: cancelToken,
      );

  @override
  Future<SettlementListPage> fetchSettlements({
    SettlementStatusFilter status = SettlementStatusFilter.all,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchSettlements(
        status: status,
        dateFrom: dateFrom,
        dateTo: dateTo,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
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
  }) =>
      _apiService.fetchProductPerformance(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        category: category,
        status: status,
        search: search,
        sort: sort,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<InventoryListPage> fetchInventoryReport({
    StockHealthStatus status = StockHealthStatus.all,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchInventoryReport(
        status: status,
        warehouseId: warehouseId,
        search: search,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<StockMovementListPage> fetchStockMovements({
    String? warehouseId,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 15,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchStockMovements(
        warehouseId: warehouseId,
        fromDateIso: fromDateIso,
        toDateIso: toDateIso,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<WarehouseReportData> fetchWarehouseReport({
    ReportPeriodPreset period = ReportPeriodPreset.all,
    String? dateFrom,
    String? dateTo,
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchWarehouseReport(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        status: status,
        search: search,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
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
  }) =>
      _apiService.fetchCancellationRefundReport(
        period: period,
        dateFrom: dateFrom,
        dateTo: dateTo,
        type: type,
        refundStatus: refundStatus,
        search: search,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<String> exportSalesCsv({
    required SalesReportData salesReport,
    required String filename,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsString(salesReport.toCsvString());
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'text/csv')],
        subject: 'BUILDORA Sales Report ($safeName)',
      ),
    );
    return file.path;
  }
}
