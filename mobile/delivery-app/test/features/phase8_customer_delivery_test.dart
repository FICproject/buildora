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
import 'package:buildora_delivery_partner/app/router/app_router.dart';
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
import 'package:buildora_delivery_partner/features/customer_delivery/presentation/providers/customer_delivery_providers.dart';
import 'package:buildora_delivery_partner/features/dashboard/data/services/device_readiness_service.dart';
import 'package:buildora_delivery_partner/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:buildora_delivery_partner/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/domain/entities/delivery_request_entities.dart';
import 'package:buildora_delivery_partner/features/delivery_requests/presentation/providers/delivery_requests_providers.dart';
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

class _FakeCustomerNavService extends PickupNavigationService {
  int destNavCalls = 0;
  int customerCallCalls = 0;
  DeliveryDestinationInfo? lastDestTarget;
  String? lastPhoneCalled;

  _FakeCustomerNavService();

  @override
  Future<bool> launchDestinationNavigation(
    DeliveryDestinationInfo destination,
  ) async {
    destNavCalls += 1;
    lastDestTarget = destination;
    return true;
  }

  @override
  Future<bool> callCustomerContact(String phone) async {
    customerCallCalls += 1;
    lastPhoneCalled = phone;
    return true;
  }
}

class _FakeSocket extends SocketService {
  _FakeSocket(super.config);

  @override
  void connect({required String authToken}) {}

  @override
  void disconnect() {}
}

Map<String, dynamic> _deliveryItem({
  String vendorOrderId = 'vo-p8-1',
  String orderNumber = 'BLD-P8-100',
  String shipmentStatus = 'PICKED_UP',
  String orderStatus = 'PICKED_UP',
  bool otpVerified = false,
  int otpAttemptsUsed = 0,
  bool otpLocked = false,
  String? deliveredAt,
  String? recipientName,
  String? proofOfDeliveryUrl,
  bool hasSignature = false,
  List<Map<String, dynamic>> deliveryIssues = const [],
}) {
  return {
    'vendorOrderId': vendorOrderId,
    'orderNumber': orderNumber,
    'parentOrderId': 'ord-$orderNumber',
    'vendorId': 'vend-1',
    'vendorName': 'Sri Lakshmi Hardware',
    'orderStatus': orderStatus,
    'shipmentId': 'shp-$vendorOrderId',
    'shipmentStatus': shipmentStatus,
    'requestStatus': 'ACCEPTED',
    'canAccept': false,
    'canReject': false,
    'items': [
      {
        'productId': 'prod-1',
        'sku': 'CEM-53',
        'name': 'Ultratech OPC 53 Cement',
        'unit': 'Bag',
        'quantity': 10,
      },
    ],
    'productSummary': 'Ultratech OPC 53 Cement x10',
    'packing': {
      'packageCount': 10,
      'bagCount': 10,
      'totalWeightKg': 500,
      'dimensions': '120x80x60 cm',
      'fragileHandling': false,
      'loadingRequirements': 'Dry tarpaulin',
      'notes': 'Unload near site gate',
    },
    'pickup': {
      'warehouseId': 'wh-1',
      'warehouseName': 'Bommanahalli Main Yard',
      'area': 'Bommanahalli, Bengaluru, 560068',
      'address': 'Plot 8, Hosur Rd, Bommanahalli, Bengaluru',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560068',
      'latitude': 12.9081,
      'longitude': 77.6245,
      'contactPerson': 'Suresh Yard Lead',
      'contactPhone': '9845011223',
      'contactMasked': false,
      'arrivedAtPickupAt': '2026-12-02T10:00:00.000Z',
      'pickedUpAt': '2026-12-02T10:15:00.000Z',
    },
    'pickupVerification': {
      'otpRequired': false,
      'qrRequired': false,
      'geofenceConfigured': false,
      'note': 'Verified pickup checklist.',
    },
    'pickupIssues': const [],
    'delivery': {
      'area': 'HSR Layout, Bengaluru, 560102',
      'address': 'Plot 24, HSR Sector 2, Bengaluru, Karnataka, 560102',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560102',
      'latitude': 12.9121,
      'longitude': 77.6446,
      'contactName': 'Ramesh Site Eng',
      'maskedPhone': 'XXXXXX6666',
      'contactPhone': '9888866666',
      'instructions': 'Call 10 mins before arriving at Gate B',
      'outForDeliveryAt':
          shipmentStatus == 'OUT_FOR_DELIVERY' || shipmentStatus == 'DELIVERED'
              ? '2026-12-02T10:30:00.000Z'
              : null,
      'deliveredAt': deliveredAt,
      'recipientName': recipientName,
      'proofOfDeliveryUrl': proofOfDeliveryUrl,
      'hasSignature': hasSignature,
    },
    'deliveryVerification': {
      'otpRequired': true,
      'otpVerified': otpVerified,
      'otpVerifiedAt': otpVerified ? '2026-12-02T10:45:00.000Z' : null,
      'otpAttemptsUsed': otpAttemptsUsed,
      'otpMaxAttempts': 5,
      'otpLocked': otpLocked,
      'qrSupported': false,
      'qrNote':
          'Customer QR delivery verification is not configured on backend; 4-digit Site Handover OTP is used.',
    },
    'podCapabilities': {
      'photoSupported': true,
      'photoRequired': false,
      'signatureSupported': true,
      'signatureRequired': false,
      'recipientNameRequired': true,
    },
    'failedDeliverySupported': true,
    'deliveryIssues': deliveryIssues,
    'vehicle': {
      'requiredVehicleType': 'Tata Ace',
      'requiredMaxWeightKg': 1000,
      'isCompatible': true,
    },
    'timing': {
      'acceptedAt': '2026-12-02T09:50:00.000Z',
    },
    'metrics': {
      'distanceKm': null,
      'estimatedMinutes': null,
      'partnerEarning': null,
      'partnerEarningConfigured': false,
    },
  };
}

class _Phase8Harness {
  late final _MemStorage mem;
  late final ApiClient client;
  late final DioAdapter adapter;
  late final _FakeCustomerNavService fakeNav;

  Future<ProviderContainer> setupContainer({
    Map<String, dynamic>? item,
  }) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    mem = _MemStorage();
    final secure = SecureStorageService(storage: mem);
    final tokens = TokenStorage(secure);

    final partnerMap = {
      'id': 'dp-p8-1',
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Karthik Rider',
      'phone': '9888877777',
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
    await tokens.saveSession(
      accessToken: 'dp-jwt-p8',
      refreshToken: 'ref-p8',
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
    adapter = DioAdapter(dio: dio);
    client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    fakeNav = _FakeCustomerNavService();
    final socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));

    final seeded = item ?? _deliveryItem();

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
          'performance': {'completedDeliveries': 0},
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
          'acceptedAssignments': [seeded],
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
        'count': 1,
        'data': [seeded],
      }),
    );

    return ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(secure),
        networkInfoProvider.overrideWithValue(_FakeNet()),
        connectivityStreamProvider
            .overrideWith((ref) => Stream<bool>.value(true)),
        deviceReadinessServiceProvider.overrideWithValue(_FakeReadiness()),
        apiClientProvider.overrideWithValue(client),
        socketServiceProvider.overrideWithValue(socket),
        pickupNavigationServiceProvider.overrideWithValue(fakeNav),
        dashboardEnableSocketProvider.overrideWithValue(false),
        deliveryRequestsEnableSocketProvider.overrideWithValue(false),
        pickupEnableSocketProvider.overrideWithValue(false),
        customerDeliveryEnableSocketProvider.overrideWithValue(false),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 50)),
      ],
    );
  }
}

void main() {
  group('Phase 8 – Destination Navigation & POD Upload Validation Unit Tests',
      () {
    test(
        'buildDestinationNavigationUri prefers verified coords, falls back cleanly to address',
        () {
      const svc = PickupNavigationService();
      final withCoords = svc.buildDestinationNavigationUri(
        const DeliveryDestinationInfo(
          area: 'HSR Layout',
          address: 'Plot 24, HSR Sector 2',
          latitude: 12.9121,
          longitude: 77.6446,
        ),
      );
      expect(withCoords?.toString(), contains('12.9121,77.6446'));

      final addrFallback = svc.buildDestinationNavigationUri(
        const DeliveryDestinationInfo(
          area: 'Whitefield',
          address: 'ITPL Main Rd, Whitefield, Bengaluru',
        ),
      );
      expect(
        addrFallback?.queryParameters['query'],
        'ITPL Main Rd, Whitefield, Bengaluru',
      );
    });

    test(
        'POD evidence pre-upload rejects oversized (>5MB) and unsupported (.exe) files without touching backend',
        () async {
      final h = _Phase8Harness();
      final c = await h.setupContainer();
      addTearDown(c.dispose);
      final ds = c.read(customerDeliveryRemoteDataSourceProvider);

      expect(
        () => ds.uploadPodEvidence(
          orderNumber: 'BLD-P8-100',
          vendorOrderId: 'vo-p8-1',
          bytes: List<int>.filled(6 * 1024 * 1024, 1),
          fileName: 'huge-pod.jpg',
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => ds.uploadPodEvidence(
          orderNumber: 'BLD-P8-100',
          vendorOrderId: 'vo-p8-1',
          bytes: const [1, 2, 3, 4],
          fileName: 'payload.exe',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Valid PNG POD upload returns private evidenceUrl', () async {
      final h = _Phase8Harness();
      final c = await h.setupContainer();
      addTearDown(c.dispose);
      final ds = c.read(customerDeliveryRemoteDataSourceProvider);

      h.adapter.onPost(
        ApiEndpoints.podEvidenceUpload('BLD-P8-100'),
        (s) => s.reply(201, {
          'success': true,
          'data': {
            'id': 'dpod-1',
            'fileName': 'site.png',
            'mimeType': 'image/png',
            'fileSize': 32,
            'uploadedAt': '2026-12-02T10:40:00.000Z',
            'evidenceUrl':
                '/api/v1/delivery/assignments/vo-p8-1/pod-evidence/dpod-1',
          },
        }),
        data: Matchers.any,
      );

      final res = await ds.uploadPodEvidence(
        orderNumber: 'BLD-P8-100',
        vendorOrderId: 'vo-p8-1',
        bytes: const [0x89, 0x50, 0x4E, 0x47, 1, 2],
        fileName: 'site.png',
      );
      expect(res.id, 'dpod-1');
      expect(res.evidenceUrl, contains('/pod-evidence/dpod-1'));
    });
  });

  group(
      'Phase 8 – End-to-End UI Navigation, OTP, Signature POD & Delivery Completion',
      () {
    testWidgets(
        'Dashboard -> Deliveries -> Detail -> Open Delivery -> OFD -> Bad & Good OTP -> Signature -> Confirm Delivery',
        (tester) async {
      final harness = _Phase8Harness();
      final container = await harness.setupContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate into Deliveries tab -> Accepted -> Detail -> Open Customer Delivery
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

      await tester.ensureVisible(find.byKey(const Key('request_card_vo-p8-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('request_card_vo-p8-1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('detail_open_delivery_btn')), findsOneWidget);
      await tester
          .ensureVisible(find.byKey(const Key('detail_open_delivery_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('detail_open_delivery_btn')));
      await tester.pumpAndSettle();

      // Customer Delivery Screen checks
      expect(find.text('Customer Delivery & POD'), findsOneWidget);
      expect(
        find.text('Plot 24, HSR Sector 2, Bengaluru, Karnataka, 560102'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Delivery Instructions: Call 10 mins before arriving at Gate B',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('OTP REQUIRED'), findsOneWidget);
      expect(
        find.textContaining('QR delivery verification is not configured'),
        findsOneWidget,
      );

      Future<void> scrollAndTap(String key) async {
        final finder = find.byKey(Key(key));
        ScaffoldMessenger.of(tester.element(finder)).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.dragUntilVisible(
          finder,
          find.byType(ListView),
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      // Navigate & Call Customer via authorized launcher
      await scrollAndTap('delivery_navigate_btn');
      expect(harness.fakeNav.destNavCalls, 1);
      expect(harness.fakeNav.lastDestTarget?.latitude, 12.9121);

      await scrollAndTap('delivery_call_customer_btn');
      expect(harness.fakeNav.customerCallCalls, 1);
      expect(harness.fakeNav.lastPhoneCalled, '9888866666');

      // Start Out for Delivery
      final ofdItem = _deliveryItem(
        shipmentStatus: 'OUT_FOR_DELIVERY',
        orderStatus: 'OUT_FOR_DELIVERY',
      );
      harness.adapter.onPost(
        ApiEndpoints.outForDeliveryAssignment('BLD-P8-100'),
        (s) => s.reply(201, {'success': true, 'request': ofdItem}),
        data: Matchers.any,
      );
      await scrollAndTap('delivery_start_ofd_btn');
      expect(find.text('OUT FOR DELIVERY'), findsOneWidget);

      // Wrong OTP -> backend 400 error & counter updated
      final attempt1Item = _deliveryItem(
        shipmentStatus: 'OUT_FOR_DELIVERY',
        orderStatus: 'OUT_FOR_DELIVERY',
        otpAttemptsUsed: 1,
      );
      harness.adapter.onGet(
        ApiEndpoints.deliveryRequestDetail('vo-p8-1'),
        (s) => s.reply(200, {'success': true, 'data': attempt1Item}),
      );
      harness.adapter.onPost(
        ApiEndpoints.verifyDeliveryOtpAssignment('BLD-P8-100'),
        (s) => s.reply(400, {
          'message':
              'Invalid Customer Delivery OTP for order #BLD-P8-100. 4 attempt(s) remaining.',
        }),
        data: Matchers.any,
      );

      await tester.dragUntilVisible(
        find.byKey(const Key('delivery_otp_input')),
        find.byType(ListView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('delivery_otp_input')),
        '0000',
      );
      await tester.pumpAndSettle();
      await scrollAndTap('delivery_verify_otp_btn');
      expect(find.text('Verification attempts used: 1 / 5'), findsOneWidget);

      // Valid OTP -> backend verifies
      final otpVerifiedItem = _deliveryItem(
        shipmentStatus: 'OUT_FOR_DELIVERY',
        orderStatus: 'OUT_FOR_DELIVERY',
        otpVerified: true,
        otpAttemptsUsed: 1,
      );
      harness.adapter.onPost(
        ApiEndpoints.verifyDeliveryOtpAssignment('BLD-P8-100'),
        (s) => s.reply(201, {
          'success': true,
          'verified': true,
          'request': otpVerifiedItem,
        }),
        data: Matchers.any,
      );

      await tester.enterText(
        find.byKey(const Key('delivery_otp_input')),
        '4821',
      );
      await tester.pumpAndSettle();
      await scrollAndTap('delivery_verify_otp_btn');
      expect(find.text('OTP VERIFIED'), findsOneWidget);

      // Draw Signature on Signature Pad dialog
      await scrollAndTap('pod_capture_signature_btn');

      final padFinder = find.byKey(const Key('signature_pad_canvas'));
      expect(padFinder, findsOneWidget);
      final center = tester.getCenter(padFinder);
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(45, 20));
      await gesture.moveBy(const Offset(35, -15));
      await gesture.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('signature_save_btn')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();
      expect(find.text('SIGNED'), findsOneWidget);

      // Confirm Customer Delivery
      final deliveredItem = _deliveryItem(
        shipmentStatus: 'DELIVERED',
        orderStatus: 'DELIVERED',
        otpVerified: true,
        deliveredAt: '2026-12-02T10:50:00.000Z',
        recipientName: 'Ramesh Site Eng',
        hasSignature: true,
      );
      harness.adapter.onPost(
        ApiEndpoints.deliverAssignment('BLD-P8-100'),
        (s) => s.reply(201, {'success': true, 'request': deliveredItem}),
        data: Matchers.any,
      );

      await scrollAndTap('delivery_confirm_btn');

      expect(find.text('Confirm Customer Delivery?'), findsOneWidget);
      await tester.tap(find.text('Confirm Delivery').last);
      await tester.pumpAndSettle();

      expect(find.text('Delivery Confirmed (DELIVERED)'), findsOneWidget);
      expect(
        find.text('POD Recorded: Customer Signature • OTP Verified'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Pre-pickup blocks delivery completion & Failed Delivery Sheet submits backend exception report',
        (tester) async {
      // 1. Pre-pickup block check
      final preHarness = _Phase8Harness();
      final preContainer = await preHarness.setupContainer(
        item: _deliveryItem(
          shipmentStatus: 'ASSIGNED',
          orderStatus: 'READY_FOR_PICKUP',
        ),
      );
      addTearDown(preContainer.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: preContainer,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pumpAndSettle();
      preContainer
          .read(appRouterProvider)
          .go('${RoutePaths.deliveryCompletion}?id=vo-p8-1');
      await tester.pumpAndSettle();

      expect(find.text('Vendor Pickup Required First'), findsOneWidget);
      expect(find.byKey(const Key('delivery_confirm_btn')), findsNothing);

      // 2. Failed delivery sheet check on picked-up item
      final failHarness = _Phase8Harness();
      final failContainer = await failHarness.setupContainer(
        item: _deliveryItem(
          shipmentStatus: 'OUT_FOR_DELIVERY',
          orderStatus: 'OUT_FOR_DELIVERY',
        ),
      );
      addTearDown(failContainer.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: failContainer,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pumpAndSettle();
      failContainer
          .read(appRouterProvider)
          .go('${RoutePaths.deliveryCompletion}?id=vo-p8-1');
      await tester.pumpAndSettle();

      final failedItem = _deliveryItem(
        shipmentStatus: 'FAILED_DELIVERY',
        orderStatus: 'FAILED_ATTEMPT',
        deliveryIssues: [
          {
            'ticketId': 'dlvtkt-1',
            'ticketNumber': 'DLV-2026-8812',
            'category': 'CUSTOMER_UNAVAILABLE',
            'description': 'Site gate locked and customer phone switched off',
            'status': 'OPEN',
            'evidenceFileNames': const [],
          },
        ],
      );
      failHarness.adapter.onPost(
        ApiEndpoints.failedDeliveryAssignment('BLD-P8-100'),
        (s) => s.reply(201, {'success': true, 'request': failedItem}),
        data: Matchers.any,
      );

      await tester.dragUntilVisible(
        find.byKey(const Key('failed_delivery_btn')),
        find.byType(ListView),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('failed_delivery_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('failed_delivery_desc_input')),
        'Site gate locked and customer phone switched off',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('failed_delivery_submit_btn')));
      await tester.pumpAndSettle();

      expect(
        find.text('Delivery Attempt Failed (FAILED_DELIVERY)'),
        findsOneWidget,
      );
      expect(find.textContaining('DLV-2026-8812'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Compact 320x568 viewport renders DeliveryCompletionScreen without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _Phase8Harness();
      final container = await harness.setupContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      container
          .read(appRouterProvider)
          .go('${RoutePaths.deliveryCompletion}?id=vo-p8-1');
      await tester.pumpAndSettle();

      expect(find.text('Customer Delivery & POD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 8 – Router Guard Check', () {
    test('Unauthenticated access to /delivery-completion redirects to /login',
        () {
      final redir = RouteGuards.evaluateRedirect(
        matchedPath: RoutePaths.deliveryCompletion,
        authState: const AuthSessionState(status: AuthStatus.unauthenticated),
        onboardingCompleted: true,
      );
      expect(redir, RoutePaths.login);
    });
  });
}
