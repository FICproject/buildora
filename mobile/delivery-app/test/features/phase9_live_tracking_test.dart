import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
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
import 'package:buildora_delivery_partner/features/customer_delivery/presentation/providers/customer_delivery_providers.dart';
import 'package:buildora_delivery_partner/features/dashboard/data/services/device_readiness_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:buildora_delivery_partner/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/domain/entities/delivery_request_entities.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/presentation/providers/delivery_requests_providers.dart';
import 'package:buildora_delivery_partner/features/live_tracking/data/services/gps_stream_service.dart';
import 'package:buildora_delivery_partner/features/live_tracking/domain/entities/live_tracking_entities.dart';
import 'package:buildora_delivery_partner/features/live_tracking/presentation/providers/live_tracking_providers.dart';
import 'package:buildora_delivery_partner/features/live_tracking/presentation/screens/live_map_screen.dart';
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

class _FakeSocket extends SocketService {
  _FakeSocket(super.config);

  @override
  void connect({required String authToken}) {}

  @override
  void disconnect() {}
}

class _FakeNavService extends PickupNavigationService {
  int pickupNavCalls = 0;
  int destNavCalls = 0;

  @override
  Future<bool> launchPickupNavigation(DeliveryPickupInfo pickup) async {
    pickupNavCalls += 1;
    return true;
  }

  @override
  Future<bool> launchDestinationNavigation(
    DeliveryDestinationInfo destination,
  ) async {
    destNavCalls += 1;
    return true;
  }
}

class _FakeGpsStreamService extends GpsStreamService {
  GpsPermissionStatus permStatus;
  LiveLocationFix? initialFix;
  final StreamController<LiveLocationFix> controller =
      StreamController<LiveLocationFix>.broadcast();
  double nextDistanceMeters = 100.0;
  int locSettingsOpened = 0;
  int appSettingsOpened = 0;

  _FakeGpsStreamService({
    this.permStatus = GpsPermissionStatus.grantedForeground,
    LiveLocationFix? fix,
  }) : initialFix = fix;

  @override
  Future<GpsPermissionStatus> checkPermissionStatus() async => permStatus;

  @override
  Future<GpsPermissionStatus> requestForegroundPermission() async {
    permStatus = GpsPermissionStatus.grantedForeground;
    return permStatus;
  }

  @override
  Future<GpsPermissionStatus> requestBackgroundPermissionIfEligible() async {
    permStatus = GpsPermissionStatus.grantedBackground;
    return permStatus;
  }

  @override
  Future<LiveLocationFix?> getCurrentFix({
    LocationAccuracy accuracy = LocationAccuracy.medium,
  }) async =>
      initialFix;

  @override
  Stream<LiveLocationFix> watchPositionStream({
    required LocationAccuracy accuracy,
    required int distanceFilterMeters,
    required bool allowBackgroundForegroundService,
  }) =>
      controller.stream;

  @override
  double distanceBetweenMeters(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) =>
      nextDistanceMeters;

  @override
  Future<bool> openLocationSettings() async {
    locSettingsOpened += 1;
    return true;
  }

  @override
  Future<bool> openDeviceAppSettings() async {
    appSettingsOpened += 1;
    return true;
  }

  Future<void> disposeStream() => controller.close();
}

Map<String, dynamic> _trackingAssignmentJson({
  String vendorOrderId = 'vo-p9-1',
  String orderNumber = 'BLD-P9-100',
  String shipmentStatus = 'OUT_FOR_DELIVERY',
  String orderStatus = 'OUT_FOR_DELIVERY',
  String requestStatus = 'ACCEPTED',
  double? pickupLat = 12.9081,
  double? pickupLng = 77.6245,
  double? destLat = 12.9121,
  double? destLng = 77.6446,
}) {
  return {
    'vendorOrderId': vendorOrderId,
    'orderNumber': orderNumber,
    'parentOrderId': 'ord-$orderNumber',
    'vendorId': 'vend-1',
    'vendorName': 'Bommanahalli Steel & Cement',
    'orderStatus': orderStatus,
    'shipmentId': 'shp-$vendorOrderId',
    'shipmentStatus': shipmentStatus,
    'requestStatus': requestStatus,
    'items': [
      {
        'productId': 'p1',
        'sku': 'CEM-53',
        'name': 'Ultratech OPC 53',
        'unit': 'Bag',
        'quantity': 5,
      },
    ],
    'packing': {'packageCount': 5, 'totalWeightKg': 250},
    'pickup': {
      'warehouseId': 'wh-1',
      'warehouseName': 'Bommanahalli Main Yard',
      'area': 'Bommanahalli, Bengaluru',
      'address': 'Plot 8, Hosur Rd, Bommanahalli, Bengaluru',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560068',
      'latitude': pickupLat,
      'longitude': pickupLng,
      'instructions': 'Dock 2 entry',
    },
    'delivery': {
      'area': 'HSR Layout, Bengaluru',
      'address': 'Plot 24, HSR Sector 2, Bengaluru, 560102',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560102',
      'latitude': destLat,
      'longitude': destLng,
      'contactName': 'Arjun Site Lead',
      'maskedPhone': 'XXXXXX5555',
      'contactPhone': '9888855555',
      'instructions': 'Unload near South gate',
    },
    'vehicle': {'requiredVehicleType': 'Tata Ace', 'isCompatible': true},
    'timing': {'acceptedAt': '2026-12-03T09:00:00.000Z'},
    'metrics': {
      'distanceKm': null,
      'estimatedMinutes': null,
      'partnerEarning': null,
      'partnerEarningConfigured': false,
    },
  };
}

class _Phase9Harness {
  late final _MemStorage mem;
  late final ApiClient client;
  late final DioAdapter adapter;
  late final _FakeGpsStreamService gps;
  late final _FakeNavService nav;

  Future<ProviderContainer> setup({
    Map<String, dynamic>? item,
    bool trackingAuthorized = true,
    String? sessionReason,
    GpsPermissionStatus perm = GpsPermissionStatus.grantedForeground,
    LiveLocationFix? initialFix,
    VoidCallback? onLocationPing,
  }) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    mem = _MemStorage();
    final secure = SecureStorageService(storage: mem);
    final tokens = TokenStorage(secure);

    final partnerMap = {
      'id': 'dp-p9-1',
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Surya Tracker',
      'phone': '9777766666',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560068',
      'role': 'DELIVERY_PARTNER',
      'status': 'APPROVED',
      'kycStatus': 'APPROVED',
      'availabilityStatus': 'ONLINE',
      'isPhoneVerified': true,
      'termsAccepted': true,
    };
    await tokens.saveSession(
      accessToken: 'dp-jwt-p9',
      refreshToken: 'ref-p9',
      profileJson: jsonEncode(partnerMap),
    );

    const cfg = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'http://localhost:3001/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: false,
      enableDebugLogs: false,
    );
    final dio = Dio(BaseOptions(baseUrl: cfg.apiBaseUrl));
    if (onLocationPing != null) {
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.method.toUpperCase() == 'POST' &&
                options.path.endsWith(ApiEndpoints.locationUpdate)) {
              onLocationPing();
            }
            handler.next(options);
          },
        ),
      );
    }
    adapter = DioAdapter(dio: dio);
    client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    gps = _FakeGpsStreamService(permStatus: perm, fix: initialFix);
    nav = _FakeNavService();
    final socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));

    final seeded = item ?? _trackingAssignmentJson();

    adapter.onGet(
      ApiEndpoints.authSession,
      (s) => s.reply(200, {
        'authenticated': true,
        'role': 'DELIVERY_PARTNER',
        'accountStatus': 'APPROVED',
        'partner': partnerMap,
      }),
    );

    adapter.onGet(
      ApiEndpoints.dashboard,
      (s) => s.reply(200, {
        'success': true,
        'data': {
          'partner': {
            ...partnerMap,
            'vehicleType': 'TATA_ACE',
            'vehicleLabel': 'Tata Ace',
            'vehicleNumber': 'KA01P9100',
            'maxWeightKg': 1000,
          },
          'availability': {
            'status': 'ONLINE',
            'isOnline': true,
            'canGoOnline': true,
            'canGoOffline': !trackingAuthorized,
          },
          'todaySummary': {'date': '2026-12-03', 'assignedCount': 1},
          'deliverySummary': {'newAvailableCount': 0, 'activeCount': 1},
          'earnings': {'configured': false, 'currency': 'INR'},
          'performance': {'completedDeliveries': 2},
          'recentActivity': const [],
          'alerts': const [],
          'unreadNotificationsCount': 0,
        },
      }),
    );

    adapter.onGet(
      ApiEndpoints.deliveryRequests,
      (s) => s.reply(200, {
        'success': true,
        'data': {
          'pendingRequests': const [],
          'acceptedAssignments': trackingAuthorized ? [seeded] : const [],
          'rejectedRequests': const [],
          'expiredRequests': const [],
          'cancelledAssignments': const [],
          'meta': {
            'partnerAvailability': 'ONLINE',
            'eligibleForNewRequests': !trackingAuthorized,
            'activeCount': trackingAuthorized ? 1 : 0,
            'rejectionReasonsSupported': false,
          },
        },
      }),
    );

    adapter.onGet(
      ApiEndpoints.deliveryRequestDetail(seeded['vendorOrderId'].toString()),
      (s) => s.reply(200, {'success': true, 'data': seeded}),
    );

    adapter.onGet(
      ApiEndpoints.activeAssignments,
      (s) => s.reply(200, {
        'success': true,
        'count': trackingAuthorized ? 1 : 0,
        'data': trackingAuthorized ? [seeded] : const [],
      }),
    );

    adapter.onGet(
      ApiEndpoints.locationActive,
      (s) => s.reply(200, {
        'success': true,
        'trackingAuthorized': trackingAuthorized,
        'reason': sessionReason,
        'activeAssignment': trackingAuthorized
            ? {
                'vendorOrderId': seeded['vendorOrderId'],
                'orderNumber': seeded['orderNumber'],
                'shipmentId': seeded['shipmentId'],
                'shipmentStatus': seeded['shipmentStatus'],
              }
            : null,
        'liveLocation': null,
      }),
    );

    adapter.onPost(
      ApiEndpoints.locationUpdate,
      (s) => s.reply(201, {'success': true, 'accepted': true}),
      data: Matchers.any,
    );

    adapter.onPost(
      ApiEndpoints.locationStop,
      (s) => s.reply(201, {'success': true, 'stopped': true}),
      data: Matchers.any,
    );

    return ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(secure),
        apiClientProvider.overrideWithValue(client),
        networkInfoProvider.overrideWithValue(_FakeNet()),
        connectivityStreamProvider
            .overrideWith((ref) => Stream<bool>.value(true)),
        deviceReadinessServiceProvider.overrideWithValue(_FakeReadiness()),
        gpsStreamServiceProvider.overrideWithValue(gps),
        pickupNavigationServiceProvider.overrideWithValue(nav),
        socketServiceProvider.overrideWithValue(socket),
        dashboardEnableSocketProvider.overrideWithValue(false),
        deliveryRequestsEnableSocketProvider.overrideWithValue(false),
        pickupEnableSocketProvider.overrideWithValue(false),
        customerDeliveryEnableSocketProvider.overrideWithValue(false),
        liveTrackingEnableSocketProvider.overrideWithValue(false),
        liveTrackingEnableOsmTilesProvider.overrideWithValue(false),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 50)),
      ],
    );
  }
}

void main() {
  group('Phase 9 – GPS Stream Filtering, Validation & Privacy Unit Tests', () {
    test(
        'Deduplicates stationary pings (<15m), ignores stale timestamps & transmits moved fixes',
        () async {
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);
      int pingCalls = 0;
      final h = _Phase9Harness();
      final c = await h.setup(
        item: _trackingAssignmentJson(shipmentStatus: 'OUT_FOR_DELIVERY'),
        initialFix: LiveLocationFix(
          latitude: 12.9100,
          longitude: 77.6400,
          accuracyMeters: 10,
          recordedAt: t0,
        ),
        onLocationPing: () => pingCalls += 1,
      );
      addTearDown(() async {
        await h.gps.disposeStream();
        c.dispose();
      });

      await c.read(authSessionProvider.notifier).restoreSession();
      final ctrl = c.read(liveTrackingControllerProvider.notifier);
      await ctrl.initialize(vendorOrderId: 'vo-p9-1');

      expect(pingCalls, 1);
      expect(c.read(liveTrackingControllerProvider).isTrackingActive, isTrue);

      // Invalid (0,0) rejected
      final badRes = await ctrl.processIncomingFix(
        LiveLocationFix(
          latitude: 0,
          longitude: 0,
          recordedAt: t0.add(const Duration(seconds: 10)),
        ),
      );
      expect(badRes, isFalse);

      // Stale older timestamp rejected
      final staleRes = await ctrl.processIncomingFix(
        LiveLocationFix(
          latitude: 12.9110,
          longitude: 77.6410,
          recordedAt: t0.subtract(const Duration(seconds: 30)),
        ),
      );
      expect(staleRes, isFalse);

      // Stationary (<15m) within 10s skipped
      h.gps.nextDistanceMeters = 5.0;
      final stationaryRes = await ctrl.processIncomingFix(
        LiveLocationFix(
          latitude: 12.9101,
          longitude: 77.6401,
          recordedAt: t0.add(const Duration(seconds: 10)),
        ),
      );
      expect(stationaryRes, isFalse);
      expect(pingCalls, 1);

      // Significant move (>=15m & >=5s elapsed) transmits
      h.gps.nextDistanceMeters = 60.0;
      final movedRes = await ctrl.processIncomingFix(
        LiveLocationFix(
          latitude: 12.9108,
          longitude: 77.6415,
          recordedAt: t0.add(const Duration(seconds: 8)),
        ),
      );
      expect(movedRes, isTrue);
      expect(pingCalls, 2);
    });

    test('Stops tracking automatically upon DELIVERED or permission revocation',
        () async {
      final t0 = DateTime.utc(2026, 12, 3, 10, 5, 0);
      final h = _Phase9Harness();
      final c = await h.setup(
        item: _trackingAssignmentJson(shipmentStatus: 'ASSIGNED'),
        initialFix: LiveLocationFix(
          latitude: 12.905,
          longitude: 77.621,
          recordedAt: t0,
        ),
      );
      addTearDown(() async {
        await h.gps.disposeStream();
        c.dispose();
      });

      await c.read(authSessionProvider.notifier).restoreSession();
      final ctrl = c.read(liveTrackingControllerProvider.notifier);
      await ctrl.initialize(vendorOrderId: 'vo-p9-1');

      expect(
        c.read(liveTrackingControllerProvider).stage,
        ActiveTrackingStage.toPickup,
      );
      expect(c.read(liveTrackingControllerProvider).isTrackingActive, isTrue);

      // Simulate permission revoked mid-delivery -> stream error pauses active flag
      h.gps.permStatus = GpsPermissionStatus.denied;
      h.gps.controller.addError(Exception('Permission revoked'));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(c.read(liveTrackingControllerProvider).isTrackingActive, isFalse);
      expect(
        c.read(liveTrackingControllerProvider).permissionStatus,
        GpsPermissionStatus.denied,
      );

      // Simulate backend DELIVERED transition -> trackingAuthorized false
      final delivered = _trackingAssignmentJson(
        shipmentStatus: 'DELIVERED',
        orderStatus: 'DELIVERED',
      );
      h.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vo-p9-1'),
        (s) => s.reply(200, {'success': true, 'data': delivered}),
      );
      h.adapter.onGet(
        ApiEndpoints.locationActive,
        (s) => s.reply(200, {
          'success': true,
          'trackingAuthorized': false,
          'reason': 'No active delivery assignment requires GPS sharing.',
        }),
      );

      await ctrl.refreshTracking(silent: true);
      expect(
        c.read(liveTrackingControllerProvider).stage,
        ActiveTrackingStage.completed,
      );
      expect(
        c.read(liveTrackingControllerProvider).trackingAuthorized,
        isFalse,
      );
    });
  });

  group('Phase 9 – LiveMapScreen UI, Stage Navigation & Fallback Tests', () {
    testWidgets(
        'Pre-pickup navigates to Warehouse -> transitions to Customer Destination -> Pause & External Nav work cleanly',
        (tester) async {
      final t0 = DateTime.utc(2026, 12, 3, 10, 10, 0);
      final h = _Phase9Harness();
      final c = await h.setup(
        item: _trackingAssignmentJson(
          shipmentStatus: 'ASSIGNED',
          orderStatus: 'READY_FOR_PICKUP',
        ),
        initialFix: LiveLocationFix(
          latitude: 12.9040,
          longitude: 77.6200,
          accuracyMeters: 9,
          recordedAt: t0,
        ),
      );
      addTearDown(() async {
        await h.gps.disposeStream();
        c.dispose();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      c.read(appRouterProvider).go('${RoutePaths.activeDelivery}?id=vo-p9-1');
      await tester.pumpAndSettle();

      // Verify all 3 pins, GPS LIVE badge, Pickup Target & honest ETA note
      expect(find.text('Live Delivery Map'), findsOneWidget);
      expect(find.byKey(const Key('map_marker_partner')), findsOneWidget);
      expect(find.byKey(const Key('map_marker_pickup')), findsOneWidget);
      expect(find.byKey(const Key('map_marker_customer')), findsOneWidget);
      expect(find.text('GPS LIVE'), findsOneWidget);
      expect(find.text('EN ROUTE TO VENDOR PICKUP'), findsOneWidget);
      expect(
        find.textContaining(
            'Turn-by-turn road ETA is provided by your external Maps app'),
        findsOneWidget,
      );

      // Navigate externally uses Pickup URI before pickup
      await tester.dragUntilVisible(
        find.byKey(const Key('live_map_navigate_btn')),
        find.byType(ListView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('live_map_navigate_btn')));
      await tester.pumpAndSettle();
      expect(h.nav.pickupNavCalls, 1);
      expect(h.nav.destNavCalls, 0);

      // Background permission button transitions foreground -> background cleanly
      await tester.drag(find.byType(ListView), const Offset(0, 250));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('live_map_allow_bg_btn')));
      await tester.pumpAndSettle();
      expect(
        c.read(liveTrackingControllerProvider).permissionStatus,
        GpsPermissionStatus.grantedBackground,
      );

      // Pause live sharing stops stream & notifies backend
      await tester.dragUntilVisible(
        find.byKey(const Key('live_map_toggle_sharing_btn')),
        find.byType(ListView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('live_map_toggle_sharing_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Resume Live Sharing'), findsOneWidget);
      expect(c.read(liveTrackingControllerProvider).isTrackingActive, isFalse);

      // Backend transitions to OUT_FOR_DELIVERY -> destination becomes Customer Site
      final ofd = _trackingAssignmentJson(
        shipmentStatus: 'OUT_FOR_DELIVERY',
        orderStatus: 'OUT_FOR_DELIVERY',
      );
      h.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vo-p9-1'),
        (s) => s.reply(200, {'success': true, 'data': ofd}),
      );
      await tester.tap(find.byKey(const Key('live_map_refresh_btn')));
      await tester.pumpAndSettle();

      expect(find.text('DELIVERING TO CUSTOMER SITE'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('live_map_navigate_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('live_map_navigate_btn')));
      await tester.pumpAndSettle();
      expect(h.nav.destNavCalls, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Unavailable coords & Denied/Disabled GPS renders clean fallbacks without crash',
        (tester) async {
      final h = _Phase9Harness();
      final c = await h.setup(
        item: _trackingAssignmentJson(
          pickupLat: null,
          pickupLng: null,
          destLat: null,
          destLng: null,
        ),
        perm: GpsPermissionStatus.serviceDisabled,
        initialFix: null,
      );
      addTearDown(() async {
        await h.gps.disposeStream();
        c.dispose();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      c.read(appRouterProvider).go('${RoutePaths.activeDelivery}?id=vo-p9-1');
      await tester.pumpAndSettle();

      expect(find.text('Map Coordinates Unavailable'), findsOneWidget);
      expect(find.text('Device Location Services Disabled'), findsOneWidget);
      await tester.dragUntilVisible(
        find.byKey(const Key('live_map_open_loc_settings_btn')),
        find.byType(ListView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('live_map_open_loc_settings_btn')));
      await tester.pumpAndSettle();
      expect(h.gps.locSettingsOpened, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Compact 320x568 viewport renders LiveMapScreen without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final h = _Phase9Harness();
      final c = await h.setup(
        initialFix: LiveLocationFix(
          latitude: 12.909,
          longitude: 77.632,
          accuracyMeters: 12,
          recordedAt: DateTime.utc(2026, 12, 3, 10, 15, 0),
        ),
      );
      addTearDown(() async {
        await h.gps.disposeStream();
        c.dispose();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      c.read(appRouterProvider).go('${RoutePaths.activeDelivery}?id=vo-p9-1');
      await tester.pumpAndSettle();

      expect(find.text('Live Delivery Map'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 9 – Router Auth Guard Check', () {
    test('Unauthenticated access to /active-delivery redirects to /login', () {
      final redir = RouteGuards.evaluateRedirect(
        matchedPath: RoutePaths.activeDelivery,
        authState: const AuthSessionState(status: AuthStatus.unauthenticated),
        onboardingCompleted: true,
      );
      expect(redir, RoutePaths.login);
    });
  });
}
