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
import 'package:buildora_delivery_partner/core/errors/app_exception.dart';
import 'package:buildora_delivery_partner/core/network/network_info.dart';
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/data/services/device_readiness_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:buildora_delivery_partner/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/domain/entities/delivery_request_entities.dart';
import 'package:buildora_delivery_partner/features/pickup/data/datasources/pickup_remote_datasource.dart';
import 'package:buildora_delivery_partner/features/pickup/data/services/pickup_navigation_service.dart';
import 'package:buildora_delivery_partner/features/pickup/presentation/providers/pickup_providers.dart';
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

class _FakeNavigationService extends PickupNavigationService {
  int navLaunchCalls = 0;
  int callVendorCalls = 0;
  DeliveryPickupInfo? lastNavTarget;
  bool shouldSucceed = true;
  final (double?, double?) coordsToReturn = (12.9081, 77.6245);

  _FakeNavigationService();

  @override
  Future<bool> launchPickupNavigation(DeliveryPickupInfo pickup) async {
    navLaunchCalls += 1;
    lastNavTarget = pickup;
    return shouldSucceed;
  }

  @override
  Future<bool> callVendorContact(String phone) async {
    callVendorCalls += 1;
    return shouldSucceed;
  }

  @override
  Future<(double?, double?)> readForegroundCoordinatesIfPermitted() async =>
      coordsToReturn;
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

Map<String, dynamic> _pickupAssignmentJson({
  String vendorOrderId = 'vord-p7-1',
  String orderNumber = 'BLD-P7-100',
  String warehouseName = 'Whitefield Yard',
  String orderStatus = 'READY_FOR_PICKUP',
  String shipmentStatus = 'ASSIGNED',
  String requestStatus = 'ACCEPTED',
  String? arrivedAtPickupAt,
  String? pickedUpAt,
  double? lat = 12.9698,
  double? lng = 77.7499,
  List<Map<String, dynamic>> pickupIssues = const [],
  String? cancellationReason,
}) {
  return {
    'vendorOrderId': vendorOrderId,
    'orderNumber': orderNumber,
    'parentOrderId': 'ord-$orderNumber',
    'vendorId': 'v1',
    'vendorName': 'Alpha Cement Depot',
    'orderStatus': orderStatus,
    'shipmentId': 'shp-$vendorOrderId',
    'shipmentStatus': shipmentStatus,
    'requestStatus': requestStatus,
    'canAccept': false,
    'canReject': false,
    'items': [
      {
        'productId': 'p1',
        'sku': 'CEM-OPC53',
        'name': 'Ultratech OPC 53 Cement',
        'brand': 'Ultratech',
        'unit': 'Bag',
        'quantity': 10,
        'variantName': '50 kg',
      },
      {
        'productId': 'p2',
        'sku': 'TIL-600',
        'name': 'Kajaria Vitrified Tiles',
        'brand': 'Kajaria',
        'unit': 'Box',
        'quantity': 5,
      },
    ],
    'productSummary': 'Ultratech OPC 53 Cement x10, Kajaria Vitrified Tiles x5',
    'packing': {
      'packageCount': 15,
      'bagCount': 10,
      'boxCount': 5,
      'totalWeightKg': 590,
      'dimensions': 'Standard Pallet',
      'fragileHandling': true,
      'loadingRequirements': 'Stack tiles flat on pallet',
    },
    'pickup': {
      'warehouseId': 'wh-wf-1',
      'warehouseName': warehouseName,
      'area': 'Whitefield, Bengaluru',
      'address': 'Plot 5, ITPL Main Rd, Whitefield, Bengaluru 560066',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560066',
      'latitude': lat,
      'longitude': lng,
      'contactPerson': 'Mahesh Bay Lead',
      'contactPhone': '9845099887',
      'contactMasked': false,
      'instructions': 'Dock 3 forklift entry',
      'arrivedAtPickupAt': arrivedAtPickupAt,
      'pickedUpAt': pickedUpAt,
    },
    'pickupVerification': {
      'otpRequired': false,
      'qrRequired': false,
      'geofenceConfigured': false,
      'geofenceRadiusMeters': null,
      'note':
          'Vendor pickup OTP and QR verification are not configured on backend; verification uses partner ownership and goods collection checklist.',
    },
    'pickupIssues': pickupIssues,
    'delivery': {
      'area': 'Indiranagar, Bengaluru 560038',
      'address': 'Site 42, 100ft Rd, Indiranagar, Bengaluru 560038',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560038',
      'contactName': 'Arjun',
      'maskedPhone': 'XXXXXX7777',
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
      'acceptedAt': '2026-12-02T10:06:00.000Z',
      'cancellationReason': cancellationReason,
    },
    'metrics': {
      'distanceKm': null,
      'estimatedMinutes': null,
      'partnerEarning': null,
      'partnerEarningConfigured': false,
    },
  };
}

Map<String, dynamic> _dashJson() => {
      'success': true,
      'data': {
        'partner': {
          'id': 'dp-701',
          'tenantId': AppConstants.defaultTenantId,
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
          'status': 'BUSY',
          'isOnline': true,
          'canGoOnline': true,
          'canGoOffline': false,
        },
        'todaySummary': {'date': '2026-12-02', 'assignedCount': 1},
        'deliverySummary': {'newAvailableCount': 0, 'activeCount': 1},
        'earnings': {'configured': false, 'currency': 'INR'},
        'performance': {'completedDeliveries': 4},
        'recentActivity': const [],
        'alerts': const [],
        'unreadNotificationsCount': 0,
      },
    };

Map<String, dynamic> _requestsFeedJson(Map<String, dynamic> item) => {
      'success': true,
      'data': {
        'pendingRequests': const [],
        'acceptedAssignments': [item],
        'rejectedRequests': const [],
        'expiredRequests': const [],
        'cancelledAssignments': const [],
        'meta': {
          'partnerAvailability': 'BUSY',
          'eligibleForNewRequests': false,
          'activeCount': 1,
          'rejectionReasonsSupported': false,
        },
      },
    };

Future<
    ({
      ProviderContainer container,
      DioAdapter adapter,
      _FakeSocket socket,
      _FakeNavigationService nav,
    })> _buildHarness() async {
  SharedPreferences.setMockInitialValues({
    AppConstants.prefOnboardingCompletedKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final storage = _MemStorage();
  final secure = SecureStorageService(storage: storage);
  final tokenStorage = TokenStorage(secure);

  final partnerMap = {
    'id': 'dp-701',
    'tenantId': AppConstants.defaultTenantId,
    'fullName': 'Ramesh Kumar',
    'phone': '9876543210',
    'city': 'Bengaluru',
    'state': 'Karnataka',
    'pincode': '560058',
    'role': 'DELIVERY_PARTNER',
    'status': 'APPROVED',
    'kycStatus': 'APPROVED',
    'availabilityStatus': 'BUSY',
    'isPhoneVerified': true,
    'termsAccepted': true,
  };
  await tokenStorage.saveSession(
    accessToken: 'dp-jwt-p7',
    refreshToken: 'dp-rf-p7',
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
      'accountStatus': 'APPROVED',
      'partner': partnerMap,
    }),
  );
  adapter.onGet(ApiEndpoints.dashboard, (s) => s.reply(200, _dashJson()));

  final socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));
  final nav = _FakeNavigationService();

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
      pickupNavigationServiceProvider.overrideWithValue(nav),
      socketServiceProvider.overrideWithValue(socket),
      splashMinDurationProvider
          .overrideWithValue(const Duration(milliseconds: 50)),
    ],
  );

  return (container: container, adapter: adapter, socket: socket, nav: nav);
}

void main() {
  group('Phase 7 – Security, Navigation URI & Evidence Validation', () {
    test('RouteGuards blocks unapproved & suspended partners from /pickup', () {
      const kycPending = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-701',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'KYC_PENDING',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.pickup,
          authState: kycPending,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );

      const suspended = AuthSessionState(
        status: AuthStatus.suspended,
        partnerId: 'dp-701',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'SUSPENDED',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.pickup,
          authState: suspended,
          onboardingCompleted: true,
        ),
        RoutePaths.accountStatus,
      );
    });

    test(
        'Navigation URI builder uses verified coordinates when present & address safely otherwise',
        () {
      const nav = PickupNavigationService();
      const withCoords = DeliveryPickupInfo(
        warehouseId: 'w1',
        warehouseName: 'Yard 1',
        area: 'Whitefield',
        address: 'ITPL Rd, Whitefield',
        latitude: 12.9698,
        longitude: 77.7499,
      );
      final uriCoords = nav.buildNavigationUri(withCoords);
      expect(uriCoords.toString(), contains('12.9698,77.7499'));

      const noCoords = DeliveryPickupInfo(
        warehouseId: 'w2',
        warehouseName: 'Yard 2',
        area: 'Peenya',
        address: 'Peenya Industrial Area, Bengaluru',
      );
      final uriAddr = nav.buildNavigationUri(noCoords);
      expect(uriAddr.toString(), contains('Peenya'));
      expect(noCoords.hasValidCoordinates, isFalse);
    });

    test(
        'Evidence upload rejects empty, >5MB, & invalid extension files before API call',
        () async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);

      final ds = harness.container.read(pickupRemoteDataSourceProvider);
      await expectLater(
        ds.uploadPickupEvidence(
          orderNumber: 'BLD-1',
          vendorOrderId: 'vord-1',
          bytes: const [],
          fileName: 'empty.jpg',
        ),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        ds.uploadPickupEvidence(
          orderNumber: 'BLD-1',
          vendorOrderId: 'vord-1',
          bytes:
              List<int>.filled(PickupRemoteDataSource.maxEvidenceBytes + 1, 1),
          fileName: 'huge.jpg',
        ),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        ds.uploadPickupEvidence(
          orderNumber: 'BLD-1',
          vendorOrderId: 'vord-1',
          bytes: const [1, 2, 3, 4],
          fileName: 'script.exe',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group(
      'Phase 7 – Arrival, Checklist, Issue Reporting, Confirm & Failure Guards',
      () {
    test(
        'Checklist gate, duplicate pickup guard, 409/cancelled error handling, Socket reconnect & logout',
        () async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      final initial = _pickupAssignmentJson();
      harness.adapter.onGet(
        ApiEndpoints.activeAssignments,
        (s) => s.reply(200, {
          'success': true,
          'count': 1,
          'data': [initial]
        }),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vord-p7-1'),
        (s) => s.reply(200, {'success': true, 'data': initial}),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _requestsFeedJson(initial)),
      );

      final ctrl = harness.container.read(pickupControllerProvider.notifier);
      await ctrl.initialize();
      expect(harness.socket.connectCalls, 1);

      // Cannot confirm pickup before completing checklist
      final premature = await ctrl.confirmPickup();
      expect(premature, isFalse);
      expect(
        harness.container.read(pickupControllerProvider).actionErrorMessage,
        contains('verify every ordered item'),
      );

      // Arrive at pickup
      final arrivedItem = _pickupAssignmentJson(
        arrivedAtPickupAt: '2026-12-02T10:15:00.000Z',
      );
      harness.adapter.onPost(
        ApiEndpoints.arrivePickupAssignment('BLD-P7-100'),
        (s) => s.reply(201, {'success': true, 'request': arrivedItem}),
        data: Matchers.any,
      );
      final arrivedOk = await ctrl.markArrived();
      expect(arrivedOk, isTrue);
      expect(
        harness.container
            .read(pickupControllerProvider)
            .assignment!
            .pickup
            .arrivedAtPickupAt,
        isNotNull,
      );

      // Check all items + package count
      for (final it in arrivedItem['items'] as List) {
        ctrl.toggleChecklistItem((it as Map)['sku'].toString());
      }
      ctrl.togglePackageCountVerified();
      expect(
        harness.container.read(pickupControllerProvider).isChecklistComplete,
        isTrue,
      );

      // Network / 409 failure must NOT mark local pickup confirmed
      harness.adapter.onPost(
        ApiEndpoints.pickupAssignment('BLD-P7-100'),
        (s) => s
            .reply(409, {'message': 'Assignment was cancelled before pickup.'}),
        data: Matchers.any,
      );
      final failedPickup = await ctrl.confirmPickup();
      expect(failedPickup, isFalse);
      expect(
        harness.container.read(pickupControllerProvider).assignment!.isPickedUp,
        isFalse,
      );

      // Valid confirmation succeeds cleanly & prevents duplicate concurrent POST
      var pickupCalls = 0;
      final pickedUpItem = _pickupAssignmentJson(
        orderStatus: 'PICKED_UP',
        shipmentStatus: 'PICKED_UP',
        arrivedAtPickupAt: '2026-12-02T10:15:00.000Z',
        pickedUpAt: '2026-12-02T10:20:00.000Z',
      );
      harness.adapter.onPost(
        ApiEndpoints.pickupAssignment('BLD-P7-100'),
        (s) {
          pickupCalls += 1;
          s.reply(
            201,
            {'success': true, 'request': pickedUpItem},
            delay: const Duration(milliseconds: 50),
          );
        },
        data: Matchers.any,
      );

      final f1 = ctrl.confirmPickup(note: 'All sealed cleanly');
      final f2 = ctrl.confirmPickup(note: 'Duplicate click');
      final res = await Future.wait([f1, f2]);
      expect(res, [true, false]);
      expect(pickupCalls, 1);
      expect(
        harness.container.read(pickupControllerProvider).assignment!.isPickedUp,
        isTrue,
      );

      // Socket disconnect -> reconnect triggers refresh
      final cancelledRemote = _pickupAssignmentJson(
        orderStatus: 'CANCELLED',
        shipmentStatus: 'CANCELLED',
        requestStatus: 'CANCELLED',
        cancellationReason: 'Admin cancelled',
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vord-p7-1'),
        (s) => s.reply(200, {'success': true, 'data': cancelledRemote}),
      );
      harness.socket.setState(SocketConnectionState.disconnected);
      await Future<void>.delayed(Duration.zero);
      harness.socket.setState(SocketConnectionState.connected);
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final pSt = harness.container.read(pickupControllerProvider);
        if (!pSt.isRefreshing &&
            pSt.assignment?.requestStatus == DeliveryRequestStatus.cancelled) {
          break;
        }
      }
      expect(
        harness.container
            .read(pickupControllerProvider)
            .assignment!
            .requestStatus,
        DeliveryRequestStatus.cancelled,
      );

      // Logout clears pickup state & disconnects socket
      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (s) => s.reply(200, {'success': true}),
        data: Matchers.any,
      );
      await harness.container.read(authSessionProvider.notifier).logout();
      expect(
          harness.container.read(pickupControllerProvider).assignment, isNull);
      expect(harness.socket.disconnectCalls, greaterThanOrEqualTo(1));
    });
  });

  group(
      'Phase 7 – End-to-End UI Navigation, Issue Report, Confirm & Compact 320px',
      () {
    testWidgets(
        'Deliveries -> Detail -> Start Pickup -> Navigate -> Arrive -> Report Issue -> Checklist -> Confirm Pickup',
        (tester) async {
      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);

      final item = _pickupAssignmentJson();
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _requestsFeedJson(item)),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vord-p7-1'),
        (s) => s.reply(200, {'success': true, 'data': item}),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // Open Deliveries -> Accepted tab -> Request Detail -> Start Vendor Pickup
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Deliveries'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('requests_tab_accepted')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('request_card_vord-p7-1')));
      await tester.pumpAndSettle();

      await tester
          .ensureVisible(find.byKey(const Key('detail_start_pickup_btn')));
      await tester.tap(find.byKey(const Key('detail_start_pickup_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Whitefield Yard'), findsOneWidget);
      expect(find.text('Pickup OTP: Not Configured'), findsOneWidget);
      expect(find.text('Pickup QR: Not Configured'), findsOneWidget);

      // Navigate launches external map helper cleanly
      await tester.ensureVisible(find.byKey(const Key('pickup_navigate_btn')));
      await tester.tap(find.byKey(const Key('pickup_navigate_btn')));
      await tester.pumpAndSettle();
      expect(harness.nav.navLaunchCalls, 1);

      // Arrived at Pickup
      final arrivedItem = _pickupAssignmentJson(
        arrivedAtPickupAt: '2026-12-02T10:15:00.000Z',
      );
      harness.adapter.onPost(
        ApiEndpoints.arrivePickupAssignment('BLD-P7-100'),
        (s) => s.reply(201, {'success': true, 'request': arrivedItem}),
        data: Matchers.any,
      );
      await tester.ensureVisible(find.byKey(const Key('pickup_arrived_btn')));
      await tester.tap(find.byKey(const Key('pickup_arrived_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Arrived Confirmed'), findsOneWidget);

      // Report Pickup Issue sheet
      final withIssue = _pickupAssignmentJson(
        arrivedAtPickupAt: '2026-12-02T10:15:00.000Z',
        pickupIssues: [
          {
            'ticketId': 'tkt-1',
            'ticketNumber': 'PKP-2026-1122',
            'category': 'DAMAGED_PACKAGING',
            'description': 'Corner chipped on 1 tile carton',
            'status': 'OPEN',
            'evidenceFileNames': const [],
            'createdAt': '2026-12-02T10:16:00.000Z',
          }
        ],
      );
      harness.adapter.onPost(
        ApiEndpoints.pickupIssueAssignment('BLD-P7-100'),
        (s) => s.reply(201, {'success': true, 'request': withIssue}),
        data: Matchers.any,
      );

      await tester.dragUntilVisible(
        find.byKey(const Key('pickup_report_issue_btn')),
        find.byType(ListView),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pickup_report_issue_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('pickup_issue_desc_input')),
        'Corner chipped on 1 tile carton',
      );
      await tester.tap(find.byKey(const Key('pickup_issue_submit_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('PKP-2026-1122'), findsOneWidget);

      // Check off items + package count -> Confirm Pickup dialog -> PICKED_UP
      for (final k in const [
        'pickup_item_check_CEM-OPC53',
        'pickup_item_check_TIL-600',
        'pickup_package_count_check',
      ]) {
        await tester.ensureVisible(find.byKey(Key(k)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key(k)));
        await tester.pumpAndSettle();
      }

      final pickedUpItem = _pickupAssignmentJson(
        orderStatus: 'PICKED_UP',
        shipmentStatus: 'PICKED_UP',
        arrivedAtPickupAt: '2026-12-02T10:15:00.000Z',
        pickedUpAt: '2026-12-02T10:20:00.000Z',
        pickupIssues: withIssue['pickupIssues'] as List<Map<String, dynamic>>,
      );
      harness.adapter.onPost(
        ApiEndpoints.pickupAssignment('BLD-P7-100'),
        (s) => s.reply(201, {'success': true, 'request': pickedUpItem}),
        data: Matchers.any,
      );

      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('pickup_confirm_btn'))),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('pickup_confirm_btn')),
        find.byType(ListView),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pickup_confirm_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Goods Collection?'), findsOneWidget);
      await tester.tap(find.text('Confirm Pickup'));
      await tester.pumpAndSettle();

      expect(find.text('Goods Collected (PICKED_UP)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Compact 320x568 viewport renders PickupScreen without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await _buildHarness();
      addTearDown(harness.container.dispose);

      final item = _pickupAssignmentJson(lat: null, lng: null);
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequests,
        (s) => s.reply(200, _requestsFeedJson(item)),
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vord-p7-1'),
        (s) => s.reply(200, {'success': true, 'data': item}),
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
      await tester
          .ensureVisible(find.byKey(const Key('requests_tab_accepted')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('requests_tab_accepted')));
      await tester.pumpAndSettle();
      await tester
          .ensureVisible(find.byKey(const Key('request_card_vord-p7-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('request_card_vord-p7-1')));
      await tester.pumpAndSettle();
      await tester
          .ensureVisible(find.byKey(const Key('detail_start_pickup_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('detail_start_pickup_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Vendor Pickup'), findsOneWidget);
      expect(find.text('Whitefield Yard'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
