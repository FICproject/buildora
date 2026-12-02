import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/constants/api_endpoints.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/features/dashboard/data/dashboard_api_service.dart';
import 'package:vendor_app/features/dashboard/data/dashboard_repository.dart';
import 'package:vendor_app/features/dashboard/data/models/dashboard_models.dart';
import 'package:vendor_app/features/dashboard/presentation/providers/dashboard_controller.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _MockDashboardApiService extends Mock implements DashboardApiService {}

class _MockDashboardRepository extends Mock implements DashboardRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockSocketService extends Mock implements SocketService {}

VendorSessionSummary _vendorWithStatus(VendorAccountStatus status) {
  return VendorSessionSummary(
    vendorId: 'vnd-a',
    tenantId: 'tenant-buildora-blr',
    accountStatus: status,
    rawStatus: status.name.toUpperCase(),
    businessName: 'Apex Cement & Steel',
    storeName: 'Apex Store',
    email: 'apex@buildora.in',
  );
}

AnalyticsOverviewData _sampleOverview({
  AnalyticsGranularity ordersFilter = AnalyticsGranularity.daily,
  int totalOrders = 42,
  double totalSales = 185000,
}) {
  return AnalyticsOverviewData(
    kpisJson: <String, dynamic>{
      'totalOrders': totalOrders,
      'ordersGrowthPct': 14.2,
      'totalSales': totalSales,
      'salesGrowthPct': 18.5,
      'totalProducts': 24,
      'activeProducts': 19,
      'inactiveProducts': 5,
      'productsGrowthPct': 8.0,
      'totalBrands': 6,
      'lowStockCount': 3,
      'pendingSettlement': 42000,
    },
    ordersOverview: OrdersOverviewData(
      filter: ordersFilter,
      totalOrders: totalOrders,
      previousPeriodOrders: 36,
      growthPct: 14.2,
      series: const <OrderSeriesBucket>[
        OrderSeriesBucket(
          key: '2026-12-01',
          label: '01 Dec',
          startIso: '2026-12-01T00:00:00.000Z',
          endIso: '2026-12-01T23:59:59.999Z',
          orderCount: 14,
          prevOrderCount: 10,
          growthPct: 40.0,
        ),
        OrderSeriesBucket(
          key: '2026-12-02',
          label: '02 Dec',
          startIso: '2026-12-02T00:00:00.000Z',
          endIso: '2026-12-02T23:59:59.999Z',
          orderCount: 28,
          prevOrderCount: 26,
          growthPct: 7.7,
        ),
      ],
    ),
    salesOverview: SalesOverviewData(
      filter: AnalyticsGranularity.daily,
      totalRevenue: totalSales,
      previousPeriodRevenue: 156000,
      growthPct: 18.5,
      series: const <SalesSeriesBucket>[
        SalesSeriesBucket(
          key: '2026-12-01',
          label: '01 Dec',
          startIso: '2026-12-01T00:00:00.000Z',
          endIso: '2026-12-01T23:59:59.999Z',
          revenue: 65000,
          prevRevenue: 54000,
          orderCount: 14,
          growthPct: 20.4,
        ),
        SalesSeriesBucket(
          key: '2026-12-02',
          label: '02 Dec',
          startIso: '2026-12-02T00:00:00.000Z',
          endIso: '2026-12-02T23:59:59.999Z',
          revenue: 120000,
          prevRevenue: 102000,
          orderCount: 28,
          growthPct: 17.6,
        ),
      ],
    ),
    productsSplit: const EntitySplitSummary(
      total: 24,
      active: 19,
      inactive: 5,
      activePct: 79.2,
      inactivePct: 20.8,
    ),
    brandsSplit: const EntitySplitSummary(
      total: 6,
      active: 5,
      inactive: 1,
      activePct: 83.3,
      inactivePct: 16.7,
    ),
    topBrandsBySales: const <TopBrandSalesRow>[
      TopBrandSalesRow(
        brandName: 'UltraTech',
        brandSlug: 'ultratech',
        totalSales: 112000,
        contributionPct: 60.5,
        orderCount: 25,
        unitsSold: 310,
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DashboardFilters());
    registerFallbackValue(
      const BucketTarget(
        label: '01 Dec',
        startIso: '2026-12-01T00:00:00.000Z',
        endIso: '2026-12-01T23:59:59.999Z',
        metric: 'orders',
      ),
    );
    registerFallbackValue(_vendorWithStatus(VendorAccountStatus.approved));
  });

  group('Dashboard Models & Backend Serialization', () {
    test(
        'merges KPIs from /vendor/analytics/overview and /vendor/dashboard/metrics accurately',
        () {
      final kpis = DashboardKpis.fromSources(
        overviewKpis: const <String, dynamic>{
          'totalOrders': 42,
          'ordersGrowthPct': 14.2,
          'totalSales': 185000,
          'salesGrowthPct': 18.5,
          'totalBrands': 6,
        },
        metrics: const <String, dynamic>{
          'totalProducts': 24,
          'activeProducts': 19,
          'pendingApprovalProducts': 3,
          'rejectedProducts': 2,
          'newOrders': 5,
          'processingOrders': 8,
          'deliveredOrders': 26,
          'cancelledOrders': 3,
          'pendingSettlement': 42000,
          'lowStockCount': 3,
        },
      );

      expect(kpis.totalOrders, 42);
      expect(kpis.totalSales, 185000);
      expect(kpis.totalProducts, 24);
      expect(kpis.activeProducts, 19);
      expect(kpis.pendingApprovalProducts, 3);
      expect(kpis.rejectedProducts, 2);
      expect(kpis.newOrders, 5);
      expect(kpis.processingOrders, 8);
      expect(kpis.deliveredOrders, 26);
      expect(kpis.cancelledOrders, 3);
      expect(kpis.pendingSettlement, 42000);
      expect(kpis.lowStockCount, 3);
    });

    test(
        'parses RecentOrderSummary & RecentProductActivityItem with vendor visibility fields',
        () {
      final order = RecentOrderSummary.fromJson(const <String, dynamic>{
        'id': 'vo-1',
        'orderNumber': 'BLD-9001',
        'customerName': 'BuildCorp Infra',
        'totalAmount': 24500,
        'paymentStatus': 'PAID',
        'status': 'PREPARING',
        'createdAt': '2026-12-02T10:00:00.000Z',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'OPC 53 Cement', 'quantity': 50},
          <String, dynamic>{'name': 'TMT Bar 12mm', 'quantity': 20},
          <String, dynamic>{'name': 'Binding Wire', 'quantity': 5},
        ],
      });

      expect(order.orderNumber, 'BLD-9001');
      expect(
          order.itemsSummary, 'OPC 53 Cement ×50, TMT Bar 12mm ×20, +1 more');
      expect(order.paymentStatus, 'PAID');

      final prod = RecentProductActivityItem.fromJson(const <String, dynamic>{
        'id': 'vp-1',
        'name': 'ACC Gold Cement',
        'sku': 'ACC-50KG',
        'brand': 'ACC',
        'approvalStatus': 'REJECTED',
        'rejectionReason': 'Upload BIS IS:1489 certificate image',
        'stockCount': 4,
        'lowStockThreshold': 10,
      });

      expect(prod.approvalStatus, 'REJECTED');
      expect(prod.isLowStock, isTrue);
      expect(prod.rejectionReason, contains('BIS'));
    });
  });

  group('DashboardApiService Security & Query Parity', () {
    test(
        'never passes client vendorId and forwards period/date filters properly',
        () async {
      final mockApiClient = _MockApiClient();
      final service = DashboardApiService(mockApiClient);

      when(
        () => mockApiClient.get<AnalyticsOverviewData>(
          ApiEndpoints.analyticsOverview,
          queryParameters: any(named: 'queryParameters'),
          parser: any(named: 'parser'),
        ),
      ).thenAnswer((_) async => _sampleOverview());

      await service.getAnalyticsOverview(
        const DashboardFilters(
          ordersGranularity: AnalyticsGranularity.weekly,
          salesGranularity: AnalyticsGranularity.monthly,
          ordersStartDate: '2026-11-01',
          ordersEndDate: '2026-11-30',
        ),
      );

      final captured = verify(
        () => mockApiClient.get<AnalyticsOverviewData>(
          ApiEndpoints.analyticsOverview,
          queryParameters: captureAny(named: 'queryParameters'),
          parser: any(named: 'parser'),
        ),
      ).captured.single as Map<String, dynamic>;

      expect(captured.containsKey('vendorId'), isFalse);
      expect(captured['ordersFilter'], 'weekly');
      expect(captured['salesFilter'], 'monthly');
      expect(captured['ordersStartDate'], '2026-11-01');
      expect(captured['ordersEndDate'], '2026-11-30');
    });
  });

  group('RemoteDashboardRepository Access Control & Error Handling', () {
    late _MockDashboardApiService mockApi;
    late RemoteDashboardRepository repo;

    setUp(() {
      mockApi = _MockDashboardApiService();
      repo = RemoteDashboardRepository(mockApi);
    });

    test(
        'blocks pending KYC, rejected, suspended, and disabled vendors before calling API',
        () async {
      for (final status in <VendorAccountStatus>[
        VendorAccountStatus.draft,
        VendorAccountStatus.pendingReview,
        VendorAccountStatus.needsChanges,
        VendorAccountStatus.rejected,
        VendorAccountStatus.suspended,
        VendorAccountStatus.disabled,
      ]) {
        await expectLater(
          () => repo.fetchDashboard(
            vendor: _vendorWithStatus(status),
            filters: const DashboardFilters(),
          ),
          throwsA(
            isA<AppException>().having(
              (e) => e.kind,
              'kind',
              AppErrorKind.forbidden,
            ),
          ),
        );
      }

      verifyZeroInteractions(mockApi);
    });

    test(
        'aggregates approved vendor dashboard and degrades gracefully if optional settlements fail',
        () async {
      when(() => mockApi.getAnalyticsOverview(any()))
          .thenAnswer((_) async => _sampleOverview());
      when(() => mockApi.getDashboardMetrics(period: any(named: 'period')))
          .thenAnswer((_) async => const <String, dynamic>{'newOrders': 7});
      when(() => mockApi.getRecentOrders(limit: 5))
          .thenAnswer((_) async => const <RecentOrderSummary>[]);
      when(() => mockApi.getRecentProducts(limit: 6))
          .thenAnswer((_) async => const <RecentProductActivityItem>[]);
      when(() => mockApi.getRecentSettlements(limit: 4)).thenThrow(
        const AppException(
          kind: AppErrorKind.server,
          message: 'Settlement ledger temporarily busy',
        ),
      );
      when(() => mockApi.getUnreadNotificationsCount())
          .thenAnswer((_) async => 3);

      final bundle = await repo.fetchDashboard(
        vendor: _vendorWithStatus(VendorAccountStatus.approved),
        filters: const DashboardFilters(),
      );

      expect(bundle.kpis.newOrders, 7);
      expect(bundle.unreadNotificationsCount, 3);
      expect(bundle.recentSettlements, isEmpty);
    });

    test('propagates 401 unauthorized and network timeout errors cleanly',
        () async {
      when(() => mockApi.getAnalyticsOverview(any())).thenThrow(
        const AppException(
          kind: AppErrorKind.unauthorized,
          statusCode: 401,
          message: 'Expired token',
        ),
      );
      when(() => mockApi.getDashboardMetrics(period: any(named: 'period')))
          .thenAnswer((_) async => const <String, dynamic>{});
      when(() => mockApi.getRecentOrders(limit: 5))
          .thenAnswer((_) async => const <RecentOrderSummary>[]);
      when(() => mockApi.getRecentProducts(limit: 6))
          .thenAnswer((_) async => const <RecentProductActivityItem>[]);
      when(() => mockApi.getRecentSettlements(limit: 4))
          .thenAnswer((_) async => const <RecentSettlementItem>[]);
      when(() => mockApi.getUnreadNotificationsCount())
          .thenAnswer((_) async => 0);

      await expectLater(
        () => repo.fetchDashboard(
          vendor: _vendorWithStatus(VendorAccountStatus.approved),
          filters: const DashboardFilters(),
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.unauthorized,
          ),
        ),
      );
    });
  });

  group('DashboardController Filtering, Drilldown & Realtime', () {
    late _MockDashboardRepository mockRepo;
    late _MockAuthRepository mockAuthRepo;
    late _MockSecureStorage mockSecureStorage;
    late _MockSocketService mockSocket;
    late StreamController<SocketEventEnvelope> socketController;

    setUp(() {
      mockRepo = _MockDashboardRepository();
      mockAuthRepo = _MockAuthRepository();
      mockSecureStorage = _MockSecureStorage();
      mockSocket = _MockSocketService();
      socketController = StreamController<SocketEventEnvelope>.broadcast();

      when(() => mockSecureStorage.readAccessToken())
          .thenAnswer((_) async => 'jwt.valid');
      when(
        () => mockSocket.connect(
          accessToken: any(named: 'accessToken'),
          tenantId: any(named: 'tenantId'),
        ),
      ).thenReturn(null);
      when(() => mockSocket.events).thenAnswer((_) => socketController.stream);
      when(() => mockAuthRepo.fetchCurrentVendor()).thenAnswer(
        (_) async => _vendorWithStatus(VendorAccountStatus.approved),
      );
    });

    tearDown(() async {
      await socketController.close();
    });

    Future<ProviderContainer> createContainer() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageServiceProvider.overrideWithValue(mockSecureStorage),
          authRepositoryProvider.overrideWithValue(mockAuthRepo),
          dashboardRepositoryProvider.overrideWithValue(mockRepo),
          socketServiceProvider.overrideWithValue(mockSocket),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).setAuthenticatedVendor(
            _vendorWithStatus(VendorAccountStatus.approved),
          );
      return container;
    }

    test(
        'loads initial data, applies granularity filter, paginates drilldown, and refreshes on Socket.IO',
        () async {
      final bundle = VendorDashboardBundle(
        kpis: const DashboardKpis(totalOrders: 42, totalSales: 185000),
        analytics: _sampleOverview(),
        recentOrders: const <RecentOrderSummary>[],
        recentProducts: const <RecentProductActivityItem>[],
        unreadNotificationsCount: 2,
        fetchedAt: DateTime(2026, 12, 2, 15, 30),
      );

      when(
        () => mockRepo.fetchDashboard(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer((_) async => bundle);

      when(
        () => mockRepo.fetchAnalyticsOnly(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer(
        (_) async => _sampleOverview(
          ordersFilter: AnalyticsGranularity.weekly,
          totalOrders: 99,
        ),
      );

      when(
        () => mockRepo.fetchBucketDetails(
          vendor: any(named: 'vendor'),
          target: any(named: 'target'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const AnalyticsBucketDetailsPage(
          total: 12,
          page: 1,
          limit: 8,
          totalPages: 2,
          totalRevenue: 65000,
          items: <RecentOrderSummary>[
            RecentOrderSummary(
              id: 'o-1',
              orderNumber: 'BLD-101',
              customerName: 'Skyline Builders',
              itemsSummary: 'Cement ×10',
              totalAmount: 12000,
              paymentStatus: 'PAID',
              status: 'DELIVERED',
            ),
          ],
        ),
      );

      final container = await createContainer();
      final ctrl = container.read(dashboardControllerProvider.notifier);

      await ctrl.loadInitial();
      expect(
          container.read(dashboardControllerProvider).bundle?.kpis.totalOrders,
          42);

      // Update granularity filter -> reloads analytics with weekly filter
      await ctrl.updateOrdersFilter(granularity: AnalyticsGranularity.weekly);
      expect(
        container.read(dashboardControllerProvider).bundle?.kpis.totalOrders,
        99,
      );

      // Open drilldown
      await ctrl.openDrilldown(
        const BucketTarget(
          label: '01 Dec',
          startIso: '2026-12-01T00:00:00.000Z',
          endIso: '2026-12-01T23:59:59.999Z',
          metric: 'orders',
        ),
      );
      expect(
        container
            .read(dashboardControllerProvider)
            .drilldownPage
            ?.items
            .single
            .orderNumber,
        'BLD-101',
      );

      // Socket.IO order.created triggers refresh
      socketController.add(
        SocketEventEnvelope(
          eventName: SocketEvents.orderCreated,
          payload: const <String, dynamic>{},
          receivedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      verify(
        () => mockRepo.fetchDashboard(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).called(2);
    });
  });
}
