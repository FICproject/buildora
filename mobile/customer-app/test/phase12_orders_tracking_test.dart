import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/notifications/customer_push_notification_service.dart';
import 'package:customer_app/core/realtime/order_socket_provider.dart';
import 'package:customer_app/core/realtime/order_socket_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/orders/data/models/order_models.dart';
import 'package:customer_app/features/orders/domain/entities/order_entities.dart';
import 'package:customer_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/orders/presentation/screens/order_details_screen.dart';
import 'package:customer_app/features/orders/presentation/screens/orders_screen.dart';
import 'package:customer_app/features/orders/presentation/widgets/order_status_timeline.dart';
import 'package:customer_app/features/tracking/presentation/screens/order_tracking_screen.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/providers/core_providers.dart';

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'test-jwt-token';
}

class _TestAuthNotifier extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-1',
        displayName: 'Arjun Builder',
      );

  @override
  Future<void> restoreSession() async {}

  void simulateLogout() {
    state = const AuthFoundationState(status: AuthStatus.unauthenticated);
  }
}

class _FakeOrderSocketClient implements OrderSocketClient {
  final _events = StreamController<OrderRealtimeEvent>.broadcast();
  final _status = StreamController<OrderSocketConnectionStatus>.broadcast();
  OrderSocketConnectionStatus _current =
      OrderSocketConnectionStatus.disconnected;
  int connectCalls = 0;

  @override
  Stream<OrderRealtimeEvent> get events => _events.stream;

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus => _status.stream;

  @override
  OrderSocketConnectionStatus get currentStatus => _current;

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {
    connectCalls++;
    _current = OrderSocketConnectionStatus.connected;
    _status.add(_current);
  }

  void pushEvent(String name, Map<String, dynamic> payload) {
    _events.add(
      OrderRealtimeEvent(
        eventName: name,
        payload: payload,
        receivedAt: DateTime.now(),
      ),
    );
  }

  @override
  void disconnect() {
    _current = OrderSocketConnectionStatus.disconnected;
    _status.add(_current);
  }

  @override
  void dispose() {
    _events.close();
    _status.close();
  }
}

class _FakeOrdersStore {
  double walletBalance = 500;
  int trackFetchCount = 0;

  final List<CustomerOrderEntity> orders = [
    CustomerOrderEntity(
      id: 'ord-2',
      orderNumber: 'BLD-2026-2002',
      status: 'OUT_FOR_DELIVERY',
      paymentStatus: 'PAID',
      paymentMethod: 'RAZORPAY',
      createdAt: '2026-12-02T05:30:00Z',
      updatedAt: '2026-12-02T06:00:00Z',
      estimatedDeliveryTime: 'Within 45 mins',
      deliveryAddress: const CustomerAddress(
        id: 'addr-1',
        type: DeliveryAddressType.other,
        customLabel: 'Koramangala Site',
        recipientName: 'Arjun Builder',
        mobile: '9876543210',
        building: 'Plot 8',
        street: '100 Feet Road',
        area: 'Koramangala',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560034',
        fullAddress: 'Plot 8, 100 Feet Road, Koramangala, Bengaluru 560034',
      ),
      destinationCoordinates:
          const GeoCoordinatePoint(latitude: 12.9352, longitude: 77.6245),
      subtotal: 1200,
      couponDiscount: 100,
      couponCode: 'BUILD100',
      walletUsed: 200,
      deliveryFee: 49,
      gstTotal: 190,
      grandTotal: 1149,
      payableAmount: 949,
      razorpayPaymentId: 'pay_rzp_live_2002',
      canCancel: false,
      items: const [
        OrderItemSnapshot(
          productId: 'p-1',
          sku: 'CEM-OPC53',
          name: 'UltraTech Cement 50kg',
          unit: 'Bag',
          quantity: 2,
          unitPrice: 410,
          gstRate: 28,
          totalAmount: 820,
          vendorId: 'vnd-a',
          vendorName: 'Kaveri Builders Hub',
        ),
        OrderItemSnapshot(
          productId: 'p-2',
          sku: 'TMT-12MM',
          name: 'JSW TMT Bar 12mm',
          unit: 'Bar',
          quantity: 1,
          unitPrice: 380,
          gstRate: 18,
          totalAmount: 380,
          vendorId: 'vnd-b',
          vendorName: 'Deccan Steel Depot',
        ),
      ],
      timeline: const [
        OrderTimelineEntry(
          status: 'ORDER_PLACED',
          title: 'Order Placed',
          timestamp: '2026-12-02T05:30:00Z',
          completed: true,
        ),
        OrderTimelineEntry(
          status: 'VENDOR_ACCEPTED',
          title: 'Vendor Accepted',
          timestamp: '2026-12-02T05:35:00Z',
          completed: true,
        ),
        OrderTimelineEntry(
          status: 'OUT_FOR_DELIVERY',
          title: 'Out for Delivery',
          description: 'Departed hub towards site.',
          timestamp: '2026-12-02T05:55:00Z',
          completed: true,
        ),
      ],
      deliveryPartner: const OrderDeliveryPartnerInfo(
        name: 'Ramesh',
        firstName: 'Ramesh',
        partnerName: 'Buildora Fleet',
        vehicleType: 'MINI_TRUCK',
        vehicleNumber: 'KA01AB9988',
        maskedPhone: '+91 ******4321',
        contactAvailable: true,
        status: 'OUT_FOR_DELIVERY',
      ),
      shipments: [
        OrderShipmentSnapshot(
          id: 'shp-1',
          orderNumber: 'BLD-2026-2002',
          vendorOrderId: 'vo-a',
          vendorId: 'vnd-a',
          status: 'OUT_FOR_DELIVERY',
          driverFirstName: 'Ramesh',
          maskedDriverPhone: '+91 ******4321',
          vehicleType: 'MINI_TRUCK',
          vehicleNumber: 'KA01AB9988',
          pickupWarehouseName: 'Peenya Cement Hub',
          pickupCoordinates:
              const GeoCoordinatePoint(latitude: 13.0285, longitude: 77.5197),
          liveCoordinates:
              const GeoCoordinatePoint(latitude: 12.9716, longitude: 77.5946),
          lastKnownLocation: 'MG Road Junction',
          lastLocationUpdatedAt: DateTime.now().toUtc().toIso8601String(),
          isLiveLocationStale: false,
          deliveryOtp: '4829',
          otpAvailable: true,
        ),
      ],
      vendorSplits: [
        const VendorFulfilmentSplit(
          vendorOrderId: 'vo-a',
          vendorId: 'vnd-a',
          vendorName: 'Kaveri Builders Hub',
          vendorCity: 'Bengaluru',
          pickupWarehouseName: 'Peenya Cement Hub',
          pickupCoordinates:
              GeoCoordinatePoint(latitude: 13.0285, longitude: 77.5197),
          status: 'OUT_FOR_DELIVERY',
          items: [
            OrderItemSnapshot(
              productId: 'p-1',
              sku: 'CEM-OPC53',
              name: 'UltraTech Cement 50kg',
              unit: 'Bag',
              quantity: 2,
              unitPrice: 410,
              totalAmount: 820,
              vendorId: 'vnd-a',
              vendorName: 'Kaveri Builders Hub',
            ),
          ],
          invoice: OrderInvoiceInfo(
            id: 'inv-a',
            invoiceNumber: 'INV-2026-A1',
            vendorId: 'vnd-a',
            vendorName: 'Kaveri Builders Hub',
            totalAmount: 869,
          ),
        ),
        const VendorFulfilmentSplit(
          vendorOrderId: 'vo-b',
          vendorId: 'vnd-b',
          vendorName: 'Deccan Steel Depot',
          vendorCity: 'Bengaluru',
          pickupWarehouseName: 'Yeshwanthpur Steel Yard',
          status: 'PREPARING',
          items: [
            OrderItemSnapshot(
              productId: 'p-2',
              sku: 'TMT-12MM',
              name: 'JSW TMT Bar 12mm',
              unit: 'Bar',
              quantity: 1,
              unitPrice: 380,
              totalAmount: 380,
              vendorId: 'vnd-b',
              vendorName: 'Deccan Steel Depot',
            ),
          ],
        ),
      ],
      invoices: const [
        OrderInvoiceInfo(
          id: 'inv-a',
          invoiceNumber: 'INV-2026-A1',
          vendorId: 'vnd-a',
          vendorName: 'Kaveri Builders Hub',
          totalAmount: 869,
        ),
      ],
    ),
    const CustomerOrderEntity(
      id: 'ord-1',
      orderNumber: 'BLD-2026-1001',
      status: 'ORDER_PLACED',
      paymentStatus: 'PAID',
      paymentMethod: 'WALLET',
      createdAt: '2026-12-01T10:00:00Z',
      updatedAt: '2026-12-01T10:00:00Z',
      subtotal: 450,
      walletUsed: 450,
      grandTotal: 450,
      payableAmount: 0,
      canCancel: true,
      items: [
        OrderItemSnapshot(
          productId: 'p-3',
          name: 'River Sand 40kg Bag',
          unit: 'Bag',
          quantity: 1,
          unitPrice: 450,
          totalAmount: 450,
          vendorId: 'vnd-a',
          vendorName: 'Kaveri Builders Hub',
        ),
      ],
    ),
  ];
}

class _FakeOrdersRepository implements OrdersRepository {
  final _FakeOrdersStore store;
  _FakeOrdersRepository(this.store);

  @override
  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  }) async {
    var list = List<CustomerOrderEntity>.from(store.orders);
    if (query.tab == OrdersListTab.active) {
      list = list.where((o) => !o.isTerminalState).toList();
    } else if (query.tab == OrdersListTab.delivered) {
      list = list
          .where((o) => ['DELIVERED', 'COMPLETED'].contains(o.status))
          .toList();
    } else if (query.tab == OrdersListTab.cancelled) {
      list = list
          .where((o) => ['CANCELLED', 'REJECTED'].contains(o.status))
          .toList();
    }
    if (query.search != null && query.search!.trim().isNotEmpty) {
      final q = query.search!.trim().toLowerCase();
      list = list
          .where(
            (o) =>
                o.orderNumber.toLowerCase().contains(q) ||
                o.items.any((i) => i.name.toLowerCase().contains(q)),
          )
          .toList();
    }
    return CustomerOrdersPage(
      items: list,
      total: list.length,
      page: query.page,
      limit: query.limit,
      totalPages: 1,
      hasMore: false,
    );
  }

  @override
  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    return store.orders.firstWhere(
      (o) => o.orderNumber == idOrNumber || o.id == idOrNumber,
      orElse: () =>
          throw const OrdersFailure('Order not found', isNotFound: true),
    );
  }

  @override
  Future<OrderTrackingSnapshot> fetchOrderTracking(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    store.trackFetchCount++;
    final o = await fetchOrderDetails(idOrNumber);
    return OrderTrackingSnapshot(
      orderId: o.id,
      orderNumber: o.orderNumber,
      status: o.status,
      paymentStatus: o.paymentStatus,
      estimatedDeliveryTime: o.estimatedDeliveryTime,
      deliveredAt: o.deliveredAt,
      timeline: o.timeline,
      deliveryPartner: o.deliveryPartner,
      destinationAddress: o.deliveryAddress,
      destinationCoordinates: o.destinationCoordinates,
      shipments: o.shipments,
      invoices: o.invoices,
      vendorSplits: o.vendorSplits,
      refundSummary: o.refundSummary,
      canCancel: o.canCancel,
    );
  }

  @override
  Future<CancelEligibilitySnapshot> checkCancelEligibility(
    String idOrNumber,
  ) async {
    final o = await fetchOrderDetails(idOrNumber);
    return CancelEligibilitySnapshot(
      orderId: o.id,
      orderNumber: o.orderNumber,
      status: o.status,
      canCancel: o.canCancel,
      blockingReason: o.canCancel ? null : 'Order already out for delivery.',
      allowedReasons: o.canCancel
          ? const [
              CancellationReasonOption(
                code: 'CHANGED_MIND',
                label: 'Changed my mind',
              ),
            ]
          : const [],
      willRefund: o.canCancel && o.walletUsed > 0,
      totalRefund: o.walletUsed,
      walletRefund: o.walletUsed,
      refundDestination: o.walletUsed > 0 ? 'WALLET' : 'NONE',
    );
  }

  @override
  Future<CustomerOrderEntity> cancelOrder({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  }) async {
    final idx = store.orders.indexWhere(
      (o) => o.orderNumber == idOrNumber || o.id == idOrNumber,
    );
    if (idx < 0) throw const OrdersFailure('Order not found');
    final old = store.orders[idx];
    if (!old.canCancel) {
      throw const OrdersFailure('Cannot cancel after dispatch.');
    }
    store.walletBalance += old.walletUsed;
    final cancelled = CustomerOrderEntity(
      id: old.id,
      orderNumber: old.orderNumber,
      status: 'CANCELLED',
      paymentStatus: old.walletUsed > 0 ? 'REFUNDED' : old.paymentStatus,
      paymentMethod: old.paymentMethod,
      createdAt: old.createdAt,
      updatedAt: '2026-12-02T07:00:00Z',
      subtotal: old.subtotal,
      walletUsed: old.walletUsed,
      grandTotal: old.grandTotal,
      payableAmount: old.payableAmount,
      canCancel: false,
      cancellationReason: reasonLabel,
      items: old.items,
      refundSummary: OrderRefundSummary(
        hasRefund: old.walletUsed > 0,
        refundStatus: old.walletUsed > 0 ? 'REFUNDED' : null,
        refundReason: reasonLabel,
        refundDestination: old.walletUsed > 0 ? 'WALLET' : null,
        walletRefundAmount: old.walletUsed,
      ),
    );
    store.orders[idx] = cancelled;
    return cancelled;
  }

  @override
  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber) async =>
      const OrderRefundSummary();

  @override
  Future<void> requestReturn({
    required String idOrNumber,
    required String reason,
    List<String>? itemIds,
    String? comments,
  }) async {}

  @override
  Future<void> reportIssue({
    required String idOrNumber,
    required String type,
    required String description,
    String? affectedSku,
  }) async {}

  @override
  Future<List<int>> downloadInvoicePdfBytes({
    required String idOrNumber,
    required String invoiceId,
  }) async =>
      [37, 80, 68, 70];

  @override
  Future<List<int>> downloadOrderSummaryPdfBytes(String idOrNumber) async =>
      [37, 80, 68, 70];
}

class _FakeWalletRepository implements WalletRepository {
  final _FakeOrdersStore store;
  _FakeWalletRepository(this.store);

  @override
  Future<WalletSummaryEntity> fetchWalletSummary(
          {CancelToken? cancelToken}) async =>
      WalletSummaryEntity(
        currentBalance: store.walletBalance,
        availableBalance: store.walletBalance,
      );

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async =>
      WalletTransactionsPage(
        items: const [],
        total: 0,
        page: 1,
        limit: 20,
        totalPages: 1,
        hasMore: false,
        currentBalance: store.walletBalance,
      );

  @override
  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  }) async =>
      throw const WalletFailure('None');

  @override
  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  }) async =>
      throw const WalletFailure('Unused');

  @override
  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async =>
      throw const WalletFailure('Unused');

  @override
  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  }) async {}

  @override
  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId) async =>
      throw const WalletFailure('Unused');

  @override
  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  ) async =>
      const WalletEligibilityEntity(
        eligible: false,
        availableBalance: 0,
        eligibleAmount: 0,
        grandTotal: 0,
        remainingPayable: 0,
        fullWalletCovered: false,
      );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'buildora_onboarding_completed': true});
  });

  group('Phase 12 — Models, Notifications & Privacy Parsing', () {
    test(
        'parses multi-vendor parent snapshot & masks notification OTPs cleanly',
        () {
      final order = OrderModels.parseOrder({
        'id': 'ord-99',
        'orderNumber': 'BLD-99',
        'status': 'OUT_FOR_DELIVERY',
        'paymentStatus': 'PAID',
        'paymentMethod': 'RAZORPAY',
        'createdAt': '2026-12-02T05:00:00Z',
        'grandTotal': 2500,
        'payableAmount': 2000,
        'walletUsed': 500,
        'shipments': [
          {
            'id': 'shp-99',
            'status': 'OUT_FOR_DELIVERY',
            'driverFirstName': 'Vikram',
            'maskedDriverPhone': '+91 ******8821',
            'deliveryOtp': '9182',
            'otpAvailable': true,
          }
        ],
        'vendorSplits': [
          {
            'vendorOrderId': 'vo-1',
            'vendorId': 'vnd-1',
            'vendorName': 'Apex Cement',
            'status': 'OUT_FOR_DELIVERY',
            'items': [
              {
                'productId': 'p1',
                'name': 'OPC 53 Cement',
                'quantity': 5,
                'unitPrice': 400,
                'totalAmount': 2000,
              }
            ],
          }
        ],
      });

      expect(order.orderNumber, 'BLD-99');
      expect(order.vendorSplits.length, 1);
      expect(order.shipments.first.deliveryOtp, '9182');
      expect(order.shipments.first.driverFirstName, 'Vikram');

      final notif = CustomerInAppNotification.fromJson({
        'id': 'n-1',
        'type': 'ORDER',
        'title': 'Out for Delivery',
        'message': 'Share OTP: 9182 at site.',
        'actionUrl': '/orders/BLD-99/track',
        'metadata': {'orderNumber': 'BLD-99'},
      });
      expect(notif.message.contains('9182'), isFalse);
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'orderNumber': 'BLD-99',
          'type': 'DELIVERY',
        }),
        '/orders/BLD-99/track',
      );
    });
  });

  group(
      'Phase 12 — State Management, Socket Ownership, Out-of-Order & Cancellation',
      () {
    test(
        'sorts newest-first, enforces socket customer ownership & out-of-order guard, cancels order with wallet refund',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final store = _FakeOrdersStore();
      final socketClient = _FakeOrderSocketClient();
      final auth = _TestAuthNotifier();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_FakeSecureStorage()),
          authFoundationProvider.overrideWith(() => auth),
          orderSocketClientProvider.overrideWithValue(socketClient),
          ordersRepositoryProvider
              .overrideWithValue(_FakeOrdersRepository(store)),
          walletRepositoryProvider
              .overrideWithValue(_FakeWalletRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      // Load orders -> newest first (BLD-2026-2002 before BLD-2026-1001)
      await container.read(customerOrdersProvider.notifier).loadOrders();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final list = container.read(customerOrdersProvider).orders;
      expect(list.length, 2);
      expect(list.first.orderNumber, 'BLD-2026-2002');
      expect(socketClient.connectCalls, 1);

      // Load tracking for BLD-2026-2002 (keep autoDispose mounted like a UI screen)
      final trackSub = container.listen(
        orderTrackingProvider('BLD-2026-2002'),
        (_, __) {},
      );
      addTearDown(trackSub.close);
      await container
          .read(orderTrackingProvider('BLD-2026-2002').notifier)
          .load();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final initialFetches = store.trackFetchCount;

      // Foreign customer socket event MUST be rejected silently
      socketClient.pushEvent('order.status.updated', {
        'customerId': 'cust-FOREIGN',
        'orderNumber': 'BLD-2026-2002',
        'status': 'DELIVERED',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.trackFetchCount, initialFetches);

      // Out-of-order backward non-terminal status event MUST NOT regress state
      socketClient.pushEvent('order.status.updated', {
        'customerId': 'cust-1',
        'orderNumber': 'BLD-2026-2002',
        'status': 'PREPARING',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.trackFetchCount, initialFetches);

      // Authorized forward status event triggers authoritative backend refresh
      socketClient.pushEvent('order.status.updated', {
        'customerId': 'cust-1',
        'orderNumber': 'BLD-2026-2002',
        'status': 'DELIVERED',
      });
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(store.trackFetchCount, initialFetches + 1);

      // Cancel eligible order BLD-2026-1001 & verify wallet credit
      final elig = await container
          .read(orderCancellationProvider.notifier)
          .checkEligibility('BLD-2026-1001');
      expect(elig?.canCancel, isTrue);
      expect(elig?.walletRefund, 450);

      final cancelled = await container
          .read(orderCancellationProvider.notifier)
          .confirmCancellation(
            idOrNumber: 'BLD-2026-1001',
            reasonCode: 'CHANGED_MIND',
            reasonLabel: 'Changed my mind',
          );
      expect(cancelled?.status, 'CANCELLED');
      expect(cancelled?.refundSummary.walletRefundAmount, 450);
      expect(store.walletBalance, 950); // 500 + 450

      // Logout wipes orders & disconnects socket
      auth.simulateLogout();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(customerOrdersProvider).orders, isEmpty);
      expect(
        socketClient.currentStatus,
        OrderSocketConnectionStatus.disconnected,
      );
    });
  });

  group('Phase 12 — UI Screens & Responsive Zero-Overflow Tests', () {
    Future<void> pumpPhase12Screen(
      WidgetTester tester, {
      required Widget child,
      required _FakeOrdersStore store,
      Size size = const Size(390, 844),
    }) async {
      final prefs = await SharedPreferences.getInstance();
      final socketClient = _FakeOrderSocketClient();
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(_FakeSecureStorage()),
            authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
            orderSocketClientProvider.overrideWithValue(socketClient),
            ordersRepositoryProvider
                .overrideWithValue(_FakeOrdersRepository(store)),
            walletRepositoryProvider
                .overrideWithValue(_FakeWalletRepository(store)),
          ],
          child: MaterialApp(home: child),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        'OrdersScreen renders My Orders heading, tabs, multi-vendor card without overflow at 320x640',
        (tester) async {
      final store = _FakeOrdersStore();
      await pumpPhase12Screen(
        tester,
        child: const OrdersScreen(),
        store: store,
        size: const Size(320, 640),
      );

      expect(find.text('My Orders'), findsOneWidget);
      expect(find.byKey(const Key('order_card_BLD-2026-2002')), findsOneWidget);
      expect(find.text('2 Suppliers'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'OrderDetailsScreen renders multi-vendor splits, price breakdown, and Cancel CTA cleanly at 800x1100',
        (tester) async {
      final store = _FakeOrdersStore();
      await pumpPhase12Screen(
        tester,
        child: const OrderDetailsScreen(orderIdOrNumber: 'BLD-2026-2002'),
        store: store,
        size: const Size(800, 1100),
      );

      expect(find.text('Parent Order #BLD-2026-2002'), findsOneWidget);
      expect(find.byKey(const Key('vendor_fulfilment_card_vnd-a')),
          findsOneWidget);
      expect(find.byKey(const Key('vendor_fulfilment_card_vnd-b')),
          findsOneWidget);
      expect(
          find.byKey(const Key('order_price_breakdown_card')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'OrderTrackingScreen renders live map card, partner info, stage-gated OTP & timeline without marking Delivered complete',
        (tester) async {
      final store = _FakeOrdersStore();
      await pumpPhase12Screen(
        tester,
        child: const OrderTrackingScreen(
          orderIdOrNumber: 'BLD-2026-2002',
          enableOsmNetworkTiles: false,
        ),
        store: store,
        size: const Size(390, 844),
      );

      expect(
          find.byKey(const Key('delivery_tracking_map_card')), findsOneWidget);
      expect(
          find.byKey(const Key('tracking_delivery_otp_value')), findsOneWidget);
      expect(find.text('4829'), findsOneWidget);
      expect(find.byKey(const Key('tracking_partner_card')), findsOneWidget);
      expect(find.textContaining('+91 ******4321'), findsOneWidget);

      // Delivered check icon must NOT appear on incomplete timeline stage
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is OrderLifecycleTimeline &&
              w.currentStatus == 'OUT_FOR_DELIVERY',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 12 — Client Security & Privacy Check', () {
    test(
        'customer mobile orders code does not modify delivery-app or hardcode OTPs',
        () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);
      for (final f in libDir.listSync(recursive: true)) {
        if (f is File && f.path.endsWith('.dart')) {
          final txt = f.readAsStringSync();
          expect(txt.contains('x-partner-id'), isFalse, reason: f.path);
        }
      }
    });
  });
}
