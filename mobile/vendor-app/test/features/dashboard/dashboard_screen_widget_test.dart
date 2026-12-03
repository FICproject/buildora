import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/network_info.dart';
import 'package:vendor_app/core/routing/app_router.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/features/dashboard/data/dashboard_repository.dart';
import 'package:vendor_app/features/dashboard/data/models/dashboard_models.dart';
import 'package:vendor_app/features/dashboard/presentation/providers/dashboard_controller.dart';
import 'package:vendor_app/features/warehouses/data/models/warehouse_models.dart';
import 'package:vendor_app/features/warehouses/data/warehouse_repository.dart';
import 'package:vendor_app/features/warehouses/presentation/providers/warehouse_providers.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockDashboardRepository extends Mock implements DashboardRepository {}

class _MockWarehouseRepository extends Mock implements WarehouseRepository {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockSocketService extends Mock implements SocketService {}

class _MockNetworkInfo extends Mock implements NetworkInfo {}

VendorSessionSummary _approvedVendor() => const VendorSessionSummary(
      vendorId: 'vnd-apex-01',
      tenantId: 'tenant-buildora-blr',
      accountStatus: VendorAccountStatus.approved,
      rawStatus: 'APPROVED',
      ownerName: 'Ramesh Rao',
      businessName: 'Supreme Building Materials',
      storeName: 'Supreme Materials BLR',
      email: 'vendor@buildora.in',
      phone: '9845012345',
      isEmailVerified: true,
      isPhoneVerified: true,
    );

VendorDashboardBundle _populatedBundle({int totalOrders = 48}) {
  return VendorDashboardBundle(
    kpis: DashboardKpis(
      totalOrders: totalOrders,
      newOrders: 6,
      processingOrders: 9,
      deliveredOrders: 30,
      cancelledOrders: 3,
      totalProducts: 28,
      activeProducts: 21,
      pendingApprovalProducts: 4,
      rejectedProducts: 2,
      totalBrands: 7,
      lowStockCount: 3,
      totalSales: 245000,
      pendingSettlement: 38500,
      ordersGrowthPct: 12.5,
      salesGrowthPct: 19.4,
      productsGrowthPct: 5.0,
    ),
    analytics: AnalyticsOverviewData(
      ordersOverview: OrdersOverviewData(
        filter: AnalyticsGranularity.daily,
        totalOrders: totalOrders,
        previousPeriodOrders: 40,
        growthPct: 12.5,
        series: const <OrderSeriesBucket>[
          OrderSeriesBucket(
            key: '2026-12-01',
            label: '01 Dec',
            startIso: '2026-12-01T00:00:00.000Z',
            endIso: '2026-12-01T23:59:59.999Z',
            orderCount: 16,
            prevOrderCount: 12,
            growthPct: 33.3,
          ),
          OrderSeriesBucket(
            key: '2026-12-02',
            label: '02 Dec',
            startIso: '2026-12-02T00:00:00.000Z',
            endIso: '2026-12-02T23:59:59.999Z',
            orderCount: 32,
            prevOrderCount: 28,
            growthPct: 14.3,
          ),
        ],
      ),
      salesOverview: const SalesOverviewData(
        filter: AnalyticsGranularity.daily,
        totalRevenue: 245000,
        previousPeriodRevenue: 205000,
        growthPct: 19.4,
        series: <SalesSeriesBucket>[
          SalesSeriesBucket(
            key: '2026-12-01',
            label: '01 Dec',
            startIso: '2026-12-01T00:00:00.000Z',
            endIso: '2026-12-01T23:59:59.999Z',
            revenue: 95000,
            prevRevenue: 80000,
            orderCount: 16,
            growthPct: 18.8,
          ),
          SalesSeriesBucket(
            key: '2026-12-02',
            label: '02 Dec',
            startIso: '2026-12-02T00:00:00.000Z',
            endIso: '2026-12-02T23:59:59.999Z',
            revenue: 150000,
            prevRevenue: 125000,
            orderCount: 32,
            growthPct: 20.0,
          ),
        ],
      ),
      productsSplit: const EntitySplitSummary(
        total: 28,
        active: 21,
        inactive: 7,
        activePct: 75.0,
        inactivePct: 25.0,
      ),
      brandsSplit: const EntitySplitSummary(
        total: 7,
        active: 6,
        inactive: 1,
        activePct: 85.7,
        inactivePct: 14.3,
      ),
      topBrandsBySales: const <TopBrandSalesRow>[
        TopBrandSalesRow(
          brandName: 'UltraTech',
          brandSlug: 'ultratech',
          totalSales: 145000,
          contributionPct: 59.2,
          orderCount: 24,
        ),
      ],
    ),
    recentOrders: <RecentOrderSummary>[
      RecentOrderSummary(
        id: 'vo-101',
        orderNumber: 'BLD-ORD-2026-101',
        customerName: 'Brigade Infra Developers',
        itemsSummary: 'OPC 53 Cement ×100, Binding Wire ×10',
        totalAmount: 42500,
        paymentStatus: 'PAID',
        status: 'NEW',
        createdAt: DateTime(2026, 12, 2, 11, 30),
      ),
    ],
    recentProducts: const <RecentProductActivityItem>[
      RecentProductActivityItem(
        id: 'vp-1',
        name: 'UltraTech OPC 53 Grade Cement',
        sku: 'UT-OPC-53',
        brand: 'UltraTech',
        approvalStatus: 'REJECTED',
        displayStatus: 'REJECTED',
        rejectionReason: 'Provide valid BIS test certificate',
        stockCount: 5,
        lowStockThreshold: 10,
      ),
    ],
    recentSettlements: const <RecentSettlementItem>[
      RecentSettlementItem(
        id: 'stl-1',
        settlementNumber: 'STL-2026-08',
        netAmount: 78000,
        status: 'PAID',
      ),
    ],
    unreadNotificationsCount: 4,
    fetchedAt: DateTime(2026, 12, 2, 15, 0),
  );
}

void main() {
  late _MockAuthRepository mockAuthRepo;
  late _MockDashboardRepository mockDashRepo;
  late _MockWarehouseRepository mockWhRepo;
  late _MockSecureStorage mockSecureStorage;
  late _MockSocketService mockSocket;
  late _MockNetworkInfo mockNetworkInfo;

  setUpAll(() {
    registerFallbackValue(const DashboardFilters());
    registerFallbackValue(_approvedVendor());
    registerFallbackValue(WarehouseFilterStatus.all);
    registerFallbackValue(
      const BucketTarget(
        label: '01 Dec',
        startIso: '2026-12-01T00:00:00.000Z',
        endIso: '2026-12-01T23:59:59.999Z',
        metric: 'orders',
      ),
    );
  });

  setUp(() {
    mockAuthRepo = _MockAuthRepository();
    mockDashRepo = _MockDashboardRepository();
    mockWhRepo = _MockWarehouseRepository();
    mockSecureStorage = _MockSecureStorage();
    mockSocket = _MockSocketService();
    mockNetworkInfo = _MockNetworkInfo();

    when(
      () => mockWhRepo.fetchWarehouses(
        status: any(named: 'status'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => const WarehouseListPage(
        summary: WarehouseSummary(),
        registeredBusinessAddress: RegisteredBusinessAddress(),
        items: <VendorWarehouseModel>[],
        total: 0,
      ),
    );

    when(() => mockAuthRepo.hasStoredSessionTokens())
        .thenAnswer((_) async => false);
    when(() => mockAuthRepo.clearLocalSession()).thenAnswer((_) async {});
    when(() => mockAuthRepo.logout()).thenAnswer((_) async {});
    when(() => mockAuthRepo.fetchCurrentVendor())
        .thenAnswer((_) async => _approvedVendor());
    when(() => mockSecureStorage.readAccessToken())
        .thenAnswer((_) async => 'jwt.valid');
    when(() => mockSecureStorage.readRefreshToken())
        .thenAnswer((_) async => null);
    when(
      () => mockSocket.connect(
        accessToken: any(named: 'accessToken'),
        tenantId: any(named: 'tenantId'),
      ),
    ).thenReturn(null);
    when(() => mockSocket.disconnect()).thenReturn(null);
    when(() => mockSocket.events)
        .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());
    when(() => mockNetworkInfo.isConnected).thenAnswer((_) async => true);
    when(() => mockNetworkInfo.onConnectivityChanged)
        .thenAnswer((_) => const Stream<bool>.empty());
  });

  Future<ProviderContainer> pumpDashboardApp(
    WidgetTester tester,
    VendorSessionSummary vendor,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'buildora_vendor_onboarding_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageServiceProvider.overrideWithValue(mockSecureStorage),
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        dashboardRepositoryProvider.overrideWithValue(mockDashRepo),
        warehouseRepositoryProvider.overrideWithValue(mockWhRepo),
        socketServiceProvider.overrideWithValue(mockSocket),
        networkInfoProvider.overrideWithValue(mockNetworkInfo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const VendorApp(),
      ),
    );
    await tester.pumpAndSettle();

    await container
        .read(authSessionProvider.notifier)
        .setAuthenticatedVendor(vendor);
    await tester.pumpAndSettle();
    return container;
  }

  group('Phase 5 VendorDashboardScreen Functional & UI Tests', () {
    testWidgets(
        'displays header, KPIs, analytics charts, recent orders/products, and supports drilldown + quick action navigation',
        (tester) async {
      when(
        () => mockDashRepo.fetchDashboard(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer((_) async => _populatedBundle());

      when(
        () => mockDashRepo.fetchBucketDetails(
          vendor: any(named: 'vendor'),
          target: any(named: 'target'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const AnalyticsBucketDetailsPage(
          total: 2,
          page: 1,
          limit: 8,
          totalPages: 1,
          totalRevenue: 95000,
          items: <RecentOrderSummary>[
            RecentOrderSummary(
              id: 'o-d-1',
              orderNumber: 'BLD-DRILL-777',
              customerName: 'Prestige Const',
              itemsSummary: 'Steel Bars ×40',
              totalAmount: 95000,
              paymentStatus: 'PAID',
              status: 'DELIVERED',
            ),
          ],
        ),
      );

      final container = await pumpDashboardApp(tester, _approvedVendor());

      // Header & Welcome
      expect(find.text('Vendor Dashboard'), findsOneWidget);
      expect(find.text('Supreme Materials BLR'), findsOneWidget);
      expect(find.text('Welcome back, Ramesh Rao'), findsOneWidget);
      expect(find.text('4'), findsWidgets); // unread notification badge

      // Primary & Extended KPIs
      expect(find.text('Total Orders'), findsOneWidget);
      expect(find.text('48'), findsOneWidget);
      expect(find.text('Total Sales'), findsOneWidget);
      expect(find.text('₹2,45,000'), findsOneWidget);
      expect(find.text('Pending Approvals'), findsOneWidget);
      expect(find.text('₹38,500'), findsOneWidget);

      // Analytics & Brand Insights
      expect(find.text('Orders Overview'), findsOneWidget);
      expect(find.text('Sales Revenue Overview'), findsOneWidget);
      expect(find.text('Top Brands by Sales'), findsOneWidget);
      expect(find.text('UltraTech'), findsOneWidget);

      // Bar drilldown tap
      final barText = find.text('16');
      await tester.ensureVisible(barText);
      await tester.tap(barText);
      await tester.pumpAndSettle();

      expect(find.text('BLD-DRILL-777'), findsOneWidget);
      final closeBtn = find.byIcon(Icons.close_rounded);
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();

      // Recent Orders & Recent Product Activity
      final recentOrderFinder = find.text('BLD-ORD-2026-101');
      await tester.ensureVisible(recentOrderFinder);
      expect(recentOrderFinder, findsOneWidget);
      expect(find.text('Brigade Infra Developers · 02 Dec, 11:30 AM'),
          findsOneWidget);

      final rejectedProductFinder = find.text('UltraTech OPC 53 Grade Cement');
      await tester.ensureVisible(rejectedProductFinder);
      expect(rejectedProductFinder, findsOneWidget);
      expect(
        find.textContaining('Provide valid BIS test certificate'),
        findsOneWidget,
      );

      // Quick Action navigates to Warehouses module cleanly
      final dispatchBtn = find.text('Dispatch Hubs');
      await tester.ensureVisible(dispatchBtn);
      await tester.tap(dispatchBtn);
      await tester.pumpAndSettle();

      expect(find.text('Dispatch Warehouses (0)'), findsOneWidget);
      container.read(appRouterProvider).go(RoutePaths.dashboard);
      await tester.pumpAndSettle();
    });

    testWidgets('shows error state with Retry and recovers when retried',
        (tester) async {
      var attempt = 0;
      when(
        () => mockDashRepo.fetchDashboard(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer((_) async {
        attempt++;
        if (attempt == 1) {
          throw const AppException(
            kind: AppErrorKind.timeout,
            message: 'Backend request timed out.',
          );
        }
        return _populatedBundle(totalOrders: 52);
      });

      await pumpDashboardApp(tester, _approvedVendor());

      expect(find.text('Backend request timed out.'), findsOneWidget);
      final retryBtn = find.text('Retry');
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();

      expect(find.text('52'), findsOneWidget);
      expect(find.text('Backend request timed out.'), findsNothing);
    });

    testWidgets('shows offline warning banner and empty store banner cleanly',
        (tester) async {
      when(() => mockNetworkInfo.isConnected).thenAnswer((_) async => false);
      when(
        () => mockDashRepo.fetchDashboard(
          vendor: any(named: 'vendor'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer(
        (_) async => VendorDashboardBundle(
          kpis: const DashboardKpis(),
          analytics: const AnalyticsOverviewData(),
          recentOrders: const <RecentOrderSummary>[],
          recentProducts: const <RecentProductActivityItem>[],
          fetchedAt: DateTime(2026, 12, 2, 15, 0),
        ),
      );

      await pumpDashboardApp(tester, _approvedVendor());

      expect(find.textContaining('currently offline'), findsOneWidget);
      expect(
        find.text('Your BUILDORA 60 Supplier Store is Live'),
        findsOneWidget,
      );
      expect(find.text('No recent orders placed yet.'), findsOneWidget);
      expect(
          find.text('No products added to your catalog yet.'), findsOneWidget);
    });

    testWidgets(
        'denies dashboard UI access to KYC-pending and suspended vendors',
        (tester) async {
      final container = await pumpDashboardApp(
        tester,
        const VendorSessionSummary(
          vendorId: 'vnd-pending',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.pendingReview,
          rawStatus: 'SUBMITTED',
        ),
      );

      container.read(appRouterProvider).go(RoutePaths.dashboard);
      await tester.pumpAndSettle();

      expect(find.text('Application Status'), findsWidgets);
      expect(find.text('Orders Overview'), findsNothing);

      await container.read(authSessionProvider.notifier).setAuthenticatedVendor(
            const VendorSessionSummary(
              vendorId: 'vnd-susp',
              tenantId: 'tenant-buildora-blr',
              accountStatus: VendorAccountStatus.suspended,
              rawStatus: 'SUSPENDED',
            ),
          );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go(RoutePaths.dashboard);
      await tester.pumpAndSettle();
      expect(find.text('Account Restricted'), findsOneWidget);
    });
  });
}
