import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/features/inventory/data/inventory_repository.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/inventory/presentation/providers/inventory_providers.dart';
import 'package:vendor_app/features/warehouses/data/models/warehouse_models.dart';
import 'package:vendor_app/features/warehouses/data/warehouse_repository.dart';
import 'package:vendor_app/features/warehouses/presentation/providers/warehouse_providers.dart';
import 'package:vendor_app/features/warehouses/presentation/screens/vendor_warehouse_detail_screen.dart';
import 'package:vendor_app/features/warehouses/presentation/screens/vendor_warehouse_form_screen.dart';
import 'package:vendor_app/features/warehouses/presentation/screens/vendor_warehouses_screen.dart';

class _MockWarehouseRepository extends Mock implements WarehouseRepository {}

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

VendorWarehouseModel _wh() => const VendorWarehouseModel(
      id: 'vwh-peenya',
      vendorId: 'vnd-1',
      name: 'Peenya Central Hub',
      address: 'Plot 42, Peenya 2nd Stage',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560058',
      contactPerson: 'Ramesh Rao',
      phone: '9845012345',
      isPrimary: true,
      isActive: true,
      verificationStatus: WarehouseVerificationStatus.approved,
      skuCount: 1,
      totalUnits: 120,
      reservedUnits: 10,
    );

void main() {
  setUpAll(() {
    registerFallbackValue(WarehouseFilterStatus.all);
    registerFallbackValue(StockHealthStatus.all);
  });

  Widget wrapWithRouter({
    required Widget child,
    required WarehouseRepository whRepo,
    required InventoryRepository invRepo,
    required SocketService socket,
    String initialLocation = '/warehouses',
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(path: '/warehouses', builder: (_, __) => child),
        GoRoute(
          path: '/warehouses/new',
          builder: (_, __) => const VendorWarehouseFormScreen(),
        ),
        GoRoute(
          path: '/warehouses/:warehouseId',
          builder: (_, state) => VendorWarehouseDetailScreen(
            warehouseId: state.pathParameters['warehouseId']!,
          ),
        ),
        GoRoute(
          path: '/warehouses/:warehouseId/edit',
          builder: (_, state) => VendorWarehouseFormScreen(
            warehouseId: state.pathParameters['warehouseId'],
          ),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        warehouseRepositoryProvider.overrideWithValue(whRepo),
        inventoryRepositoryProvider.overrideWithValue(invRepo),
        socketServiceProvider.overrideWithValue(socket),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  testWidgets(
      'VendorWarehousesScreen renders KPI summary, default banner, and filters',
      (tester) async {
    final whRepo = _MockWarehouseRepository();
    final invRepo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => whRepo.fetchWarehouses(
        status: any(named: 'status'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => WarehouseListPage(
        summary: const WarehouseSummary(
          totalWarehouses: 1,
          activeWarehouses: 1,
          approvedLocations: 1,
          defaultWarehouseId: 'vwh-peenya',
          defaultWarehouseName: 'Peenya Central Hub',
        ),
        registeredBusinessAddress: const RegisteredBusinessAddress(
          addressLine: '12 MG Road',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560001',
          fullSnapshot: '12 MG Road, Bengaluru, Karnataka, 560001',
        ),
        items: <VendorWarehouseModel>[_wh()],
        total: 1,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorWarehousesScreen(),
        whRepo: whRepo,
        invRepo: invRepo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dispatch Warehouses (1)'), findsOneWidget);
    expect(find.text('Default Dispatch: Peenya Central Hub'), findsOneWidget);
    expect(find.text('Peenya Central Hub'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Inactive').first);
    await tester.pumpAndSettle();
    verify(
      () => whRepo.fetchWarehouses(
        status: WarehouseFilterStatus.inactive,
        search: any(named: 'search'),
        page: 1,
        limit: 25,
      ),
    ).called(1);

    await streamCtrl.close();
  });

  testWidgets(
      'VendorWarehouseDetailScreen connects location to Phase 7 inventory',
      (tester) async {
    final whRepo = _MockWarehouseRepository();
    final invRepo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => whRepo.fetchWarehouses(
        status: any(named: 'status'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => WarehouseListPage(
        summary: const WarehouseSummary(totalWarehouses: 1),
        registeredBusinessAddress: const RegisteredBusinessAddress(),
        items: <VendorWarehouseModel>[_wh()],
        total: 1,
      ),
    );

    when(
      () => invRepo.fetchInventory(
        status: any(named: 'status'),
        category: any(named: 'category'),
        warehouseId: 'vwh-peenya',
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => const InventoryListPage(
        summary: InventorySummary(totalProducts: 1),
        items: <VendorInventoryItem>[
          VendorInventoryItem(
            productId: 'vp-cem',
            name: 'UltraTech OPC 53 Cement',
            sku: 'SKU-CEM-50',
            category: 'Cement',
            unit: 'Bag',
            stockCount: 120,
            reservedStock: 10,
            availableStock: 110,
            lowStockThreshold: 20,
            status: StockHealthStatus.inStock,
            warehouseAllocations: <WarehouseStockAllocation>[
              WarehouseStockAllocation(
                warehouseId: 'vwh-peenya',
                warehouseName: 'Peenya Central Hub',
                physicalQty: 120,
                reservedQty: 10,
                availableQty: 110,
                status: StockHealthStatus.inStock,
              ),
            ],
          ),
        ],
        total: 1,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorWarehouseDetailScreen(warehouseId: 'vwh-peenya'),
        whRepo: whRepo,
        invRepo: invRepo,
        socket: socket,
        initialLocation: '/warehouses/vwh-peenya',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Peenya Central Hub'), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(
      find.text('UltraTech OPC 53 Cement'),
      200,
    );
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(find.text('110 avail'), findsOneWidget);

    await streamCtrl.close();
  });

  testWidgets('VendorWarehouseFormScreen pre-fills registered business address',
      (tester) async {
    final whRepo = _MockWarehouseRepository();
    final invRepo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => whRepo.fetchWarehouses(
        status: any(named: 'status'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => const WarehouseListPage(
        summary: WarehouseSummary(),
        registeredBusinessAddress: RegisteredBusinessAddress(
          addressLine: '99 Richmond Circle',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560025',
          fullSnapshot: '99 Richmond Circle, Bengaluru, Karnataka, 560025',
        ),
        items: <VendorWarehouseModel>[],
        total: 0,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorWarehouseFormScreen(),
        whRepo: whRepo,
        invRepo: invRepo,
        socket: socket,
        initialLocation: '/warehouses/new',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add Dispatch Warehouse'), findsOneWidget);
    expect(find.text('Use Registered Business Address'), findsOneWidget);

    await streamCtrl.close();
  });
}
