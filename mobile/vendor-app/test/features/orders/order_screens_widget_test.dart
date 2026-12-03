import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/features/orders/data/models/order_models.dart';
import 'package:vendor_app/features/orders/data/order_repository.dart';
import 'package:vendor_app/features/orders/presentation/providers/order_providers.dart';
import 'package:vendor_app/features/orders/presentation/screens/vendor_order_detail_screen.dart';
import 'package:vendor_app/features/orders/presentation/screens/vendor_orders_screen.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockSocketService extends Mock implements SocketService {}

VendorOrderModel _order() => const VendorOrderModel(
      id: 'vord-1',
      orderNumber: 'BLD-9001',
      vendorId: 'vnd-a',
      rawStatus: 'NEW',
      statusBucket: OrderStatusBucket.newOrders,
      paymentMethod: 'COD',
      paymentStatus: OrderPaymentStatus.pending,
      subtotal: 4830.51,
      gstAmount: 869.49,
      totalAmount: 5700,
      parentOrderTotal: 12400,
      isMultiVendorOrder: true,
      customerName: 'Brigade Developers',
      customerPhone: '9845098450',
      deliveryInstructions: 'Deliver at Gate 2 weighbridge',
      createdAt: '2026-12-03T08:00:00Z',
      deliveryAddress: OrderDeliveryAddress(
        building: 'Block A',
        street: 'Whitefield Main Rd',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
      ),
      pickupLocation: OrderPickupLocation(
        warehouseId: 'vwh-1',
        warehouseName: 'Peenya Depot',
        address: 'Plot 12, Peenya 2nd Stage',
        pincode: '560058',
      ),
      items: <OrderItemModel>[
        OrderItemModel(
          productId: 'vp-wire',
          name: 'FR Copper Wire 90m',
          sku: 'SKU-BLR-6166',
          brand: 'Polycab',
          quantity: 3,
          unit: 'Coil',
          unitPrice: 1900,
          gstRate: 18,
          totalAmount: 5700,
          availableStock: 40,
          stockReservationStatus: 'DEDUCTED',
        ),
      ],
    );

void main() {
  setUpAll(() {
    registerFallbackValue(OrderStatusBucket.all);
    registerFallbackValue(OrderPaymentStatus.all);
    registerFallbackValue(OrderSortOrder.newest);
  });

  Widget wrapWithRouter({
    required Widget child,
    required OrderRepository repo,
    required SocketService socket,
    String initialLocation = '/orders',
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(path: '/orders', builder: (_, __) => child),
        GoRoute(
          path: '/orders/:orderId',
          builder: (_, state) => VendorOrderDetailScreen(
            orderId: state.pathParameters['orderId']!,
          ),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        orderRepositoryProvider.overrideWithValue(repo),
        socketServiceProvider.overrideWithValue(socket),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  testWidgets(
      'VendorOrdersScreen renders KPI cards, multi-vendor order, and status filter',
      (tester) async {
    final repo = _MockOrderRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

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
          newOrders: 1,
        ),
        items: <VendorOrderModel>[_order()],
        total: 1,
      ),
    );

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorOrdersScreen(),
        repo: repo,
        socket: socket,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Orders (1)'), findsOneWidget);
    expect(find.text('#BLD-9001'), findsOneWidget);
    expect(find.text('Multi-Vendor Split'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);

    await tester.tap(find.text('Accepted').first);
    await tester.pumpAndSettle();
    verify(
      () => repo.fetchOrders(
        status: OrderStatusBucket.accepted,
        paymentStatus: any(named: 'paymentStatus'),
        sort: any(named: 'sort'),
        search: any(named: 'search'),
        dateFrom: any(named: 'dateFrom'),
        dateTo: any(named: 'dateTo'),
        page: 1,
        limit: 20,
      ),
    ).called(1);

    await streamCtrl.close();
  });

  testWidgets(
      'VendorOrderDetailScreen displays sections A-F, Accept/Reject, and distinguishes parent total',
      (tester) async {
    final repo = _MockOrderRepository();
    final socket = _MockSocketService();
    final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
    when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

    when(() => repo.fetchOrderById('vord-1')).thenAnswer((_) async => _order());

    await tester.pumpWidget(
      wrapWithRouter(
        child: const VendorOrderDetailScreen(orderId: 'vord-1'),
        repo: repo,
        socket: socket,
        initialLocation: '/orders/vord-1',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order #BLD-9001'), findsOneWidget);
    expect(find.text('A. Order & Payment Information'), findsOneWidget);
    expect(find.text('Brigade Developers'), findsOneWidget);
    expect(find.text('Accept Order'), findsOneWidget);
    expect(find.text('Reject Order'), findsOneWidget);
    // Strict Phase 9 scope boundary: no Ready for Pickup / Handover buttons
    expect(find.text('Mark Ready for Pickup'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Parent Customer Order Total (Multi-Vendor)'),
      200,
    );
    expect(
      find.text('Parent Customer Order Total (Multi-Vendor)'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('F. Order Fulfilment Timeline'),
      200,
    );
    expect(find.text('Order Placed'), findsOneWidget);

    await streamCtrl.close();
  });
}
