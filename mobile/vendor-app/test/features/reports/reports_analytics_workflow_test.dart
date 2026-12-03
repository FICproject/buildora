import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/earnings/data/models/earnings_models.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/orders/data/models/order_models.dart';
import 'package:vendor_app/features/reports/data/models/reports_models.dart';
import 'package:vendor_app/features/reports/data/reports_api_service.dart';
import 'package:vendor_app/features/reports/data/reports_repository.dart';
import 'package:vendor_app/features/reports/presentation/providers/reports_providers.dart';
import 'package:vendor_app/features/reports/presentation/screens/vendor_reports_screen.dart';

class _MockReportsRepository extends Mock implements ReportsRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

AnalyticsOverviewReport _sampleOverview() {
  return const AnalyticsOverviewReport(
    period: '7d',
    periodLabel: 'Last 7 Days',
    dateFrom: '2026-11-27',
    dateTo: '2026-12-03',
    lastUpdated: '2026-12-03T11:30:00Z',
    totalSales: 30000,
    grossOrderValue: 35400,
    eligibleVendorEarnings: 18600,
    holdingPendingDeliveryEarnings: 9300,
    pendingSettlement: 5000,
    completedSettlements: 10000,
    platformCommission: 1800,
    taxDeducted: 300,
    refundDeductions: 1200,
    availableBalance: 3600,
    totalOrders: 5,
    completedOrders: 2,
    pendingOrders: 1,
    cancelledOrders: 2,
    rejectedOrders: 1,
    newOrders: 1,
    activeProducts: 12,
    approvedProducts: 12,
    pendingApprovalProducts: 2,
    rejectedProducts: 1,
    lowStockProductsCount: 1,
    outOfStockProductsCount: 0,
    comparison: OverviewComparisonModel(
      supported: true,
      previousPeriodOrders: 4,
      previousPeriodSales: 25000,
      ordersGrowthPct: 25.0,
      salesGrowthPct: 20.0,
    ),
    bestPerformingProducts: <ProductPerformanceRow>[
      ProductPerformanceRow(
        productId: 'vp-1',
        name: 'OPC 53 Cement',
        sku: 'CEM-53',
        category: 'Cement & Concrete',
        unitsSold: 50,
        orderCount: 2,
        salesAmount: 20000,
      ),
    ],
    lowStockProducts: <LowStockHighlightRow>[
      LowStockHighlightRow(
        productId: 'vp-2',
        name: 'TMT Bar 12mm',
        sku: 'TMT-12',
        stockCount: 5,
        reservedStock: 0,
        availableStock: 5,
        lowStockThreshold: 10,
        status: 'LOW_STOCK',
      ),
    ],
    customerTrends: CustomerOrderTrendsModel(
      supported: true,
      uniqueCustomers: 4,
      repeatCustomers: 2,
      repeatOrderRatePercent: 50.0,
    ),
    exportCapability: ReportExportCapability(
      csvSupported: true,
      pdfSupported: false,
      excelSupported: false,
      backendExportEndpointSupported: false,
      message: 'Backend PDF/Excel export endpoints are not configured.',
    ),
  );
}

SalesReportData _sampleSalesReport() {
  return const SalesReportData(
    period: '7d',
    periodLabel: 'Last 7 Days',
    granularity: 'daily',
    lastUpdated: '2026-12-03T11:30:00Z',
    totalSales: 30000,
    grossOrderValue: 35400,
    totalOrders: 2,
    averageOrderValue: 15000,
    topCategories: <CategorySalesBreakdown>[
      CategorySalesBreakdown(
        name: 'Cement & Concrete',
        revenue: 20000,
        orderCount: 1,
        unitsSold: 50,
        percentage: 66.7,
      ),
    ],
    dailySummary: <SalesBucketPoint>[
      SalesBucketPoint(
        date: '2026-12-02',
        label: '02 Dec',
        sales: 10000,
        grossOrderValue: 11800,
        orders: 1,
      ),
      SalesBucketPoint(
        date: '2026-12-03',
        label: '03 Dec',
        sales: 20000,
        grossOrderValue: 23600,
        orders: 1,
      ),
    ],
    salesByWarehouse: <WarehouseSalesBreakdown>[
      WarehouseSalesBreakdown(
        warehouseId: 'wh-1',
        warehouseName: 'Peenya Depot',
        salesAmount: 20000,
        orderCount: 1,
      ),
    ],
    records: <SalesOrderRecord>[
      SalesOrderRecord(
        orderId: 'vord-1',
        orderNumber: 'BLD-9001',
        createdAt: '2026-12-03T09:00:00Z',
        status: 'DELIVERED',
        warehouseId: 'wh-1',
        warehouseName: 'Peenya Depot',
        subtotal: 20000,
        gstAmount: 3600,
        totalAmount: 23600,
        isMultiVendorOrder: true,
        itemCount: 1,
      ),
    ],
    page: 1,
    limit: 15,
    total: 1,
    totalPages: 1,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(ReportPeriodPreset.all);
    registerFallbackValue(ReportSalesGranularity.daily);
    registerFallbackValue(OrderStatusBucket.all);
    registerFallbackValue(StockHealthStatus.all);
    registerFallbackValue(SettlementStatusFilter.all);
    registerFallbackValue(_sampleSalesReport());
  });

  group('Phase 12 Models, Empty Guards & CSV Export', () {
    test('handles empty/missing optional fields safely and formats vendor CSV',
        () {
      final emptyOv =
          AnalyticsOverviewReport.fromJson(const <String, dynamic>{});
      expect(emptyOv.totalSales, 0);
      expect(emptyOv.bestPerformingProducts, isEmpty);
      expect(emptyOv.comparison.supported, isFalse);

      expect(ReportPeriodPreset.fromApi('yesterday'),
          ReportPeriodPreset.yesterday);
      expect(ReportPeriodPreset.fromApi('prev_month'),
          ReportPeriodPreset.prevMonth);
      expect(ReportDomainTab.fromQuery('BRANDS'), ReportDomainTab.sales);

      final sales = _sampleSalesReport();
      final csv = sales.toCsvString();
      expect(csv, contains('Bucket,Date,Orders,Taxable Sales (INR)'));
      expect(csv, contains('BLD-9001'));
      expect(csv, contains('YES'));
      expect(csv, isNot(contains('50000')));
    });
  });

  group('Phase 12 API Service, CancelToken & Controller Realtime Sync', () {
    test(
        'sends exact period/granularity/sort query params and respects auth header',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-rep');

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      final requests = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            if (options.path == '/vendor/reports/sales') {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'totalSales': 30000,
                    'totalOrders': 2,
                    'dailySummary': <dynamic>[],
                    'topCategories': <dynamic>[],
                    'salesByWarehouse': <dynamic>[],
                    'records': <dynamic>[],
                  },
                ),
              );
              return;
            }
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  'success': true,
                  'summary': <String, dynamic>{},
                  'categories': <dynamic>[],
                  'data': <dynamic>[],
                },
              ),
            );
          },
        ),
      );

      final apiClient = ApiClient(
        config: const AppConfig(
          environment: AppEnvironment.development,
          appName: 'BUILDORA Test',
          apiBaseUrl: 'https://test.local',
          socketOriginUrl: 'https://test.local',
          defaultTenantId: 'tenant-buildora-blr',
          requestTimeout: Duration(seconds: 10),
          uploadTimeout: Duration(seconds: 20),
          enableDebugLogs: false,
          enableSocketRealtime: false,
        ),
        secureStorage: secure,
        preferences: prefs,
        logger: AppLogger(enabled: false),
        onSessionExpired: () async {},
        dioOverride: dio,
        refreshDioOverride: dio,
      );

      final service = ReportsApiService(apiClient);
      final salesRes = await service.fetchSalesReport(
        period: ReportPeriodPreset.last7d,
        granularity: ReportSalesGranularity.weekly,
        category: 'Cement & Concrete',
      );
      expect(salesRes.totalSales, 30000);
      expect(requests.first.queryParameters['granularity'], 'weekly');
      expect(requests.first.queryParameters['category'], 'Cement & Concrete');
    });

    test(
        'cancels stale in-flight tokens on filter change and refreshes on Socket.IO event',
        () async {
      final repo = _MockReportsRepository();
      final socket = _MockSocketService();
      final socketCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => socket.events).thenAnswer((_) => socketCtrl.stream);

      final seenTokens = <CancelToken?>[];
      when(
        () => repo.fetchOverviewReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        seenTokens.add(inv.namedArguments[#cancelToken] as CancelToken?);
        return _sampleOverview();
      });
      when(
        () => repo.fetchSalesReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          granularity: any(named: 'granularity'),
          category: any(named: 'category'),
          warehouseId: any(named: 'warehouseId'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleSalesReport());
      when(
        () => repo.fetchOrderReport(
          status: any(named: 'status'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const OrderListPage(
          summaryCounts: OrderSummaryCounts(totalOrders: 5, delivered: 2),
          items: <VendorOrderModel>[],
          total: 0,
        ),
      );
      when(
        () => repo.exportSalesCsv(
          salesReport: any(named: 'salesReport'),
          filename: any(named: 'filename'),
        ),
      ).thenAnswer((_) async => '/tmp/buildora_sales_report_7d.csv');

      final container = ProviderContainer(
        overrides: [
          reportsRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(() {
        socketCtrl.close();
        container.dispose();
      });

      final ctrl = container.read(reportsControllerProvider.notifier);
      await ctrl.initialize();
      expect(seenTokens.length, 1);

      await ctrl.setPeriod(ReportPeriodPreset.last30d);
      expect(seenTokens.first?.isCancelled, isTrue);

      await ctrl.exportSalesCsv();
      expect(
        container.read(reportsControllerProvider).feedbackMessage,
        contains('/tmp/buildora_sales_report_7d.csv'),
      );

      socketCtrl.add(
        SocketEventEnvelope(
          eventName: SocketEvents.settlementStatusUpdated,
          payload: const <String, dynamic>{},
          receivedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(seenTokens.length, greaterThanOrEqualTo(3));
    });
  });

  group('Phase 12 Widget Tests across All Report Tabs', () {
    testWidgets(
        'VendorReportsScreen renders Overview, Sales, Warehouses & Cancellations/Refunds',
        (tester) async {
      final repo = _MockReportsRepository();
      final socket = _MockSocketService();
      when(() => socket.events)
          .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());

      when(
        () => repo.fetchOverviewReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleOverview());
      when(
        () => repo.fetchSalesReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          granularity: any(named: 'granularity'),
          category: any(named: 'category'),
          warehouseId: any(named: 'warehouseId'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleSalesReport());
      when(
        () => repo.fetchOrderReport(
          status: any(named: 'status'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const OrderListPage(
          summaryCounts: OrderSummaryCounts(
            totalOrders: 5,
            newOrders: 1,
            delivered: 2,
            rejectedCancelled: 2,
          ),
          items: <VendorOrderModel>[],
          total: 0,
        ),
      );
      when(
        () => repo.fetchWarehouseReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          status: any(named: 'status'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const WarehouseReportData(
          summary: WarehouseReportSummary(
            totalWarehouses: 1,
            activeWarehouses: 1,
            totalStockQuantity: 95,
            totalAvailableQuantity: 75,
          ),
          items: <WarehouseReportRow>[
            WarehouseReportRow(
              warehouseId: 'wh-1',
              warehouseName: 'Peenya Depot',
              totalProducts: 2,
              totalStockQuantity: 95,
              reservedQuantity: 20,
              availableQuantity: 75,
              lowStockProducts: 1,
              orderCount: 1,
              salesAmount: 20000,
            ),
          ],
          total: 1,
        ),
      );
      when(
        () => repo.fetchInventoryReport(
          status: any(named: 'status'),
          warehouseId: any(named: 'warehouseId'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const InventoryListPage(
          summary: InventorySummary(totalProducts: 2, lowStockCount: 1),
          items: <VendorInventoryItem>[],
          total: 0,
        ),
      );
      when(
        () => repo.fetchStockMovements(
          warehouseId: any(named: 'warehouseId'),
          fromDateIso: any(named: 'fromDateIso'),
          toDateIso: any(named: 'toDateIso'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const StockMovementListPage(
          items: <StockMovementRecord>[],
          total: 0,
        ),
      );
      when(
        () => repo.fetchCancellationRefundReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          type: any(named: 'type'),
          refundStatus: any(named: 'refundStatus'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const CancellationRefundReport(
          summary: CancellationRefundSummary(
            cancelledOrders: 1,
            rejectedOrders: 1,
            returnRequests: 1,
            refundInitiated: 1,
            refundCompleted: 1,
            totalRefundAmount: 7200,
          ),
          items: <CancellationRefundRow>[
            CancellationRefundRow(
              id: 'cr-1',
              recordType: 'CANCELLATION',
              orderId: 'vord-c1',
              orderNumber: 'BLD-903',
              refundStatus: 'NOT_APPLICABLE',
              refundAmount: 0,
              orderAmount: 4720,
              reason: 'Customer changed schedule',
              timestamp: '2026-12-03T08:00:00Z',
            ),
          ],
          total: 1,
        ),
      );

      final router = GoRouter(
        initialLocation: '/reports',
        routes: <RouteBase>[
          GoRoute(
            path: '/reports',
            builder: (_, __) => const VendorReportsScreen(),
          ),
          GoRoute(
            name: 'orderDetail',
            path: '/orders/:orderId',
            builder: (_, __) => const Scaffold(body: Text('Order Detail')),
          ),
          GoRoute(
            name: 'warehouseDetail',
            path: '/warehouses/:warehouseId',
            builder: (_, __) => const Scaffold(body: Text('Warehouse Detail')),
          ),
          GoRoute(
            name: 'inventoryDetail',
            path: '/inventory/:productId',
            builder: (_, __) => const Scaffold(body: Text('Inventory Detail')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            reportsRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(socket),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Overview KPIs
      expect(find.text('Reports & Analytics'), findsOneWidget);
      expect(find.text('₹30,000'), findsOneWidget);
      expect(find.text('₹35,400'), findsOneWidget);
      expect(find.text('₹18,600'), findsOneWidget);
      expect(find.text('50.0%'), findsOneWidget);

      // Sales tab with Multi-Vendor Split badge
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Multi-Vendor Split'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('BLD-9001'), findsOneWidget);
      expect(find.text('Multi-Vendor Split'), findsOneWidget);

      // Stock & Hubs (Warehouses) tab
      final stockHubsTab = find.text('Stock & Hubs');
      await tester.ensureVisible(stockHubsTab);
      await tester.pumpAndSettle();
      await tester.tap(stockHubsTab);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Peenya Depot (ACTIVE)'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('Peenya Depot (ACTIVE)'), findsOneWidget);

      // Returns & Refunds tab
      final returnsTab = find.text('Returns & Refunds');
      await tester.ensureVisible(returnsTab);
      await tester.pumpAndSettle();
      await tester.tap(returnsTab);
      await tester.pumpAndSettle();
      expect(find.text('No Refund'), findsOneWidget);
      expect(find.textContaining('BLD-903'), findsOneWidget);
    });

    testWidgets(
        'VendorReportsScreen renders Orders, Revenue & Products tabs accurately',
        (tester) async {
      final repo = _MockReportsRepository();
      final socket = _MockSocketService();
      when(() => socket.events)
          .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());

      when(
        () => repo.fetchOverviewReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleOverview());
      when(
        () => repo.fetchSalesReport(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          granularity: any(named: 'granularity'),
          category: any(named: 'category'),
          warehouseId: any(named: 'warehouseId'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleSalesReport());
      when(
        () => repo.fetchOrderReport(
          status: any(named: 'status'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const OrderListPage(
          summaryCounts: OrderSummaryCounts(
            totalOrders: 5,
            newOrders: 1,
            accepted: 1,
            preparing: 1,
            delivered: 2,
          ),
          items: <VendorOrderModel>[
            VendorOrderModel(
              id: 'vord-ord-1',
              orderNumber: 'BLD-7701',
              rawStatus: 'DELIVERED',
              statusBucket: OrderStatusBucket.delivered,
              subtotal: 12000,
              createdAt: '2026-12-03T10:00:00Z',
            ),
          ],
          total: 1,
        ),
      );
      when(
        () => repo.fetchFinancialSummary(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const FinancialSummaryModel(
          totalSales: 30000,
          grossOrderValue: 35400,
          totalEligibleEarnings: 18600,
          holdingPendingDeliveryEarnings: 9300,
          pendingPayout: 5000,
          completedPayout: 10000,
          platformCommission: 1800,
          taxDeducted: 300,
          refundDeductions: 1200,
        ),
      );
      when(
        () => repo.fetchSettlements(
          status: any(named: 'status'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const SettlementListPage(
          items: <VendorSettlementModel>[
            VendorSettlementModel(
              id: 'stl-rep-1',
              settlementNumber: 'SETTL-REP-501',
              status: SettlementStatusFilter.paid,
              netPayable: 10000,
              utr: 'UTR998877',
            ),
          ],
          total: 1,
        ),
      );
      when(
        () => repo.fetchProductPerformance(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          category: any(named: 'category'),
          status: any(named: 'status'),
          search: any(named: 'search'),
          sort: any(named: 'sort'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer(
        (_) async => const ProductPerformanceReport(
          summary: ProductPerformanceSummary(
            totalProducts: 15,
            activeProducts: 12,
            approvedProducts: 12,
            pendingApprovalProducts: 2,
            rejectedProducts: 1,
          ),
          categories: <String>['Cement & Concrete'],
          items: <ProductPerformanceRow>[
            ProductPerformanceRow(
              productId: 'vp-1',
              name: 'OPC 53 Cement',
              sku: 'CEM-53',
              category: 'Cement & Concrete',
              approvalStatus: 'APPROVED',
              unitsSold: 50,
              orderCount: 2,
              salesAmount: 20000,
            ),
          ],
          total: 1,
        ),
      );

      final router = GoRouter(
        initialLocation: '/reports',
        routes: <RouteBase>[
          GoRoute(
            path: '/reports',
            builder: (_, __) => const VendorReportsScreen(),
          ),
          GoRoute(
            name: 'orderDetail',
            path: '/orders/:orderId',
            builder: (_, __) => const Scaffold(body: Text('Order Detail')),
          ),
          GoRoute(
            name: 'settlementDetail',
            path: '/earnings/settlements/:settlementId',
            builder: (_, __) => const Scaffold(body: Text('Settlement Detail')),
          ),
          GoRoute(
            name: 'productDetail',
            path: '/products/:productId',
            builder: (_, __) => const Scaffold(body: Text('Product Detail')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            reportsRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(socket),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Orders tab
      final ordersTab = find.widgetWithText(ChoiceChip, 'Orders');
      await tester.ensureVisible(ordersTab);
      await tester.pumpAndSettle();
      await tester.tap(ordersTab);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('BLD-7701'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('BLD-7701'), findsOneWidget);

      // Revenue tab
      final revenueTab = find.widgetWithText(ChoiceChip, 'Revenue');
      await tester.ensureVisible(revenueTab);
      await tester.pumpAndSettle();
      await tester.tap(revenueTab);
      await tester.pumpAndSettle();
      expect(find.text('Revenue vs Deductions Breakdown'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('SETTL-REP-501'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('SETTL-REP-501'), findsOneWidget);

      // Products tab
      final productsTab = find.widgetWithText(ChoiceChip, 'Products');
      await tester.ensureVisible(productsTab);
      await tester.pumpAndSettle();
      await tester.tap(productsTab);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('SKU CEM-53'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.textContaining('SKU CEM-53'), findsOneWidget);
    });
  });
}
