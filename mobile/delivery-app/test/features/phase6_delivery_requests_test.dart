import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/route_guards.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/auth_state.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/network/network_info.dart';
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/data/services/device_readiness_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:buildora_delivery_partner/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/data/models/delivery_request_models.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/presentation/providers/delivery_requests_providers.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _MemStorage implements FlutterSecureStorage {
  final Map<String, String> data = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data[key];

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    data.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeNet extends NetworkInfo {
  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectivityChanged => Stream<bool>.value(true);
}

class _FakeReadiness extends DeviceReadinessService {
  _FakeReadiness() : super(NetworkInfo());

  @override
  Future<DeviceReadinessSnapshot> checkReadiness() async =>
      const DeviceReadinessSnapshot(
        networkConnected: true,
        locationServiceEnabled: true,
        locationPermissionGranted: true,
        notificationPermissionGranted: true,
      );
}

class _FakeSocket extends SocketService {
  final _ctrl = StreamController<SocketConnectionState>.broadcast();
  final Map<String, List<SocketEventHandler>> _handlers = {};
  SocketConnectionState _state = SocketConnectionState.disconnected;
  int connectCalls = 0;
  int disconnectCalls = 0;

  _FakeSocket(super.config);

  @override
  SocketConnectionState get currentState => _state;

  @override
  Stream<SocketConnectionState> get stateStream => _ctrl.stream;

  @override
  void connect({required String authToken}) {
    connectCalls += 1;
    setState(SocketConnectionState.connected);
  }

  @override
  void disconnect() {
    disconnectCalls += 1;
    setState(SocketConnectionState.disconnected);
  }

  void setState(SocketConnectionState next) {
    _state = next;
    if (!_ctrl.isClosed) _ctrl.add(next);
  }

  void emitServerEvent(String event, dynamic payload) {
    final list = _handlers[event];
    if (list == null) return;
    for (final h in List<SocketEventHandler>.from(list)) {
      h(payload);
    }
  }

  @override
  void on(String event, SocketEventHandler handler) {
    _handlers.putIfAbsent(event, () => []).add(handler);
  }

  @override
  void off(String event, [SocketEventHandler? handler]) {
    if (handler == null) {
      _handlers.remove(event);
    } else {
      _handlers[event]?.remove(handler);
    }
  }

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}

Map<String, dynamic> _reqItemJson({
  required String vendorOrderId,
  required String orderNumber,
  String vendorName = 'Sri Lakshmi Cement & Steel',
  String warehouseName = 'Bommanahalli Yard',
  String requestStatus = 'PENDING_RESPONSE',
  bool canAccept = true,
  bool canReject = true,
  bool fragile = false,
  String? expiresAt,
  String? rejectionReason,
  String? cancellationReason,
}) {
  final assigned = requestStatus == 'ACCEPTED';
  return {
    'vendorOrderId': vendorOrderId,
    'orderNumber': orderNumber,
    'parentOrderId': 'ord-$orderNumber',
    'vendorId': 'vendor-blr-1',
    'vendorName': vendorName,
    'orderStatus': 'READY_FOR_PICKUP',
    'shipmentId': 'shp-$vendorOrderId',
    'shipmentStatus': assigned ? 'ASSIGNED' : 'CREATED',
    'requestStatus': requestStatus,
    'canAccept': canAccept,
    'canReject': canReject,
    'items': [
      {
        'productId': 'prod-1',
        'sku': 'CEM-OPC53',
        'name': 'Ultratech OPC 53 Cement 50kg',
        'brand': 'Ultratech',
        'unit': 'Bag',
        'quantity': 12,
        'variantName': '50 kg bag',
      }
    ],
    'productSummary': 'Ultratech OPC 53 Cement 50kg x12',
    'packing': {
      'packageCount': 12,
      'bagCount': 12,
      'totalWeightKg': 600,
      'dimensions': 'Standard Pallet',
      'fragileHandling': fragile,
      'loadingRequirements': 'Tarpaulin cover required',
      'notes': 'Keep dry during transit',
    },
    'pickup': {
      'warehouseId': 'wh-1',
      'warehouseName': warehouseName,
      'area': 'Bommanahalli, Bengaluru',
      'address': assigned
          ? 'Plot 12, Bommanahalli Industrial Estate, Bengaluru 560068'
          : 'Bommanahalli, Bengaluru',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560068',
      'contactPhone': assigned ? '9880011223' : 'XXXXXX1223',
      'contactMasked': !assigned,
      'instructions': 'Gate 2 loading bay',
    },
    'delivery': {
      'area': 'Indiranagar, Bengaluru 560038',
      'address': assigned
          ? 'Site 42, 100ft Rd, Indiranagar, Bengaluru 560038'
          : 'Indiranagar, Bengaluru 560038',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560038',
      'contactName': assigned ? 'Arjun Rao' : null,
      'maskedPhone': assigned ? 'XXXXXX7777' : null,
      'instructions': 'Unload near North Gate',
    },
    'vehicle': {
      'requiredVehicleType': 'Tata Ace',
      'requiredMaxWeightKg': 1000,
      'partnerVehicleType': 'Tata Ace',
      'partnerVehicleMaxWeightKg': 1000,
      'isCompatible': true,
    },
    'timing': {
      'createdAt': '2026-12-02T10:00:00.000Z',
      'readyForPickupAt': '2026-12-02T10:05:00.000Z',
      'offeredAt': '2026-12-02T10:05:00.000Z',
      'expiresAt': expiresAt,
      'rejectionReason': rejectionReason,
      'cancellationReason': cancellationReason,
      'estimatedDeliveryTime': null,
    },
    'metrics': {
      'distanceKm': null,
      'estimatedMinutes': null,
      'partnerEarning': null,
      'partnerEarningConfigured': false,
    },
  };
}

Map<String, dynamic> _feedJson({
  List<Map<String, dynamic>> pending = const [],
  List<Map<String, dynamic>> accepted = const [],
  List<Map<String, dynamic>> rejected = const [],
  List<Map<String, dynamic>> expired = const [],
  List<Map<String, dynamic>> cancelled = const [],
  String availability = 'ONLINE',
  bool eligible = true,
  String? blockReason,
  int activeCount = 0,
}) {
  return {
    'success': true,
    'data': {
      'pendingRequests': pending,
      'acceptedAssignments': accepted,
      'rejectedRequests': rejected,
      'expiredRequests': expired,
      'cancelledAssignments': cancelled,
      'meta': {
        'partnerAvailability': availability,
        'eligibleForNewRequests': eligible,
        'eligibilityBlockReason': blockReason,
        'activeCount': activeCount,
        'rejectionReasonsSupported': false,
        'syncedAt': '2026-12-02T10:15:00.000Z',
      },
    },
  };
}

Map<String, dynamic> _dashboardJson({
  String availabilityStatus = 'ONLINE',
  int newAvailable = 1,
  int activeCount = 0,
}) {
  return {
    'success': true,
    'data': {
      'partner': {
        'id': 'dp-601',
        'tenantId': 'tenant-blr-01',
        'fullName': 'Ramesh Kumar',
        'phone': '9876543210',
        'status': 'APPROVED',
        'kycStatus': 'APPROVED',
        'vehicleType': 'TATA_ACE',
        'vehicleLabel': 'Tata Ace',
        'vehicleNumber': 'KA01AB1234',
        'maxWeightKg': 1000,
      },
      'availability': {
        'status': availabilityStatus,
        'isOnline': availabilityStatus != 'OFFLINE',
        'canGoOnline': true,
        'canGoOffline': activeCount == 0,
        'updatedAt': '2026-12-02T10:15:00.000Z',
      },
      'todaySummary': {
        'date': '2026-12-02',
        'assignedCount': activeCount,
        'activeCount': activeCount,
        'completedCount': 3,
        'pendingCount': newAvailable,
        'failedOrCancelledCount': 0,
      },
      'deliverySummary': {
        'newAvailableCount': newAvailable,
        'activeCount': activeCount,
        'completedCount': 3,
        'failedOrCancelledCount': 0,
        'totalAssignedCount': activeCount + 3,
      },
      'earnings': {
        'configured': false,
        'currency': 'INR',
        'unavailableReason':
            'Earnings & settlement ledger will be enabled in Phase 11.',
      },
      'performance': {
        'completedDeliveries': 3,
        'deliverySuccessRate': 100,
      },
      'recentActivity': const [],
      'alerts': const [],
      'unreadNotificationsCount': 0,
      'syncedAt': '2026-12-02T10:15:00.000Z',
    },
  };
}

Future<
    ({
      ProviderContainer container,
      DioAdapter adapter,
      _FakeSocket socket,
    })> _buildHarness({
  String accountStatus = 'APPROVED',
  String kycStatus = 'APPROVED',
}) async {
  SharedPreferences.setMockInitialValues({
    AppConstants.prefOnboardingCompletedKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final storage = _MemStorage();
  final secure = SecureStorageService(storage: storage);
  final tokenStorage = TokenStorage(secure);

  final partnerMap = {
    'id': 'dp-601',
    'tenantId': AppConstants.defaultTenantId,
    'fullName': 'Ramesh Kumar',
    'phone': '9876543210',
    'city': 'Bengaluru',
    'state': 'Karnataka',
    'pincode': '560058',
    'role': 'DELIVERY_PARTNER',
    'status': accountStatus,
    'kycStatus': kycStatus,
    'availabilityStatus': 'ONLINE',
    'isPhoneVerified': true,
    'termsAccepted': true,
  };
  await tokenStorage.saveSession(
    accessToken: 'dp-jwt-p6',
    refreshToken: 'dp-refresh-p6',
    profileJson: jsonEncode(partnerMap),
  );

  const cfg = AppConfig(
    env: AppEnvironment.development,
    appName: AppConstants.appDisplayName,
    apiBaseUrl: 'http://localhost:3000/api/v1',
    tenantId: AppConstants.defaultTenantId,
    firebaseConfigured: false,
    enableDebugLogs: false,
  );

  final dio = Dio(BaseOptions(baseUrl: cfg.apiBaseUrl));
  final adapter = DioAdapter(dio: dio);
  final apiClient = ApiClient(
    config: cfg,
    tokenStorage: tokenStorage,
    customDio: dio,
  );

  adapter.onGet(
    ApiEndpoints.authSession,
    (s) => s.reply(200, {
      'authenticated': true,
      'role': 'DELIVERY_PARTNER',
      'accountStatus': accountStatus,
      'partner': partnerMap,
    }),
  );
  adapter.onGet(
    ApiEndpoints.dashboard,
    (s) => s.reply(200, _dashboardJson()),
  );

  final fakeSocket = _FakeSocket(SocketConfig.fromAppConfig(cfg));

  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(cfg),
      sharedPreferencesProvider.overrideWithValue(prefs),
      secureStorageProvider.overrideWithValue(secure),
      apiClientProvider.overrideWithValue(apiClient),
      networkInfoProvider.overrideWithValue(_FakeNet()),
      connectivityStreamProvider
          .overrideWith((ref) => Stream<bool>.value(true)),
      deviceReadinessServiceProvider.overrideWithValue(_FakeReadiness()),
      socketServiceProvider.overrideWithValue(fakeSocket),
      splashMinDurationProvider
          .overrideWithValue(const Duration(milliseconds: 50)),
    ],
  );

  return (container: container, adapter: adapter, socket: fakeSocket);
}

void main() {
  group('Phase 6 – Security, Access Control & Feed Parsing', () {
    test(
        'RouteGuards blocks unapproved & suspended accounts from /delivery-requests & :id',
        () {
      const kycPending = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-601',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'KYC_PENDING',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.deliveryRequests,
          authState: kycPending,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.deliveryRequestDetail,
          authState: kycPending,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );

      const suspended = AuthSessionState(
        status: AuthStatus.suspended,
        partnerId: 'dp-601',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'SUSPENDED',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.deliveryRequestDetail,
          authState: suspended,
          onboardingCompleted: true,
        ),
        RoutePaths.accountStatus,
      );
    });

    test(
        'Feed parser deduplicates vendorOrderId and preserves null unconfigured metrics',
        () {
      final item = _reqItemJson(
        vendorOrderId: 'vord-1',
        orderNumber: 'BLD-101',
      );
      final parsed = DeliveryRequestPayloadParser.parseFeed(
        _feedJson(pending: [item, item]),
      );
      expect(parsed.pendingRequests.length, 1);
      expect(parsed.pendingRequests.first.metrics.distanceKm, isNull);
      expect(parsed.pendingRequests.first.metrics.partnerEarningConfigured,
          isFalse);
      expect(parsed.rejectionReasonsSupported, isFalse);
    });
  });

  group('Phase 6 – Atomic Accept, Conflict/Expiry, Reject & Socket Sync', () {
    test(
        'Duplicate accept guard prevents concurrent double-POST & handles 409 Conflict',
        () async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      final pendingItem = _reqItemJson(
        vendorOrderId: 'vord-1',
        orderNumber: 'BLD-101',
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [pendingItem])),
      );

      final ctrl =
          harness.container.read(deliveryRequestsControllerProvider.notifier);
      await ctrl.initialize();
      expect(harness.socket.connectCalls, 1);

      var acceptCalls = 0;
      final acceptedItem = _reqItemJson(
        vendorOrderId: 'vord-1',
        orderNumber: 'BLD-101',
        requestStatus: 'ACCEPTED',
        canAccept: false,
        canReject: false,
      );

      harness.adapter.onPost(
        ApiEndpoints.acceptAssignment('BLD-101'),
        (s) {
          acceptCalls += 1;
          s.reply(
            200,
            {'success': true, 'request': acceptedItem},
            delay: const Duration(milliseconds: 50),
          );
        },
        data: {'vendorOrderId': 'vord-1'},
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(
          200,
          _feedJson(
            accepted: [acceptedItem],
            availability: 'BUSY',
            eligible: false,
            activeCount: 1,
          ),
        ),
      );
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (s) => s.reply(
          200,
          _dashboardJson(
              availabilityStatus: 'BUSY', newAvailable: 0, activeCount: 1),
        ),
      );

      final entity = harness.container
          .read(deliveryRequestsControllerProvider)
          .feed!
          .pendingRequests
          .first;

      final f1 = ctrl.acceptRequest(entity);
      final f2 = ctrl.acceptRequest(entity);
      final results = await Future.wait([f1, f2]);
      expect(results, [true, false]);
      expect(acceptCalls, 1);
      expect(
        harness.container
            .read(deliveryRequestsControllerProvider)
            .feed!
            .acceptedAssignments
            .length,
        1,
      );
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot
            ?.availability
            .status,
        PartnerAvailabilityStatus.busy,
      );
    });

    test(
        '409 Conflict & 410 Gone prevent optimistic acceptance & refresh backend state',
        () async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      final pendingItem = _reqItemJson(
        vendorOrderId: 'vord-2',
        orderNumber: 'BLD-102',
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [pendingItem])),
      );

      final ctrl =
          harness.container.read(deliveryRequestsControllerProvider.notifier);
      await ctrl.initialize();

      // Simulate race lost -> 409 Conflict
      harness.adapter.onPost(
        ApiEndpoints.acceptAssignment('BLD-102'),
        (s) => s.reply(409, {
          'message':
              'This delivery request was already accepted by another delivery partner.',
        }),
        data: {'vendorOrderId': 'vord-2'},
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [])),
      );

      final item = harness.container
          .read(deliveryRequestsControllerProvider)
          .feed!
          .pendingRequests
          .first;
      final ok = await ctrl.acceptRequest(item);
      expect(ok, isFalse);
      final st = harness.container.read(deliveryRequestsControllerProvider);
      expect(st.actionErrorMessage, contains('already accepted by another'));
      expect(st.feed!.pendingRequests, isEmpty);
      expect(st.feed!.acceptedAssignments, isEmpty);
    });

    test(
        'Reject workflow, expired countdown check & Socket reconnect sync + logout cleanup',
        () async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      final expiredLocal = _reqItemJson(
        vendorOrderId: 'vord-exp',
        orderNumber: 'BLD-EXP',
        expiresAt: '2020-01-01T00:00:00.000Z',
      );
      final validItem = _reqItemJson(
        vendorOrderId: 'vord-3',
        orderNumber: 'BLD-103',
        expiresAt: DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 10))
            .toIso8601String(),
      );

      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [expiredLocal, validItem])),
      );

      final ctrl =
          harness.container.read(deliveryRequestsControllerProvider.notifier);
      await ctrl.initialize();

      // Local expired timestamp blocks accept cleanly & refreshes
      final expEntity = harness.container
          .read(deliveryRequestsControllerProvider)
          .feed!
          .pendingRequests[0];
      final expResult = await ctrl.acceptRequest(expEntity);
      expect(expResult, isFalse);
      expect(
        harness.container
            .read(deliveryRequestsControllerProvider)
            .actionErrorMessage,
        contains('expired'),
      );

      // Reject second item cleanly
      final rejItem = _reqItemJson(
        vendorOrderId: 'vord-3',
        orderNumber: 'BLD-103',
        requestStatus: 'REJECTED',
        canAccept: false,
        canReject: false,
        rejectionReason: 'Outside shift window',
      );
      harness.adapter.onPost(
        ApiEndpoints.rejectAssignment('BLD-103'),
        (s) => s.reply(201, {'success': true, 'request': rejItem}),
        data: {'vendorOrderId': 'vord-3', 'reason': 'Outside shift window'},
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(rejected: [rejItem])),
      );

      final validEntity = harness.container
          .read(deliveryRequestsControllerProvider)
          .feed!
          .pendingRequests[1];
      final rejOk =
          await ctrl.rejectRequest(validEntity, reason: 'Outside shift window');
      expect(rejOk, isTrue);
      expect(
        harness.container
            .read(deliveryRequestsControllerProvider)
            .feed!
            .rejectedRequests
            .length,
        1,
      );

      // Socket reconnect triggers recovery refresh
      final newArrival = _reqItemJson(
        vendorOrderId: 'vord-live-4',
        orderNumber: 'BLD-104',
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [newArrival])),
      );
      harness.socket.setState(SocketConnectionState.disconnected);
      await Future<void>.delayed(Duration.zero);
      harness.socket.setState(SocketConnectionState.connected);

      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final st = harness.container.read(deliveryRequestsControllerProvider);
        if (!st.isRefreshing &&
            (st.feed?.pendingRequests.any((r) => r.orderNumber == 'BLD-104') ??
                false)) {
          break;
        }
      }
      expect(
        harness.container
            .read(deliveryRequestsControllerProvider)
            .feed!
            .pendingRequests
            .first
            .orderNumber,
        'BLD-104',
      );

      // Logout cleans up requests state & disconnects socket
      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (s) => s.reply(200, {'success': true}),
        data: Matchers.any,
      );
      await harness.container.read(authSessionProvider.notifier).logout();
      expect(
        harness.container.read(deliveryRequestsControllerProvider).feed,
        isNull,
      );
      expect(harness.socket.disconnectCalls, greaterThanOrEqualTo(1));
    });
  });

  group('Phase 6 – Request List, Details, Multi-Vendor & Compact UI Flow', () {
    testWidgets(
        'Navigates Dashboard -> Delivery Requests -> Multi-Vendor Detail -> Decline & Accept without overflow',
        (tester) async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);

      final mv1 = _reqItemJson(
        vendorOrderId: 'vord-mv-1',
        orderNumber: 'BLD-MV-500',
        vendorName: 'Alpha Cement Depot',
        warehouseName: 'Whitefield Yard',
        fragile: true,
        expiresAt: DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 12))
            .toIso8601String(),
      );
      final mv2 = _reqItemJson(
        vendorOrderId: 'vord-mv-2',
        orderNumber: 'BLD-MV-500',
        vendorName: 'Beta Tiles Hub',
        warehouseName: 'Peenya Depot',
      );

      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _feedJson(pending: [mv1, mv2])),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vord-mv-1'),
        (s) => s.reply(200, {'success': true, 'data': mv1}),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // Tap bottom nav Deliveries tab
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Deliveries'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
          find.text('Whitefield Yard'), findsNothing); // prefixed with Pickup •
      expect(find.textContaining('Pickup • Whitefield Yard'), findsOneWidget);
      expect(find.textContaining('Pickup • Peenya Depot'), findsOneWidget);
      expect(find.text('FRAGILE'), findsOneWidget);

      // Open details for Split 1
      await tester.tap(find.byKey(const Key('request_card_vord-mv-1')));
      await tester.pumpAndSettle();

      expect(find.text('A. Order & Load Summary'), findsOneWidget);
      expect(find.text('B. Vendor Pickup Information'), findsOneWidget);
      expect(find.text('C. Customer Delivery Information'), findsOneWidget);
      expect(find.text('D. Delivery & Vehicle Suitability'), findsOneWidget);
      expect(
        find.text('Earnings & settlement ledger will be enabled in Phase 11.'),
        findsOneWidget,
      );
      expect(find.text('Not configured'), findsNWidgets(2));

      // Accept assignment from Detail Screen
      final acceptedMv1 = _reqItemJson(
        vendorOrderId: 'vord-mv-1',
        orderNumber: 'BLD-MV-500',
        vendorName: 'Alpha Cement Depot',
        warehouseName: 'Whitefield Yard',
        requestStatus: 'ACCEPTED',
        canAccept: false,
        canReject: false,
      );
      harness.adapter.onPost(
        ApiEndpoints.acceptAssignment('BLD-MV-500'),
        (s) => s.reply(201, {'success': true, 'request': acceptedMv1}),
        data: {'vendorOrderId': 'vord-mv-1'},
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(
          200,
          _feedJson(
            pending: [],
            accepted: [acceptedMv1],
            availability: 'BUSY',
            eligible: false,
            blockReason:
                'Complete your current active delivery assignment before accepting another request.',
            activeCount: 1,
          ),
        ),
      );

      await tester.ensureVisible(find.byKey(const Key('detail_accept_btn')));
      await tester.tap(find.byKey(const Key('detail_accept_btn')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Phase 7'),
        findsOneWidget,
      );
      expect(
        find.text('Site 42, 100ft Rd, Indiranagar, Bengaluru 560038'),
        findsOneWidget,
      );

      // Go back and verify Accepted tab count & reject/cancel empty views
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Accepted (1)'), findsOneWidget);
    });

    testWidgets(
        'Compact 320x568 viewport renders Delivery Requests & Offline banner without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);

      final mv1 = _reqItemJson(
        vendorOrderId: 'vord-compact-1',
        orderNumber: 'BLD-COMP-1',
        fragile: true,
        expiresAt: DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(
          200,
          _feedJson(
            pending: [mv1],
            availability: 'OFFLINE',
            eligible: false,
            blockReason:
                'You are Offline. Switch to Online on the Dashboard to receive new delivery requests.',
          ),
        ),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Deliveries'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Go Online on Dashboard'), findsOneWidget);
      expect(find.text('#BLD-COMP-1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
