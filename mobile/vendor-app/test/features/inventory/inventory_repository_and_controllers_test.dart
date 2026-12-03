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
import 'package:vendor_app/features/inventory/data/inventory_api_service.dart';
import 'package:vendor_app/features/inventory/data/inventory_repository.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/inventory/presentation/providers/inventory_providers.dart';

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

VendorInventoryItem _sampleInvItem({
  String productId = 'vp-1',
  int stockCount = 100,
  int reservedStock = 20,
  StockHealthStatus status = StockHealthStatus.inStock,
}) {
  return VendorInventoryItem(
    productId: productId,
    name: 'Polycab House Wire 90m',
    sku: 'SKU-BLR-6166',
    category: 'Wires & Cables',
    unit: 'Coil',
    stockCount: stockCount,
    reservedStock: reservedStock,
    availableStock: stockCount - reservedStock,
    lowStockThreshold: 15,
    status: status,
    warehouseId: 'wh-a',
    warehouseName: 'Peenya Hub',
    warehouseAllocations: <WarehouseStockAllocation>[
      WarehouseStockAllocation(
        warehouseId: 'wh-a',
        warehouseName: 'Peenya Hub',
        physicalQty: stockCount,
        reservedQty: reservedStock,
        availableQty: stockCount - reservedStock,
        status: status,
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(StockHealthStatus.all);
    registerFallbackValue(StockAdjustmentType.add);
    registerFallbackValue(StockMovementType.all);
  });

  group('RemoteInventoryRepository & Idempotency Header', () {
    test(
        'sends Idempotency-Key header and parses server-computed summary & movement',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-123');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      String? capturedIdemKey;
      Map<String, dynamic>? capturedBody;

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/vendor/inventory/adjust') {
              capturedIdemKey = options.headers['Idempotency-Key']?.toString();
              capturedBody = Map<String, dynamic>.from(options.data as Map);
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Stock updated',
                    'data': <String, dynamic>{
                      'productId': 'vp-1',
                      'newStock': 150,
                      'reservedStock': 20,
                      'availableStock': 130,
                      'inStock': true,
                      'warehouseId': 'wh-a',
                      'movement': <String, dynamic>{
                        'id': 'sm-1',
                        'productId': 'vp-1',
                        'productName': 'Polycab House Wire 90m',
                        'sku': 'SKU-BLR-6166',
                        'warehouseId': 'wh-a',
                        'warehouseName': 'Peenya Hub',
                        'type': 'INWARD',
                        'quantityDelta': 50,
                        'quantityBefore': 100,
                        'quantityAfter': 150,
                        'reason': 'Plant batch inward',
                        'createdAt': '2026-12-02T10:00:00Z',
                      },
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

      final repo = RemoteInventoryRepository(InventoryApiService(apiClient));
      final res = await repo.adjustStock(
        productId: 'vp-1',
        adjustmentType: StockAdjustmentType.add,
        quantity: 50,
        reason: 'Plant batch inward',
        idempotencyKey: 'idem-inv-1',
        warehouseId: 'wh-a',
      );

      expect(capturedIdemKey, 'idem-inv-1');
      expect(capturedBody?['warehouseId'], 'wh-a');
      expect(res.newStock, 150);
      expect(res.availableStock, 130);
      expect(res.movement?.quantityDelta, 50);
    });
  });

  group('InventoryController concurrency & realtime sync', () {
    test(
        'guards concurrent stock adjustments and refreshes on inventory.updated event',
        () async {
      final mockRepo = _MockInventoryRepository();
      final mockSocket = _MockSocketService();
      final socketStream = StreamController<SocketEventEnvelope>.broadcast();
      when(() => mockSocket.events).thenAnswer((_) => socketStream.stream);

      when(
        () => mockRepo.fetchInventory(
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
            totalProducts: 1,
            totalStockUnits: 100,
            totalAvailableUnits: 80,
            totalReservedUnits: 20,
            inStockCount: 1,
          ),
          items: <VendorInventoryItem>[_sampleInvItem()],
          total: 1,
        ),
      );
      when(() => mockRepo.fetchWarehouses()).thenAnswer(
        (_) async => const <VendorWarehouseSummary>[
          VendorWarehouseSummary(
            id: 'wh-a',
            name: 'Peenya Hub',
            city: 'Bengaluru',
            isPrimary: true,
            skuCount: 1,
            totalUnits: 100,
          ),
        ],
      );

      final adjustCompleter = Completer<StockAdjustmentResult>();
      when(
        () => mockRepo.adjustStock(
          productId: any(named: 'productId'),
          adjustmentType: any(named: 'adjustmentType'),
          quantity: any(named: 'quantity'),
          reason: any(named: 'reason'),
          idempotencyKey: any(named: 'idempotencyKey'),
          warehouseId: any(named: 'warehouseId'),
          movementType: any(named: 'movementType'),
          referenceNumber: any(named: 'referenceNumber'),
        ),
      ).thenAnswer((_) => adjustCompleter.future);

      final container = ProviderContainer(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(mockRepo),
          socketServiceProvider.overrideWithValue(mockSocket),
        ],
      );
      addTearDown(() async {
        await socketStream.close();
        container.dispose();
      });

      final ctrl = container.read(inventoryControllerProvider.notifier);
      await ctrl.initialize();
      expect(
          container
              .read(inventoryControllerProvider)
              .summary
              .totalAvailableUnits,
          80);

      // Concurrent adjust calls -> duplicate submit lock rejects 2nd call
      final f1 = ctrl.adjustStock(
        productId: 'vp-1',
        adjustmentType: StockAdjustmentType.add,
        quantity: 25,
        reason: 'Inward stock',
        idempotencyKey: 'idem-concurrent',
        warehouseId: 'wh-a',
      );
      final f2 = ctrl.adjustStock(
        productId: 'vp-1',
        adjustmentType: StockAdjustmentType.add,
        quantity: 25,
        reason: 'Inward stock',
        idempotencyKey: 'idem-concurrent',
        warehouseId: 'wh-a',
      );
      expect(await f2, isFalse);

      adjustCompleter.complete(
        const StockAdjustmentResult(
          productId: 'vp-1',
          newStock: 125,
          reservedStock: 20,
          availableStock: 105,
          inStock: true,
          warehouseId: 'wh-a',
          message: 'Updated',
        ),
      );
      expect(await f1, isTrue);

      // Realtime event from order placement triggers refresh
      socketStream.add(
        SocketEventEnvelope(
          eventName: SocketEvents.inventoryUpdated,
          payload: const <String, dynamic>{'productId': 'vp-1'},
          receivedAt: DateTime(2026, 12, 2),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(() => mockRepo.fetchWarehouses()).called(greaterThanOrEqualTo(2));
    });
  });
}
