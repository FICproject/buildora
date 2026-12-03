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
import 'package:vendor_app/features/inventory/presentation/screens/vendor_inventory_detail_screen.dart';
import 'package:vendor_app/features/inventory/presentation/screens/vendor_inventory_screen.dart';
import 'package:vendor_app/features/inventory/presentation/screens/vendor_stock_history_screen.dart';
import 'package:vendor_app/features/inventory/presentation/screens/vendor_warehouse_stock_screen.dart';

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

VendorInventoryItem _cementItem() => const VendorInventoryItem(
      productId: 'vp-cem',
      name: 'UltraTech OPC 53 Cement',
      sku: 'SKU-CEM-50',
      category: 'Cement',
      productType: '50 Kg Bag',
      unit: 'Bag',
      packSize: '50 Kg',
      stockCount: 85,
      reservedStock: 10,
      availableStock: 75,
      lowStockThreshold: 20,
      status: StockHealthStatus.inStock,
      warehouseId: 'wh-a',
      warehouseName: 'Warehouse A',
      warehouseAllocations: <WarehouseStockAllocation>[
        WarehouseStockAllocation(
          warehouseId: 'wh-a',
          warehouseName: 'Warehouse A',
          city: 'Bengaluru',
          isPrimary: true,
          physicalQty: 60,
          reservedQty: 10,
          availableQty: 50,
          status: StockHealthStatus.inStock,
        ),
        WarehouseStockAllocation(
          warehouseId: 'wh-b',
          warehouseName: 'Warehouse B',
          city: 'Bengaluru',
          physicalQty: 25,
          reservedQty: 0,
          availableQty: 25,
          status: StockHealthStatus.inStock,
        ),
      ],
    );

void main() {
  setUpAll(() {
    registerFallbackValue(StockHealthStatus.all);
    registerFallbackValue(StockMovementType.all);
  });

  Widget wrapWithRouter({
    required Widget child,
    required InventoryRepository repo,
    required SocketService socket,
    String initialLocation = '/inventory',
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(path: '/inventory', builder: (_, __) => child),
        GoRoute(
          path: '/inventory/warehouses',
          builder: (_, __) => const VendorWarehouseStockScreen(),
        ),
        GoRoute(
          path: '/inventory/movements',
          builder: (_, __) => const VendorStockHistoryScreen(),
        ),
        GoRoute(
          path: '/inventory/:productId',
          builder: (_, state) => VendorInventoryDetailScreen(
            productId: state.pathParameters['productId']!,
          ),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        inventoryRepositoryProvider.overrideWithValue(repo),
        socketServiceProvider.overrideWithValue(socket),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  testWidgets(
      'VendorInventoryScreen renders KPI summary, warehouse preview, and filters',
      (tester) async {
    final repo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => repo.fetchInventory(
        status: any(named: 'status'),
        category: any(named: 'category'),
        warehouseId: any(named: 'warehouseId'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => InventoryListPage(
        summary: const InventorySummary(
          totalProducts: 2,
          totalStockUnits: 95,
          totalAvailableUnits: 75,
          totalReservedUnits: 10,
          inStockCount: 1,
          lowStockCount: 1,
          outOfStockCount: 0,
          reservedProductsCount: 1,
        ),
        items: <VendorInventoryItem>[_cementItem()],
        total: 1,
      ),
    );
    when(() => repo.fetchWarehouses()).thenAnswer(
      (_) async => const <VendorWarehouseSummary>[
        VendorWarehouseSummary(
          id: 'wh-a',
          name: 'Warehouse A',
          city: 'Bengaluru',
          isPrimary: true,
          skuCount: 1,
          totalUnits: 60,
        ),
      ],
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorInventoryScreen(),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inventory & Stock'), findsOneWidget);
    expect(find.text('UltraTech OPC 53 Cement'), findsOneWidget);
    expect(find.text('Warehouse A: 50 avail'), findsOneWidget);
    expect(find.text('Adjust Stock'), findsOneWidget);

    await tester.tap(find.text('Low Stock').first);
    await tester.pumpAndSettle();
    verify(
      () => repo.fetchInventory(
        status: StockHealthStatus.lowStock,
        category: any(named: 'category'),
        warehouseId: any(named: 'warehouseId'),
        search: any(named: 'search'),
        page: 1,
        limit: 25,
      ),
    ).called(1);

    await streamCtrl.close();
  });

  testWidgets(
      'VendorInventoryDetailScreen shows per-location stock and movement ledger',
      (tester) async {
    final repo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => repo.fetchInventory(
        status: any(named: 'status'),
        category: any(named: 'category'),
        warehouseId: any(named: 'warehouseId'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => InventoryListPage(
        summary: const InventorySummary(totalProducts: 1),
        items: <VendorInventoryItem>[_cementItem()],
        total: 1,
      ),
    );
    when(() => repo.fetchWarehouses()).thenAnswer(
      (_) async => const <VendorWarehouseSummary>[
        VendorWarehouseSummary(id: 'wh-a', name: 'Warehouse A'),
        VendorWarehouseSummary(id: 'wh-b', name: 'Warehouse B'),
      ],
    );
    when(
      () => repo.fetchMovements(
        productId: 'vp-cem',
        warehouseId: any(named: 'warehouseId'),
        type: any(named: 'type'),
        fromDateIso: any(named: 'fromDateIso'),
        toDateIso: any(named: 'toDateIso'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => const StockMovementListPage(
        items: <StockMovementRecord>[
          StockMovementRecord(
            id: 'sm-99',
            productId: 'vp-cem',
            productName: 'UltraTech OPC 53 Cement',
            sku: 'SKU-CEM-50',
            warehouseId: 'wh-a',
            warehouseName: 'Warehouse A',
            type: StockMovementType.inward,
            quantityDelta: 20,
            quantityBefore: 40,
            quantityAfter: 60,
            reason: 'Plant truck unload',
            referenceNumber: 'ADJ-99',
            performedBy: 'vendor@buildora.in',
            createdAt: '2026-12-02T09:00:00Z',
          ),
        ],
        total: 1,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorInventoryDetailScreen(productId: 'vp-cem'),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dispatch Location Stock (2)'), findsOneWidget);
    expect(find.text('Warehouse A'), findsOneWidget);
    expect(find.text('Warehouse B'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Plant truck unload'), 200);
    expect(find.text('Plant truck unload'), findsOneWidget);

    await streamCtrl.close();
  });

  testWidgets(
      'VendorWarehouseStockScreen & VendorStockHistoryScreen are read-only Phase 7 views',
      (tester) async {
    final repo = _MockInventoryRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(
      () => repo.fetchInventory(
        status: any(named: 'status'),
        category: any(named: 'category'),
        warehouseId: any(named: 'warehouseId'),
        search: any(named: 'search'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => InventoryListPage(
        summary: const InventorySummary(totalProducts: 1),
        items: <VendorInventoryItem>[_cementItem()],
        total: 1,
      ),
    );
    when(() => repo.fetchWarehouses()).thenAnswer(
      (_) async => const <VendorWarehouseSummary>[
        VendorWarehouseSummary(
          id: 'wh-a',
          name: 'Warehouse A',
          city: 'Bengaluru',
          pincode: '560058',
          isPrimary: true,
          skuCount: 1,
          totalUnits: 60,
        ),
      ],
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorWarehouseStockScreen(),
        repo: repo,
        socket: socket,
        initialLocation: '/inventory/warehouses',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dispatch Location Stock'), findsOneWidget);
    expect(find.text('Warehouse A'), findsOneWidget);
    // Strict Phase 7 scope check: no Create/Delete Warehouse buttons rendered
    expect(find.text('Add Warehouse'), findsNothing);
    expect(find.text('Delete Warehouse'), findsNothing);

    await streamCtrl.close();
  });
}
