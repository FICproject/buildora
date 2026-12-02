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
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _InMemorySecureStorage implements FlutterSecureStorage {
  final Map<String, String> store = {};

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
      store.remove(key);
    } else {
      store[key] = value;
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
      store[key];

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
    store.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeNetworkInfo extends NetworkInfo {
  @override
  Future<bool> get isConnected async => true;

  @override
  Stream<bool> get onConnectivityChanged => Stream<bool>.value(true);
}

class _FakeDeviceReadinessService extends DeviceReadinessService {
  DeviceReadinessSnapshot current;
  DeviceReadinessSnapshot afterRequest;
  bool openedAppSettings = false;
  bool openedLocSettings = false;

  _FakeDeviceReadinessService({
    required this.current,
    DeviceReadinessSnapshot? afterRequest,
  })  : afterRequest = afterRequest ?? current,
        super(NetworkInfo());

  @override
  Future<DeviceReadinessSnapshot> checkReadiness() async => current;

  @override
  Future<DeviceReadinessSnapshot> requestLocationPermission() async {
    current = afterRequest;
    return current;
  }

  @override
  Future<bool> openDeviceAppSettings() async {
    openedAppSettings = true;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocSettings = true;
    return true;
  }
}

class _FakeSocketService extends SocketService {
  final StreamController<SocketConnectionState> _ctrl =
      StreamController<SocketConnectionState>.broadcast();
  final Map<String, List<SocketEventHandler>> _handlers = {};
  SocketConnectionState _state = SocketConnectionState.disconnected;
  int connectCalls = 0;
  int disconnectCalls = 0;

  _FakeSocketService(super.config);

  @override
  SocketConnectionState get currentState => _state;

  @override
  Stream<SocketConnectionState> get stateStream => _ctrl.stream;

  @override
  void connect({required String authToken}) {
    connectCalls++;
    setState(SocketConnectionState.connected);
  }

  @override
  void disconnect() {
    disconnectCalls++;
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

  void emitMockEvent(String event, dynamic payload) {
    for (final h
        in List<SocketEventHandler>.from(_handlers[event] ?? const [])) {
      h(payload);
    }
  }

  @override
  void dispose() {
    _ctrl.close();
  }
}

Map<String, dynamic> _dashboardJson({
  String partnerId = 'dp-501',
  String fullName = 'Ramesh Kumar',
  String accountStatus = 'APPROVED',
  String kycStatus = 'APPROVED',
  String availabilityStatus = 'OFFLINE',
  bool isOnline = false,
  bool canGoOnline = true,
  bool canGoOffline = false,
  String? blockedReason,
  int todayAssigned = 2,
  int todayCompleted = 1,
  int todayPending = 1,
  int activeCount = 1,
  int completedCount = 4,
  int newAvailableCount = 3,
  int unreadNotificationsCount = 2,
  bool includeActiveSummary = false,
  bool includeActivityAndAlerts = true,
}) {
  return {
    'success': true,
    'data': {
      'partner': {
        'id': partnerId,
        'tenantId': AppConstants.defaultTenantId,
        'fullName': fullName,
        'phone': '9876543210',
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'pincode': '560058',
        'status': accountStatus,
        'kycStatus': kycStatus,
        'profilePhotoPath': null,
        'vehicleType': 'TATA_ACE',
        'vehicleLabel': 'Tata Ace',
        'vehicleNumber': 'KA01AB1234',
        'maxWeightKg': 1000,
      },
      'availability': {
        'status': availabilityStatus,
        'isOnline': isOnline,
        'canGoOnline': canGoOnline,
        'canGoOffline': canGoOffline,
        'blockedReason': blockedReason,
        'updatedAt': '2026-12-02T10:00:00.000Z',
      },
      'todaySummary': {
        'date': '2026-12-02',
        'assignedCount': todayAssigned,
        'activeCount': todayPending,
        'completedCount': todayCompleted,
        'pendingCount': todayPending,
        'failedOrCancelledCount': 0,
      },
      'deliverySummary': {
        'newAvailableCount': newAvailableCount,
        'activeCount': activeCount,
        'completedCount': completedCount,
        'failedOrCancelledCount': 0,
        'totalAssignedCount': activeCount + completedCount,
      },
      'activeDeliverySummary': includeActiveSummary
          ? {
              'vendorOrderId': 'vord-100-v1',
              'orderNumber': 'BLD-2026-100',
              'status': 'OUT_FOR_DELIVERY',
              'pickupWarehouseName': 'Peenya Cement Depot',
              'pickupArea': 'Peenya, Bengaluru',
              'dropArea': 'Indiranagar, Bengaluru',
              'packageCount': 12,
              'totalWeightKg': 600,
              'updatedAt': '2026-12-02T09:50:00.000Z',
            }
          : null,
      'earnings': {
        'configured': false,
        'currency': 'INR',
        'todayEarnings': null,
        'weeklyEarnings': null,
        'availableBalance': null,
        'settlementStatus': null,
        'unavailableReason':
            'Earnings & settlement ledger will be enabled in Phase 11.',
      },
      'performance': {
        'completedDeliveries': completedCount,
        'deliverySuccessRate': completedCount > 0 ? 100.0 : null,
        'acceptanceRate': null,
        'customerRating': null,
      },
      'recentActivity': includeActivityAndAlerts
          ? [
              {
                'shipmentId': 'ship-1',
                'vendorOrderId': 'vord-99-v1',
                'orderNumber': 'BLD-2026-099',
                'status': 'DELIVERED',
                'pickupWarehouseName': 'Yeshwanthpur Hardware Hub',
                'dropArea': 'Malleshwaram, Bengaluru',
                'packageCount': 5,
                'totalWeightKg': 120,
                'updatedAt': '2026-12-02T08:30:00.000Z',
              }
            ]
          : [],
      'alerts': includeActivityAndAlerts
          ? [
              {
                'id': 'notif-1',
                'type': 'ACCOUNT',
                'title': 'KYC Approved',
                'message':
                    'You are cleared to go Online for construction deliveries.',
                'severity': 'SUCCESS',
                'read': false,
                'createdAt': '2026-12-02T08:00:00.000Z',
              }
            ]
          : [],
      'unreadNotificationsCount': unreadNotificationsCount,
      'syncedAt': '2026-12-02T10:05:00.000Z',
    },
  };
}

void main() {
  const testConfig = AppConfig(
    env: AppEnvironment.development,
    appName: AppConstants.appDisplayName,
    apiBaseUrl: 'http://localhost:3000/api/v1',
    tenantId: AppConstants.defaultTenantId,
    firebaseConfigured: false,
    enableDebugLogs: false,
  );

  Future<
      ({
        ProviderContainer container,
        DioAdapter adapter,
        _FakeDeviceReadinessService readiness,
        _FakeSocketService socket,
        TokenStorage tokenStorage,
      })> buildHarness({
    String partnerStatus = 'APPROVED',
    String kycStatus = 'APPROVED',
    String partnerId = 'dp-501',
    DeviceReadinessSnapshot initialReadiness = const DeviceReadinessSnapshot(
      networkConnected: true,
      locationServiceEnabled: true,
      locationPermissionGranted: true,
      notificationPermissionGranted: true,
    ),
    DeviceReadinessSnapshot? afterLocationRequest,
  }) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final memStorage = _InMemorySecureStorage();
    final secure = SecureStorageService(storage: memStorage);
    final tokenStorage = TokenStorage(secure);

    final sessionPartner = {
      'id': partnerId,
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Ramesh Kumar',
      'phone': '9876543210',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560058',
      'role': 'DELIVERY_PARTNER',
      'status': partnerStatus,
      'kycStatus': kycStatus,
      'isPhoneVerified': true,
      'termsAccepted': true,
    };

    await tokenStorage.saveSession(
      accessToken: 'dp-jwt-phase5',
      refreshToken: 'dp-rf-phase5',
      profileJson: jsonEncode(sessionPartner),
    );

    final dio = Dio(BaseOptions(baseUrl: testConfig.apiBaseUrl));
    final adapter = DioAdapter(dio: dio);
    final apiClient = ApiClient(
      config: testConfig,
      tokenStorage: tokenStorage,
      customDio: dio,
    );
    final readiness = _FakeDeviceReadinessService(
      current: initialReadiness,
      afterRequest: afterLocationRequest,
    );
    final socket = _FakeSocketService(SocketConfig.fromAppConfig(testConfig));

    adapter.onGet(
      ApiEndpoints.authSession,
      (server) => server.reply(200, {
        'authenticated': true,
        'role': 'DELIVERY_PARTNER',
        'accountStatus': partnerStatus,
        'partner': sessionPartner,
      }),
    );

    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(testConfig),
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(secure),
        apiClientProvider.overrideWithValue(apiClient),
        networkInfoProvider.overrideWithValue(_FakeNetworkInfo()),
        connectivityStreamProvider
            .overrideWith((ref) => Stream<bool>.value(true)),
        deviceReadinessServiceProvider.overrideWithValue(readiness),
        socketServiceProvider.overrideWithValue(socket),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 50)),
      ],
    );

    return (
      container: container,
      adapter: adapter,
      readiness: readiness,
      socket: socket,
      tokenStorage: tokenStorage,
    );
  }

  group('Phase 5 – Dashboard Access Control & Security', () {
    test(
        'RouteGuards blocks unapproved, suspended, and inactive accounts from /dashboard',
        () {
      const kycPending = AuthSessionState(
        status: AuthStatus.pendingVerification,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'KYC_PENDING',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.dashboard,
          authState: kycPending,
          onboardingCompleted: true,
        ),
        RoutePaths.kyc,
      );

      const inactive = AuthSessionState(
        status: AuthStatus.suspended,
        partnerId: 'dp-1',
        role: 'DELIVERY_PARTNER',
        accountStatus: 'INACTIVE',
      );
      expect(
        RouteGuards.evaluateRedirect(
          matchedPath: RoutePaths.dashboard,
          authState: inactive,
          onboardingCompleted: true,
        ),
        RoutePaths.accountStatus,
      );
    });

    test(
        'Rejects cross-partner mismatched dashboard payload & blocks unapproved availability change',
        () async {
      final harness = await buildHarness(partnerId: 'dp-501');
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      // Server mistakenly returns another partner's ID -> rejected locally
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, _dashboardJson(partnerId: 'dp-OTHER')),
      );

      final ctrl = harness.container.read(dashboardControllerProvider.notifier);
      await ctrl.initialize();
      final state = harness.container.read(dashboardControllerProvider);
      expect(state.snapshot, isNull);
      expect(state.errorMessage, contains('Session mismatch'));

      // Unapproved partner cannot toggle availability
      final ok = await ctrl.toggleAvailability(true);
      expect(ok, isFalse);
    });
  });

  group('Phase 5 – Availability, Active Delivery Lock & Socket Sync', () {
    test(
        'Online/Offline transitions wait for backend confirmation, prevent duplicates & handle 409 lock',
        () async {
      final harness = await buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, _dashboardJson()),
      );

      final ctrl = harness.container.read(dashboardControllerProvider.notifier);
      await ctrl.initialize();
      expect(harness.socket.connectCalls, 1);

      // Network failure must NOT flip switch optimistically to Online
      harness.adapter.onPatch(
        ApiEndpoints.availability,
        (server) =>
            server.reply(500, {'message': 'Availability service error'}),
        data: {'online': true, 'locationReady': true},
      );
      final failedOnline = await ctrl.toggleAvailability(true);
      expect(failedOnline, isFalse);
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot!
            .availability
            .isOnline,
        isFalse,
      );
      expect(
        harness.container.read(dashboardControllerProvider).availabilityError,
        isNotNull,
      );

      // Confirmed Online transition
      final onlineDash = _dashboardJson(
        availabilityStatus: 'ONLINE',
        isOnline: true,
        canGoOffline: true,
      );
      harness.adapter.onPatch(
        ApiEndpoints.availability,
        (server) => server.reply(200, {
          'success': true,
          'data': onlineDash['data']['availability'],
          'dashboard': onlineDash['data'],
        }),
        data: {'online': true, 'locationReady': true},
      );
      final wentOnline = await ctrl.toggleAvailability(true);
      expect(wentOnline, isTrue);
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot!
            .availability
            .status,
        PartnerAvailabilityStatus.online,
      );

      // Active delivery 409 Conflict blocks going Offline
      harness.adapter.onPatch(
        ApiEndpoints.availability,
        (server) => server.reply(409, {
          'message':
              'Cannot go offline while 1 active delivery is in progress.',
        }),
        data: {'online': false, 'locationReady': false},
      );
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(
          200,
          _dashboardJson(
            availabilityStatus: 'BUSY',
            isOnline: true,
            canGoOffline: false,
            blockedReason:
                'Cannot go offline while 1 active delivery is in progress.',
            includeActiveSummary: true,
          ),
        ),
      );

      final blockedOffline = await ctrl.toggleAvailability(false);
      expect(blockedOffline, isFalse);
      final afterConflict = harness.container.read(dashboardControllerProvider);
      expect(afterConflict.availabilityError, contains('active delivery'));
      expect(afterConflict.snapshot!.availability.isOnline, isTrue);
      expect(
        afterConflict.snapshot!.availability.status,
        PartnerAvailabilityStatus.busy,
      );

      // Socket.IO event for different partner is ignored; event for own partner updates state
      harness.socket.emitMockEvent('delivery_partner.availability.updated', {
        'partnerId': 'dp-OTHER',
        'availabilityStatus': 'OFFLINE',
        'isOnline': false,
      });
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot!
            .availability
            .isOnline,
        isTrue,
      );

      harness.socket.emitMockEvent('delivery_partner.availability.updated', {
        'partnerId': 'dp-501',
        'availabilityStatus': 'ONLINE',
        'isOnline': true,
        'activeCount': 0,
        'updatedAt': '2026-12-02T10:15:00.000Z',
      });
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot!
            .availability
            .status,
        PartnerAvailabilityStatus.online,
      );

      // Socket disconnect -> reconnect triggers stale-state recovery refresh
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(
          200,
          _dashboardJson(
            availabilityStatus: 'ONLINE',
            isOnline: true,
            canGoOffline: true,
            completedCount: 5,
          ),
        ),
      );
      harness.socket.setState(SocketConnectionState.disconnected);
      await Future<void>.delayed(Duration.zero);
      harness.socket.setState(SocketConnectionState.connected);
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final dash = harness.container.read(dashboardControllerProvider);
        if (!dash.isRefreshing &&
            dash.snapshot?.performance.completedDeliveries == 5) {
          break;
        }
      }
      expect(
        harness.container
            .read(dashboardControllerProvider)
            .snapshot!
            .performance
            .completedDeliveries,
        5,
      );

      // Logout clears dashboard state & disconnects socket
      harness.adapter.onPost(
        ApiEndpoints.authLogout,
        (server) => server.reply(200, {'success': true}),
        data: Matchers.any,
      );
      await harness.container.read(authSessionProvider.notifier).logout();
      expect(
          harness.container.read(dashboardControllerProvider).snapshot, isNull);
      expect(harness.socket.disconnectCalls, greaterThanOrEqualTo(1));
    });

    test(
        'Location permission denied & disabled GPS block Online transition cleanly',
        () async {
      final harness = await buildHarness(
        initialReadiness: const DeviceReadinessSnapshot(
          networkConnected: true,
          locationServiceEnabled: false,
          locationPermissionGranted: false,
          locationPermissionPermanentlyDenied: true,
        ),
      );
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, _dashboardJson()),
      );

      final ctrl = harness.container.read(dashboardControllerProvider.notifier);
      await ctrl.initialize();

      final blocked = await ctrl.toggleAvailability(true);
      expect(blocked, isFalse);
      expect(
        harness.container.read(dashboardControllerProvider).availabilityError,
        contains('permanently denied'),
      );
    });

    test(
        'Duplicate availability toggle requests are ignored while a request is in flight',
        () async {
      final harness = await buildHarness();
      addTearDown(harness.container.dispose);
      await harness.container
          .read(authSessionProvider.notifier)
          .restoreSession();

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(200, _dashboardJson()),
      );

      final ctrl = harness.container.read(dashboardControllerProvider.notifier);
      await ctrl.initialize();

      var patchCount = 0;
      final onlineDash = _dashboardJson(
        availabilityStatus: 'ONLINE',
        isOnline: true,
        canGoOffline: true,
      );
      harness.adapter.onPatch(
        ApiEndpoints.availability,
        (server) {
          patchCount += 1;
          server.reply(
            200,
            {
              'success': true,
              'data': onlineDash['data']['availability'],
              'dashboard': onlineDash['data'],
            },
            delay: const Duration(milliseconds: 50),
          );
        },
        data: {'online': true, 'locationReady': true},
      );

      final f1 = ctrl.toggleAvailability(true);
      final f2 = ctrl.toggleAvailability(true);
      final results = await Future.wait([f1, f2]);
      expect(results, [true, false]);
      expect(patchCount, 1);
    });
  });

  group(
      'Phase 5 – Dashboard Widget Rendering, Error/Empty States & Compact Viewport',
      () {
    testWidgets(
        'Approved partner sees real KPIs, Phase 11 earnings notice, error retry & Online toggle confirmation',
        (tester) async {
      final harness = await buildHarness();
      addTearDown(harness.container.dispose);

      // Initial API error -> displays Retry, then succeeds on Retry
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(500, {'message': 'Dashboard unavailable'}),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('Unable to Load Dashboard'), findsOneWidget);

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(
          200,
          _dashboardJson(
            includeActiveSummary: true,
            includeActivityAndAlerts: true,
          ),
        ),
      );

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Ramesh Kumar'), findsOneWidget);
      expect(find.text('Shift Availability'), findsOneWidget);
      expect(find.text('OFFLINE'), findsOneWidget);
      expect(find.text('Active Delivery • #BLD-2026-100'), findsOneWidget);
      expect(
        find.text('Earnings & settlement ledger will be enabled in Phase 11.'),
        findsOneWidget,
      );
      expect(find.text('Not configured'), findsOneWidget);
      expect(find.text('#BLD-2026-099'), findsOneWidget);
      expect(find.text('KYC Approved'), findsOneWidget);
      expect(find.text('2'), findsWidgets); // unread badge & today assigned

      // Toggle Online switch -> confirmed by backend
      final onlineDash = _dashboardJson(
        availabilityStatus: 'ONLINE',
        isOnline: true,
        canGoOffline: true,
        includeActiveSummary: false,
      );
      harness.adapter.onPatch(
        ApiEndpoints.availability,
        (server) => server.reply(200, {
          'success': true,
          'data': onlineDash['data']['availability'],
          'dashboard': onlineDash['data'],
        }),
        data: {'online': true, 'locationReady': true},
      );

      await tester.ensureVisible(
          find.byKey(const Key('dashboard_availability_switch')));
      await tester.tap(find.byKey(const Key('dashboard_availability_switch')));
      await tester.pumpAndSettle();

      expect(find.text('ONLINE'), findsOneWidget);
      expect(
        find.text('You are now Online and eligible for dispatch.'),
        findsOneWidget,
      );

      // App resume lifecycle refreshes dashboard from backend
      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) => server.reply(
          200,
          _dashboardJson(
            availabilityStatus: 'ONLINE',
            isOnline: true,
            canGoOffline: true,
            completedCount: 6,
            includeActivityAndAlerts: false,
          ),
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No deliveries assigned yet'),
        findsOneWidget,
      );
      expect(
        find.text('No account or dispatch alerts right now.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Compact 320x568 viewport renders Dashboard & Availability without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = await buildHarness();
      addTearDown(harness.container.dispose);

      harness.adapter.onGet(
        ApiEndpoints.dashboard,
        (server) =>
            server.reply(200, _dashboardJson(includeActiveSummary: true)),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('Shift Availability'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
