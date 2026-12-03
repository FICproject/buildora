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
import 'package:vendor_app/features/inventory/data/inventory_repository.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/inventory/presentation/providers/inventory_providers.dart';
import 'package:vendor_app/features/orders/data/models/order_models.dart';
import 'package:vendor_app/features/orders/data/order_api_service.dart';
import 'package:vendor_app/features/orders/data/order_repository.dart';
import 'package:vendor_app/features/orders/domain/order_validators.dart';
import 'package:vendor_app/features/orders/presentation/providers/order_providers.dart';
import 'package:vendor_app/features/orders/presentation/screens/vendor_fulfilment_screen.dart';
import 'package:vendor_app/features/orders/presentation/screens/vendor_order_detail_screen.dart';
import 'package:vendor_app/features/orders/presentation/screens/vendor_order_preparation_screen.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

VendorOrderModel _buildFulfilmentOrder({
  String rawStatus = 'VENDOR_ACCEPTED',
  OrderStatusBucket bucket = OrderStatusBucket.accepted,
  OrderAllowedActions? allowedActions,
  OrderPackingDetails? packingDetails,
  String? recommendedVehicle,
  String? cancellationReason,
}) {
  return VendorOrderModel(
    id: 'vord-f1',
    orderNumber: 'BLD-9100',
    vendorId: 'vnd-a',
    rawStatus: rawStatus,
    statusBucket: bucket,
    paymentMethod: 'RAZORPAY',
    paymentStatus: OrderPaymentStatus.paid,
    subtotal: 12000,
    gstAmount: 2160,
    totalAmount: 14160,
    parentOrderTotal: 25000,
    isMultiVendorOrder: true,
    customerName: 'Apex Civil Works',
    customerPhone: '9880011223',
    deliveryInstructions: 'Unload near Tower B hoist',
    cancellationReason: cancellationReason,
    createdAt: '2026-12-03T07:00:00Z',
    acceptedAt: '2026-12-03T07:10:00Z',
    preparingAt: bucket == OrderStatusBucket.preparing ||
            bucket == OrderStatusBucket.readyForPickup
        ? '2026-12-03T07:20:00Z'
        : null,
    readyForPickupAt: bucket == OrderStatusBucket.readyForPickup
        ? '2026-12-03T07:45:00Z'
        : null,
    pickupLocation: const OrderPickupLocation(
      warehouseId: 'vwh-peenya',
      warehouseName: 'Peenya Hub',
      address: 'Plot 12, Peenya 2nd Stage, Bengaluru - 560058',
      pincode: '560058',
      eligibleWarehouseIds: <String>['vwh-peenya'],
      activeWarehouses: <OrderWarehouseOption>[
        OrderWarehouseOption(
          id: 'vwh-peenya',
          name: 'Peenya Hub',
          city: 'Bengaluru',
          pincode: '560058',
          address: 'Plot 12, Peenya 2nd Stage',
          isPrimary: true,
        ),
        OrderWarehouseOption(
          id: 'vwh-hosur',
          name: 'Hosur Road Yard',
          city: 'Bengaluru',
          pincode: '560100',
          address: 'Bommasandra Industrial Area',
        ),
      ],
    ),
    packingDetails: packingDetails,
    recommendedVehicle: recommendedVehicle,
    allowedActions: allowedActions,
    items: const <OrderItemModel>[
      OrderItemModel(
        productId: 'vp-cement',
        name: 'OPC 53 Grade Cement',
        sku: 'CEM-53-50KG',
        brand: 'UltraTech',
        quantity: 10,
        unit: 'Bag',
        packSize: '50 kg Bag',
        unitPrice: 400,
        totalAmount: 4000,
        weightKg: 50,
        dimensions: '60x40x15 cm',
        fragile: false,
        handlingInstructions: 'Keep dry under tarpaulin',
        loadingInstructions: 'Max 8 bags per stack',
        availableStock: 120,
        stockReservationStatus: 'RESERVED',
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(OrderStatusBucket.all);
    registerFallbackValue(OrderPaymentStatus.all);
    registerFallbackValue(OrderSortOrder.newest);
    registerFallbackValue(StockHealthStatus.all);
  });

  group('Phase 10 OrderValidators & Construction Rules', () {
    test('enforces backend allowedActions and blocks invalid transitions', () {
      final newOrder = _buildFulfilmentOrder(
        rawStatus: 'NEW',
        bucket: OrderStatusBucket.newOrders,
        allowedActions: const OrderAllowedActions(
          canAccept: true,
          canReject: true,
          canStartPreparing: false,
          canConfirmPicking: false,
          canConfirmPacking: false,
          canMarkReadyForPickup: false,
        ),
      );
      expect(OrderValidators.canStartPreparing(newOrder), isFalse);
      expect(OrderValidators.canMarkReadyForPickup(newOrder), isFalse);
      expect(OrderValidators.canConfirmPacking(newOrder), isFalse);

      final cancelled = _buildFulfilmentOrder(
        rawStatus: 'CANCELLED',
        bucket: OrderStatusBucket.cancelled,
        cancellationReason: 'Customer cancelled site schedule',
      );
      expect(OrderValidators.canStartPreparing(cancelled), isFalse);
      expect(OrderValidators.canConfirmPicking(cancelled), isFalse);
      expect(OrderValidators.canConfirmPacking(cancelled), isFalse);
      expect(OrderValidators.canMarkReadyForPickup(cancelled), isFalse);
      expect(OrderValidators.canMutatePickupWarehouse(cancelled), isFalse);

      final ready = _buildFulfilmentOrder(
        rawStatus: 'READY_FOR_PICKUP',
        bucket: OrderStatusBucket.readyForPickup,
      );
      expect(OrderValidators.canMutatePickupWarehouse(ready), isFalse);
      expect(OrderValidators.canMarkReadyForPickup(ready), isFalse);

      expect(OrderValidators.validatePackingWeight(0), isNotNull);
      expect(OrderValidators.validatePackingWeight(500), isNull);
      expect(
        OrderValidators.validatePickingShortage(
          orderedQuantity: 10,
          pickedQuantity: 8,
          shortageReason: '',
        ),
        contains('Shortage reason'),
      );
      expect(
        OrderValidators.validatePickingShortage(
          orderedQuantity: 10,
          pickedQuantity: 8,
          shortageReason: '2 bags torn during inspection',
        ),
        isNull,
      );
    });
  });

  group('Phase 10 Repository API & Idempotency Headers', () {
    test(
        'attaches Idempotency-Key on start-preparing, picking, packing, ready-for-pickup & loads packing slip',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-10');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      final capturedKeys = <String, String?>{};
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedKeys[options.path] =
                options.headers['Idempotency-Key']?.toString();
            if (options.path.endsWith('/start-preparing')) {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Order preparation started.',
                    'data': <String, dynamic>{
                      'id': 'vord-f1',
                      'orderNumber': 'BLD-9100',
                      'status': 'PREPARING',
                      'statusBucket': 'PREPARING',
                    },
                  },
                ),
              );
              return;
            }
            if (options.path.endsWith('/picking')) {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Material picking recorded.',
                    'data': <String, dynamic>{
                      'id': 'vord-f1',
                      'orderNumber': 'BLD-9100',
                      'status': 'PICKING_IN_PROGRESS',
                      'statusBucket': 'PREPARING',
                    },
                  },
                ),
              );
              return;
            }
            if (options.path.endsWith('/packing')) {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Order preparation completed and packed.',
                    'data': <String, dynamic>{
                      'id': 'vord-f1',
                      'orderNumber': 'BLD-9100',
                      'status': 'PACKED',
                      'statusBucket': 'PREPARING',
                    },
                  },
                ),
              );
              return;
            }
            if (options.path.endsWith('/ready-for-pickup')) {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Order marked Ready for Pickup (SHP-1).',
                    'data': <String, dynamic>{
                      'eligiblePartnersCount': 2,
                      'shipment': <String, dynamic>{'id': 'SHP-1'},
                      'vendorOrder': <String, dynamic>{
                        'id': 'vord-f1',
                        'orderNumber': 'BLD-9100',
                        'status': 'READY_FOR_PICKUP',
                        'statusBucket': 'READY_FOR_PICKUP',
                      },
                    },
                  },
                ),
              );
              return;
            }
            if (options.path.endsWith('/packing-slip')) {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'slipNumber': 'PS-BLD-9100',
                    'generatedAt': '2026-12-03T07:30:00Z',
                    'order': <String, dynamic>{
                      'id': 'vord-f1',
                      'orderNumber': 'BLD-9100',
                      'status': 'PACKED',
                    },
                  },
                ),
              );
              return;
            }
            handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
        config: const AppConfig(
          environment: AppEnvironment.development,
          appName: 'BUILDORA Test',
          apiBaseUrl: 'https://test.local',
          socketOriginUrl: 'https://test.local',
          defaultTenantId: 'tenant-1',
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

      final repo = RemoteOrderRepository(OrderApiService(apiClient));
      final prep = await repo.startPreparingOrder(
        id: 'vord-f1',
        idempotencyKey: 'key-prep',
      );
      expect(
          capturedKeys['/vendor/orders/vord-f1/start-preparing'], 'key-prep');
      expect(prep.order.statusBucket, OrderStatusBucket.preparing);

      final pick = await repo.confirmPicking(
        id: 'vord-f1',
        idempotencyKey: 'key-pick',
        pickedItems: const <Map<String, dynamic>>[
          <String, dynamic>{'productId': 'vp-cement', 'pickedQuantity': 10},
        ],
      );
      expect(capturedKeys['/vendor/orders/vord-f1/picking'], 'key-pick');
      expect(pick.order.rawStatus, 'PICKING_IN_PROGRESS');

      final pack = await repo.confirmPacking(
        id: 'vord-f1',
        idempotencyKey: 'key-pack',
        totalWeightKg: 500,
        bagCount: 10,
        markPacked: true,
      );
      expect(capturedKeys['/vendor/orders/vord-f1/packing'], 'key-pack');
      expect(pack.order.rawStatus, 'PACKED');

      final rfp = await repo.markReadyForPickup(
        id: 'vord-f1',
        idempotencyKey: 'key-rfp',
        warehouseId: 'vwh-peenya',
        confirmItemsPrepared: true,
        confirmQuantitiesVerified: true,
      );
      expect(
          capturedKeys['/vendor/orders/vord-f1/ready-for-pickup'], 'key-rfp');
      expect(rfp.order.statusBucket, OrderStatusBucket.readyForPickup);
      expect(rfp.eligiblePartnersCount, 2);
      expect(rfp.shipmentId, 'SHP-1');

      final slip = await repo.fetchPackingSlip('vord-f1');
      expect(slip.slipNumber, 'PS-BLD-9100');
    });
  });

  group('Phase 10 Fulfilment Screens & Controller Sync', () {
    testWidgets(
        'VendorOrderDetailScreen drives Start Preparing -> Ready for Pickup & blocks Picked Up/Delivered buttons',
        (tester) async {
      final repo = _MockOrderRepository();
      final invRepo = _MockInventoryRepository();
      final socket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

      final acceptedOrder = _buildFulfilmentOrder(
        rawStatus: 'VENDOR_ACCEPTED',
        bucket: OrderStatusBucket.accepted,
        allowedActions: const OrderAllowedActions(
          canAccept: false,
          canReject: true,
          canStartPreparing: true,
          canConfirmPicking: true,
          canConfirmPacking: true,
          canMarkReadyForPickup: true,
        ),
      );
      final preparingOrder = _buildFulfilmentOrder(
        rawStatus: 'PREPARING',
        bucket: OrderStatusBucket.preparing,
        packingDetails: const OrderPackingDetails(
          packageCount: 10,
          bagCount: 10,
          totalWeightKg: 500,
          dimensions: '100x80x60 cm',
          fragileHandling: false,
          loadingRequirements: '2 loaders',
        ),
        recommendedVehicle: 'Mini Truck',
        allowedActions: const OrderAllowedActions(
          canAccept: false,
          canReject: true,
          canStartPreparing: false,
          canConfirmPicking: true,
          canConfirmPacking: true,
          canMarkReadyForPickup: true,
        ),
      );
      final readyOrder = _buildFulfilmentOrder(
        rawStatus: 'READY_FOR_PICKUP',
        bucket: OrderStatusBucket.readyForPickup,
        allowedActions: const OrderAllowedActions(
          canAccept: false,
          canReject: true,
          canStartPreparing: false,
          canConfirmPicking: false,
          canConfirmPacking: false,
          canMarkReadyForPickup: false,
        ),
      );

      when(() => repo.fetchOrderById('vord-f1'))
          .thenAnswer((_) async => acceptedOrder);
      when(
        () => repo.fetchOrders(
          status: any(named: 'status'),
          paymentStatus: any(named: 'paymentStatus'),
          sort: any(named: 'sort'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => OrderListPage(
          summaryCounts: const OrderSummaryCounts(totalOrders: 1, accepted: 1),
          items: <VendorOrderModel>[acceptedOrder],
          total: 1,
        ),
      );
      when(
        () => repo.startPreparingOrder(
          id: 'vord-f1',
          idempotencyKey: any(named: 'idempotencyKey'),
          note: any(named: 'note'),
        ),
      ).thenAnswer(
        (_) async => OrderMutationResult(
          order: preparingOrder,
          message: 'Order preparation started.',
        ),
      );
      when(
        () => repo.markReadyForPickup(
          id: 'vord-f1',
          idempotencyKey: any(named: 'idempotencyKey'),
          warehouseId: any(named: 'warehouseId'),
          confirmItemsPrepared: true,
          confirmQuantitiesVerified: true,
          notes: any(named: 'notes'),
        ),
      ).thenAnswer(
        (_) async => OrderMutationResult(
          order: readyOrder,
          message: 'Order marked Ready for Pickup.',
        ),
      );

      final router = GoRouter(
        initialLocation: '/orders/vord-f1',
        routes: <RouteBase>[
          GoRoute(
            path: '/orders/:orderId',
            builder: (_, state) => VendorOrderDetailScreen(
              orderId: state.pathParameters['orderId']!,
            ),
          ),
          GoRoute(
            path: '/orders/:orderId/prepare',
            builder: (_, state) => VendorOrderPreparationScreen(
              orderId: state.pathParameters['orderId']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            orderRepositoryProvider.overrideWithValue(repo),
            inventoryRepositoryProvider.overrideWithValue(invRepo),
            socketServiceProvider.overrideWithValue(socket),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Accepted state: Start Preparing visible, Mark Picked Up / Delivered never exist
      expect(find.text('Start Preparing'), findsOneWidget);
      expect(find.text('Mark Picked Up'), findsNothing);
      expect(find.text('Mark Delivered'), findsNothing);
      await tester.scrollUntilVisible(
        find.textContaining('50.0 kg/unit · 60x40x15 cm'),
        200,
      );
      expect(
        find.textContaining('50.0 kg/unit · 60x40x15 cm'),
        findsOneWidget,
      );

      await tester.tap(find.text('Start Preparing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Preparing').last);
      await tester.pumpAndSettle();

      // Preparing state: Pick & Pack + Ready for Pickup + Vehicle Suitability
      expect(find.text('Pick & Pack'), findsOneWidget);
      expect(find.text('Ready for Pickup'), findsOneWidget);
      expect(find.text('Mini Truck'), findsOneWidget);

      await tester.tap(find.text('Ready for Pickup'));
      await tester.pumpAndSettle();

      // Confirm required Ready for Pickup checkboxes
      final checkboxes = find.byType(Checkbox);
      expect(checkboxes, findsNWidgets(2));
      await tester.tap(checkboxes.at(0));
      await tester.tap(checkboxes.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Ready for Pickup'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ready for Pickup · Awaiting Delivery Partner collection'),
        findsOneWidget,
      );
      expect(find.text('Mark Picked Up'), findsNothing);
      expect(find.text('Mark Delivered'), findsNothing);

      await streamCtrl.close();
    });

    testWidgets(
        'VendorFulfilmentScreen supports sort toggle and OrderPreparationScreen submits packing specs',
        (tester) async {
      final repo = _MockOrderRepository();
      final invRepo = _MockInventoryRepository();
      final socket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

      final prepOrder = _buildFulfilmentOrder(
        rawStatus: 'PREPARING',
        bucket: OrderStatusBucket.preparing,
        allowedActions: const OrderAllowedActions(
          canAccept: false,
          canReject: true,
          canStartPreparing: false,
          canConfirmPicking: true,
          canConfirmPacking: true,
          canMarkReadyForPickup: true,
        ),
      );

      when(
        () => repo.fetchOrders(
          status: any(named: 'status'),
          paymentStatus: any(named: 'paymentStatus'),
          sort: any(named: 'sort'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => OrderListPage(
          summaryCounts: const OrderSummaryCounts(
            totalOrders: 1,
            preparing: 1,
          ),
          items: <VendorOrderModel>[prepOrder],
          total: 1,
        ),
      );
      when(() => repo.fetchOrderById('vord-f1'))
          .thenAnswer((_) async => prepOrder);
      when(
        () => repo.confirmPacking(
          id: 'vord-f1',
          idempotencyKey: any(named: 'idempotencyKey'),
          totalWeightKg: 500,
          bagCount: 10,
          boxCount: 0,
          bundleCount: 0,
          pieceCount: 0,
          palletCount: 0,
          dimensions: any(named: 'dimensions'),
          fragileHandling: false,
          loadingRequirements: any(named: 'loadingRequirements'),
          notes: any(named: 'notes'),
          markPacked: true,
        ),
      ).thenAnswer(
        (_) async => OrderMutationResult(
          order: prepOrder,
          message: 'Order preparation completed and packed.',
        ),
      );

      final router = GoRouter(
        initialLocation: '/delivery',
        routes: <RouteBase>[
          GoRoute(
            path: '/delivery',
            builder: (_, __) => const VendorFulfilmentScreen(),
          ),
          GoRoute(
            path: '/orders/:orderId/prepare',
            builder: (_, state) => VendorOrderPreparationScreen(
              orderId: state.pathParameters['orderId']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            orderRepositoryProvider.overrideWithValue(repo),
            inventoryRepositoryProvider.overrideWithValue(invRepo),
            socketServiceProvider.overrideWithValue(socket),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Order Fulfilment & Pickup'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
      await tester.pumpAndSettle();

      verify(
        () => repo.fetchOrders(
          status: any(named: 'status'),
          paymentStatus: any(named: 'paymentStatus'),
          sort: OrderSortOrder.oldest,
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: 1,
          limit: 20,
        ),
      ).called(1);

      await tester.tap(find.text('Pick & Pack'));
      await tester.pumpAndSettle();

      expect(find.text('Prepare #BLD-9100'), findsOneWidget);
      final prepScrollable = find
          .descendant(
            of: find.byType(VendorOrderPreparationScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      final weightField =
          find.widgetWithText(TextField, 'Total Shipment Weight (kg) *');
      await tester.scrollUntilVisible(
        weightField,
        200,
        scrollable: prepScrollable,
      );
      await tester.enterText(weightField, '500');
      final bagsField = find.widgetWithText(TextField, 'Bags');
      await tester.scrollUntilVisible(
        bagsField,
        100,
        scrollable: prepScrollable,
      );
      await tester.enterText(bagsField, '10');
      final completeBtn = find.text('Mark Preparation Complete');
      await tester.scrollUntilVisible(
        completeBtn,
        200,
        scrollable: prepScrollable,
      );
      await tester.ensureVisible(completeBtn);
      await tester.pumpAndSettle();
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      verify(
        () => repo.confirmPacking(
          id: 'vord-f1',
          idempotencyKey: any(named: 'idempotencyKey'),
          totalWeightKg: 500,
          bagCount: 10,
          boxCount: 0,
          bundleCount: 0,
          pieceCount: 0,
          palletCount: 0,
          dimensions: any(named: 'dimensions'),
          fragileHandling: false,
          loadingRequirements: any(named: 'loadingRequirements'),
          notes: any(named: 'notes'),
          markPacked: true,
        ),
      ).called(1);

      await streamCtrl.close();
    });
  });
}
