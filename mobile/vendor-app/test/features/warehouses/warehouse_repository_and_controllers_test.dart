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
import 'package:vendor_app/features/auth/data/models/auth_models.dart';
import 'package:vendor_app/features/inventory/data/inventory_repository.dart';
import 'package:vendor_app/features/inventory/data/models/inventory_models.dart';
import 'package:vendor_app/features/inventory/presentation/providers/inventory_providers.dart';
import 'package:vendor_app/features/warehouses/data/models/warehouse_models.dart';
import 'package:vendor_app/features/warehouses/data/warehouse_api_service.dart';
import 'package:vendor_app/features/warehouses/data/warehouse_repository.dart';
import 'package:vendor_app/features/warehouses/presentation/providers/warehouse_providers.dart';

class _MockWarehouseRepository extends Mock implements WarehouseRepository {}

class _MockInventoryRepository extends Mock implements InventoryRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

VendorWarehouseModel _sampleWh({
  String id = 'vwh-1',
  String name = 'Peenya Depot',
  bool isPrimary = true,
  bool isActive = true,
  WarehouseVerificationStatus verificationStatus =
      WarehouseVerificationStatus.approved,
}) {
  return VendorWarehouseModel(
    id: id,
    vendorId: 'vnd-1',
    name: name,
    address: 'Plot 14, Peenya Industrial Area',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560058',
    contactPerson: 'Suresh',
    phone: '9845011122',
    isPrimary: isPrimary,
    isActive: isActive,
    verificationStatus: verificationStatus,
    skuCount: 3,
    totalUnits: 120,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(WarehouseFilterStatus.all);
    registerFallbackValue(StockHealthStatus.all);
  });

  group('RemoteWarehouseRepository security boundary', () {
    test('strips Admin-only verification and ownership keys before POST/PUT',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-1');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      Map<String, dynamic>? capturedBody;
      String? capturedIdemKey;

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/vendor/warehouses') {
              capturedBody = Map<String, dynamic>.from(options.data as Map);
              capturedIdemKey = options.headers['Idempotency-Key']?.toString();
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 201,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Warehouse added successfully.',
                    'data': <String, dynamic>{
                      'id': 'vwh-new',
                      'vendorId': 'vnd-1',
                      'name': 'Whitefield Hub',
                      'address': 'ITPL Road',
                      'city': 'Bengaluru',
                      'state': 'Karnataka',
                      'pincode': '560066',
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

      final repo = RemoteWarehouseRepository(WarehouseApiService(apiClient));
      await repo.createWarehouse(
        idempotencyKey: 'idem-wh-1',
        payload: <String, dynamic>{
          'name': 'Whitefield Hub',
          'vendorId': 'spoofed-vendor',
          'verificationStatus': 'APPROVED',
          'verifiedBy': 'fake-admin',
          'rejectionReason': 'override',
        },
      );

      expect(capturedIdemKey, 'idem-wh-1');
      expect(capturedBody?.containsKey('vendorId'), isFalse);
      expect(capturedBody?.containsKey('verificationStatus'), isFalse);
      expect(capturedBody?.containsKey('verifiedBy'), isFalse);
      expect(capturedBody?.containsKey('rejectionReason'), isFalse);
    });
  });

  group('WarehouseListController & WarehouseFormController', () {
    test(
        'handles registered business pre-fill, PIN lookup, create, and Socket.IO sync',
        () async {
      final mockWhRepo = _MockWarehouseRepository();
      final mockInvRepo = _MockInventoryRepository();
      final mockSocket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => mockSocket.events).thenAnswer((_) => streamCtrl.stream);

      const regAddr = RegisteredBusinessAddress(
        addressLine: '88 Indiranagar 100ft Rd',
        city: 'Bengaluru',
        district: 'Bengaluru Urban',
        state: 'Karnataka',
        pincode: '560038',
        country: 'India',
        fullSnapshot: '88 Indiranagar 100ft Rd, Bengaluru, Karnataka, 560038',
      );

      when(
        () => mockWhRepo.fetchWarehouses(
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
            defaultWarehouseId: 'vwh-1',
            defaultWarehouseName: 'Peenya Depot',
          ),
          registeredBusinessAddress: regAddr,
          items: <VendorWarehouseModel>[_sampleWh()],
          total: 1,
        ),
      );
      when(() => mockWhRepo.lookupPincode('560038')).thenAnswer(
        (_) async => const PincodeLookupResult(
          pincode: '560038',
          city: 'Bengaluru',
          district: 'Bengaluru Urban',
          state: 'Karnataka',
          country: 'India',
        ),
      );

      final createCompleter = Completer<WarehouseMutationResult>();
      when(
        () => mockWhRepo.createWarehouse(
          payload: any(named: 'payload'),
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      ).thenAnswer((_) => createCompleter.future);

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

      final container = ProviderContainer(
        overrides: [
          warehouseRepositoryProvider.overrideWithValue(mockWhRepo),
          inventoryRepositoryProvider.overrideWithValue(mockInvRepo),
          socketServiceProvider.overrideWithValue(mockSocket),
        ],
      );
      addTearDown(() async {
        await streamCtrl.close();
        container.dispose();
      });

      final formProvider = warehouseFormControllerProvider(null);
      final formCtrl = container.read(formProvider.notifier);
      await formCtrl.initialize();

      formCtrl.toggleUseRegisteredAddress(true);
      formCtrl.updateForm(
        (f) => f.copyWith(
          name: 'Indiranagar Pickup Yard',
          contactPerson: 'Kavitha Rao',
          phone: '9845099887',
        ),
      );
      expect(container.read(formProvider).form.pincode, '560038');

      // Duplicate submit protection
      final f1 = formCtrl.submit();
      final f2 = formCtrl.submit();
      expect(await f2, isFalse);

      createCompleter.complete(
        WarehouseMutationResult(
          warehouse: _sampleWh(id: 'vwh-2', name: 'Indiranagar Pickup Yard'),
          message: 'Warehouse added successfully.',
        ),
      );
      expect(await f1, isTrue);

      // Socket.IO warehouse.updated refreshes list controller
      await container
          .read(warehouseListControllerProvider.notifier)
          .initialize();
      streamCtrl.add(
        SocketEventEnvelope(
          eventName: SocketEvents.warehouseUpdated,
          payload: const <String, dynamic>{'action': 'UPDATED'},
          receivedAt: DateTime(2026, 12, 2),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(
        () => mockWhRepo.fetchWarehouses(
          status: any(named: 'status'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).called(greaterThanOrEqualTo(3));
    });
  });
}
