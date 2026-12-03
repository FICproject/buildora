import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:vendor_app/features/orders/presentation/providers/order_providers.dart';

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

VendorOrderModel _sampleOrder({
  String id = 'vo-1',
  String orderNumber = 'BLD-9001',
  String rawStatus = 'NEW',
  OrderStatusBucket bucket = OrderStatusBucket.newOrders,
}) {
  return VendorOrderModel(
    id: id,
    orderNumber: orderNumber,
    vendorId: 'vnd-a',
    rawStatus: rawStatus,
    statusBucket: bucket,
    paymentMethod: 'COD',
    paymentStatus: OrderPaymentStatus.pending,
    totalAmount: 5700,
    createdAt: '2026-12-03T08:00:00Z',
    items: const <OrderItemModel>[
      OrderItemModel(
        productId: 'vp-wire',
        name: 'FR Copper Wire',
        sku: 'SKU-BLR-6166',
        quantity: 3,
        unit: 'Coil',
        unitPrice: 1900,
        totalAmount: 5700,
        availableStock: 40,
        stockReservationStatus: 'DEDUCTED',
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

  group('RemoteOrderRepository & Idempotency Header', () {
    test('attaches Idempotency-Key on acceptOrder and rejectOrder', () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-1');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      String? capturedAcceptKey;
      String? capturedRejectKey;

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/accept')) {
              capturedAcceptKey =
                  options.headers['Idempotency-Key']?.toString();
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Accepted',
                    'data': <String, dynamic>{
                      'id': 'vo-1',
                      'orderNumber': 'BLD-9001',
                      'status': 'VENDOR_ACCEPTED',
                      'statusBucket': 'ACCEPTED',
                    },
                  },
                ),
              );
              return;
            }
            if (options.path.endsWith('/reject')) {
              capturedRejectKey =
                  options.headers['Idempotency-Key']?.toString();
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Rejected',
                    'data': <String, dynamic>{
                      'id': 'vo-1',
                      'orderNumber': 'BLD-9001',
                      'status': 'REJECTED',
                      'statusBucket': 'REJECTED_CANCELLED',
                      'rejectionReason': 'Out of stock',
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
      final acc = await repo.acceptOrder(id: 'vo-1', idempotencyKey: 'acc-1');
      expect(capturedAcceptKey, 'acc-1');
      expect(acc.order.statusBucket, OrderStatusBucket.accepted);

      final rej = await repo.rejectOrder(
        id: 'vo-1',
        reason: 'Out of stock',
        idempotencyKey: 'rej-1',
      );
      expect(capturedRejectKey, 'rej-1');
      expect(rej.order.isRejected, isTrue);
    });
  });

  group(
      'OrderDetailController & OrderListController concurrency & realtime sync',
      () {
    test(
        'prevents double acceptance and refreshes on Socket.IO order.created event',
        () async {
      final mockOrderRepo = _MockOrderRepository();
      final mockInvRepo = _MockInventoryRepository();
      final mockSocket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => mockSocket.events).thenAnswer((_) => streamCtrl.stream);

      when(() => mockOrderRepo.fetchOrderById('vo-1'))
          .thenAnswer((_) async => _sampleOrder());
      when(
        () => mockOrderRepo.fetchOrders(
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
          summaryCounts: const OrderSummaryCounts(totalOrders: 1, newOrders: 1),
          items: <VendorOrderModel>[_sampleOrder()],
          total: 1,
        ),
      );
      when(
        () => mockInvRepo.fetchInventory(
          status: any(named: 'status'),
          category: any(named: 'category'),
          warehouseId: any(named: 'warehouseId'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => const InventoryListPage(
          summary: InventorySummary(),
          items: <VendorInventoryItem>[],
          total: 0,
        ),
      );
      when(() => mockInvRepo.fetchWarehouses())
          .thenAnswer((_) async => const <VendorWarehouseSummary>[]);

      final acceptCompleter = Completer<OrderMutationResult>();
      when(
        () => mockOrderRepo.acceptOrder(
          id: 'vo-1',
          idempotencyKey: any(named: 'idempotencyKey'),
          note: any(named: 'note'),
        ),
      ).thenAnswer((_) => acceptCompleter.future);

      final container = ProviderContainer(
        overrides: [
          orderRepositoryProvider.overrideWithValue(mockOrderRepo),
          inventoryRepositoryProvider.overrideWithValue(mockInvRepo),
          socketServiceProvider.overrideWithValue(mockSocket),
        ],
      );
      addTearDown(() async {
        await streamCtrl.close();
        container.dispose();
      });

      final detailProvider = orderDetailControllerProvider('vo-1');
      final detailCtrl = container.read(detailProvider.notifier);
      await detailCtrl.load();

      // Concurrent accept lock -> second tap returns false immediately
      final f1 = detailCtrl.acceptOrder(note: 'Ready');
      final f2 = detailCtrl.acceptOrder(note: 'Ready');
      expect(await f2, isFalse);

      acceptCompleter.complete(
        OrderMutationResult(
          order: _sampleOrder(
            rawStatus: 'VENDOR_ACCEPTED',
            bucket: OrderStatusBucket.accepted,
          ),
          message: 'Accepted',
        ),
      );
      expect(await f1, isTrue);
      expect(
        container.read(detailProvider).order?.statusBucket,
        OrderStatusBucket.accepted,
      );

      // Realtime incoming order refreshes list
      await container.read(orderListControllerProvider.notifier).initialize();
      streamCtrl.add(
        SocketEventEnvelope(
          eventName: SocketEvents.orderCreated,
          payload: const <String, dynamic>{'orderNumber': 'BLD-9002'},
          receivedAt: DateTime(2026, 12, 3),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(
        () => mockOrderRepo.fetchOrders(
          status: any(named: 'status'),
          paymentStatus: any(named: 'paymentStatus'),
          sort: any(named: 'sort'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).called(greaterThanOrEqualTo(2));
    });
  });
}
