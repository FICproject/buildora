import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/app/theme/app_theme.dart';
import 'package:buildora_delivery_partner/core/api/api_client.dart';
import 'package:buildora_delivery_partner/core/api/api_endpoints.dart';
import 'package:buildora_delivery_partner/core/auth/token_storage.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/history/domain/entities/delivery_history_entities.dart';
import 'package:buildora_delivery_partner/features/history/presentation/providers/history_providers.dart';
import 'package:buildora_delivery_partner/features/history/presentation/screens/delivery_history_detail_screen.dart';
import 'package:buildora_delivery_partner/features/history/presentation/screens/delivery_history_screen.dart';
import 'package:buildora_delivery_partner/features/live_tracking/data/services/gps_stream_service.dart';
import 'package:buildora_delivery_partner/features/live_tracking/domain/entities/live_tracking_entities.dart';
import 'package:buildora_delivery_partner/features/live_tracking/presentation/providers/live_tracking_providers.dart';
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
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data.clear();

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      Map<String, String>.from(data);

  @override
  Future<bool> containsKey({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data.containsKey(key);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSocket extends SocketService {
  final Map<String, List<void Function(dynamic)>> _handlers = {};
  final StreamController<SocketConnectionState> _ctrl =
      StreamController<SocketConnectionState>.broadcast();
  SocketConnectionState _state = SocketConnectionState.disconnected;

  _FakeSocket(super.config);

  @override
  SocketConnectionState get currentState => _state;

  @override
  Stream<SocketConnectionState> get stateStream => _ctrl.stream;

  @override
  void connect({required String authToken}) {
    _state = SocketConnectionState.connected;
    _ctrl.add(_state);
  }

  @override
  void disconnect() {
    _state = SocketConnectionState.disconnected;
    _ctrl.add(_state);
  }

  @override
  void on(String event, void Function(dynamic data) handler) {
    _handlers.putIfAbsent(event, () => []).add(handler);
  }

  @override
  void off(String event, [void Function(dynamic data)? handler]) {
    if (handler == null) {
      _handlers.remove(event);
    } else {
      _handlers[event]?.remove(handler);
    }
  }

  void emitServer(String event, dynamic payload) {
    for (final h in List.of(_handlers[event] ?? const [])) {
      h(payload);
    }
  }

  Future<void> closeFake() => _ctrl.close();
}

class _SpyGpsService extends GpsStreamService {
  int watchCalls = 0;
  int currentFixCalls = 0;

  @override
  Future<LiveLocationFix?> getCurrentFix({
    LocationAccuracy accuracy = LocationAccuracy.medium,
  }) async {
    currentFixCalls += 1;
    return null;
  }

  @override
  Stream<LiveLocationFix> watchPositionStream({
    required LocationAccuracy accuracy,
    required int distanceFilterMeters,
    required bool allowBackgroundForegroundService,
  }) {
    watchCalls += 1;
    return const Stream.empty();
  }
}

Map<String, dynamic> _historyItemJson({
  required String vendorOrderId,
  required String orderNumber,
  required String category,
  String vendorName = 'Apex Cements',
  String eventTimestamp = '2026-12-01T14:00:00.000Z',
  bool isMultiVendorSplit = false,
  bool includeDetail = false,
  bool earningsConfigured = false,
  double? partnerEarning,
}) {
  final isCancelled = category == 'CANCELLED';
  final isFailed = category == 'FAILED';
  final isRejected = category == 'REJECTED';
  final isExpired = category == 'EXPIRED';
  final isCompleted = category == 'COMPLETED';

  return <String, dynamic>{
    'id': vendorOrderId,
    'vendorOrderId': vendorOrderId,
    'shipmentId': isRejected || isExpired ? null : 'shp-$vendorOrderId',
    'orderNumber': orderNumber,
    'parentOrderId': 'ord-$orderNumber',
    'vendorId': 'vnd-${vendorName.toLowerCase().replaceAll(' ', '-')}',
    'vendorName': vendorName,
    'historyCategory': category,
    'orderStatus': isCompleted
        ? 'DELIVERED'
        : isFailed
            ? 'FAILED_ATTEMPT'
            : isCancelled
                ? 'CANCELLED'
                : 'READY_FOR_PICKUP',
    'shipmentStatus': isCompleted
        ? 'DELIVERED'
        : isFailed
            ? 'FAILED_DELIVERY'
            : isCancelled
                ? 'CANCELLED'
                : null,
    'eventTimestamp': eventTimestamp,
    'isReadOnly': true,
    'isMultiVendorSplit': isMultiVendorSplit,
    'splitLabel': isMultiVendorSplit ? 'Vendor Split • $vendorName' : null,
    'productSummary': 'OPC 53 Cement x10',
    'itemCount': 1,
    'totalQuantity': 10,
    'packageCount': 10,
    'totalWeightKg': 500.0,
    'pickup': {
      'warehouseId': 'wh-1',
      'warehouseName': 'Peenya Batching Yard',
      'area': 'Peenya, Bengaluru',
      'address': 'Plot 18, Peenya Industrial Estate, Bengaluru',
      'latitude': 13.0285,
      'longitude': 77.5197,
      'arrivedAtPickupAt': isCompleted ? '2026-12-01T12:15:00.000Z' : null,
      'pickedUpAt': isCompleted ? '2026-12-01T12:30:00.000Z' : null,
    },
    'delivery': {
      'area': 'Whitefield, Bengaluru',
      'address': 'Plot 9, Whitefield Main Rd, Bengaluru 560066',
      'latitude': isCompleted || isFailed ? 12.9698 : null,
      'longitude': isCompleted || isFailed ? 77.7500 : null,
      'recipientName': isCompleted ? 'Ramesh Site Engg' : null,
      'maskedPhone': isCompleted || isFailed ? 'XXXXXX6655' : null,
      'outForDeliveryAt': isCompleted ? '2026-12-01T12:40:00.000Z' : null,
      'deliveredAt': isCompleted ? '2026-12-01T14:00:00.000Z' : null,
    },
    'pod': isCompleted
        ? {
            'otpRequired': true,
            'otpVerified': true,
            'otpVerifiedAt': '2026-12-01T13:58:00.000Z',
            'proofOfDeliveryUrl': '/api/v1/delivery/pod/sample.jpg',
            'hasSignature': true,
            'deliveryRemarks': 'Unloaded cleanly at Gate B',
          }
        : null,
    'cancellation': isCancelled
        ? {
            'cancelledBy': 'CUSTOMER',
            'cancelledByLabel': 'Customer',
            'reason': 'Customer rescheduled project delivery window',
            'cancelledAt': eventTimestamp,
          }
        : null,
    'failure': isFailed
        ? {
            'category': 'CUSTOMER_UNAVAILABLE',
            'categoryLabel': 'CUSTOMER UNAVAILABLE',
            'reason': 'Site gate locked and recipient unreachable',
            'failedAt': eventTimestamp,
            'ticketNumber': 'DLV-2026-7711',
            'attachmentsCount': 0,
          }
        : null,
    'rejection': isRejected
        ? {
            'rejectedAt': eventTimestamp,
            'reason': 'Vehicle load full on north corridor',
          }
        : null,
    'expiry': isExpired
        ? {
            'offeredAt': '2026-11-27T08:45:00.000Z',
            'expiresAt': eventTimestamp,
            'expiredAt': eventTimestamp,
          }
        : null,
    'metrics': {
      'distanceKm': null,
      'estimatedMinutes': null,
      'partnerEarning': earningsConfigured ? partnerEarning : null,
      'partnerEarningConfigured': earningsConfigured,
      'unavailableReason': earningsConfigured
          ? null
          : 'Earnings & settlement ledger will be enabled in Phase 11.',
    },
    if (includeDetail) ...{
      'items': [
        {
          'productId': 'prod-1',
          'sku': 'CEM-53',
          'name': 'OPC 53 Cement',
          'unit': 'Bag',
          'quantity': 10,
        },
      ],
      'packing': {
        'packageCount': 10,
        'totalWeightKg': 500.0,
        'dimensions': 'Standard Pallet',
        'fragileHandling': false,
      },
      'timeline': [
        {
          'status': 'OFFERED',
          'title': 'Dispatch Request Offered',
          'description': 'Ready-for-pickup broadcast',
          'timestamp': '2026-12-01T12:00:00.000Z',
          'actorRole': 'SYSTEM',
        },
        {
          'status': 'PICKED_UP',
          'title': 'Goods Collected from Vendor',
          'location': 'Peenya Batching Yard',
          'timestamp': '2026-12-01T12:30:00.000Z',
          'actorName': 'Arun Partner',
        },
        {
          'status': category,
          'title': isCompleted
              ? 'Delivered to Customer'
              : 'Status Updated ($category)',
          'timestamp': eventTimestamp,
          'actorName': 'Arun Partner',
        },
      ],
      'pickupIssues': const <Map<String, dynamic>>[],
      'tickets': isFailed
          ? [
              {
                'id': 'tkt-1',
                'ticketNumber': 'DLV-2026-7711',
                'category': 'DELIVERY',
                'deliveryIssueCategory': 'CUSTOMER_UNAVAILABLE',
                'subject': 'Failed Delivery Attempt',
                'description': 'Site gate locked and recipient unreachable',
                'status': 'OPEN',
                'createdAt': eventTimestamp,
              },
            ]
          : const <Map<String, dynamic>>[],
    },
  };
}

class _HistoryHarness {
  late ProviderContainer container;
  late _FakeSocket socket;
  late _SpyGpsService gps;
  final List<Map<String, dynamic>> capturedQueries = [];
  List<Map<String, dynamic>> allItems = [];
  bool earningsConfigured = false;
  int pageSize = 15;
  int refreshCalls = 0;

  Future<void> init({
    List<Map<String, dynamic>>? seed,
    bool emptyMode = false,
    bool earningsConfigured = false,
    int pageSize = 15,
  }) async {
    this.earningsConfigured = earningsConfigured;
    this.pageSize = pageSize;
    allItems = emptyMode
        ? []
        : (seed ??
            [
              _historyItemJson(
                vendorOrderId: 'vo-cmp-1',
                orderNumber: 'ORD-P10-101',
                category: 'COMPLETED',
                eventTimestamp: '2026-12-02T14:00:00.000Z',
                earningsConfigured: earningsConfigured,
                partnerEarning: 480.0,
              ),
              _historyItemJson(
                vendorOrderId: 'vo-fal-2',
                orderNumber: 'ORD-P10-102',
                category: 'FAILED',
                eventTimestamp: '2026-12-02T11:00:00.000Z',
              ),
              _historyItemJson(
                vendorOrderId: 'vo-mv-1',
                orderNumber: 'ORD-P10-MV1',
                category: 'COMPLETED',
                vendorName: 'Apex Cements',
                isMultiVendorSplit: true,
                eventTimestamp: '2026-12-01T16:00:00.000Z',
                earningsConfigured: earningsConfigured,
                partnerEarning: 320.0,
              ),
              _historyItemJson(
                vendorOrderId: 'vo-mv-2',
                orderNumber: 'ORD-P10-MV1',
                category: 'CANCELLED',
                vendorName: 'SteelKraft India',
                isMultiVendorSplit: true,
                eventTimestamp: '2026-12-01T15:00:00.000Z',
              ),
              _historyItemJson(
                vendorOrderId: 'vo-rej-5',
                orderNumber: 'ORD-P10-105',
                category: 'REJECTED',
                eventTimestamp: '2026-11-30T10:00:00.000Z',
              ),
              _historyItemJson(
                vendorOrderId: 'vo-exp-6',
                orderNumber: 'ORD-P10-106',
                category: 'EXPIRED',
                eventTimestamp: '2026-11-29T09:00:00.000Z',
              ),
            ]);

    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final secure = SecureStorageService(storage: _MemStorage());
    final tokens = TokenStorage(secure);

    final partnerMap = {
      'id': 'dp-p10-1',
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Arun History',
      'phone': '9888877777',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'pincode': '560001',
      'role': 'DELIVERY_PARTNER',
      'status': 'APPROVED',
      'kycStatus': 'APPROVED',
      'availabilityStatus': 'ONLINE',
      'isPhoneVerified': true,
      'termsAccepted': true,
    };
    await tokens.saveSession(
      accessToken: 'jwt-p10',
      refreshToken: 'ref-p10',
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
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = options.path;
          if (path == ApiEndpoints.authSession) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'authenticated': true,
                  'role': 'DELIVERY_PARTNER',
                  'accountStatus': 'APPROVED',
                  'partner': partnerMap,
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.deliveryHistory) {
            refreshCalls += 1;
            final qp = Map<String, dynamic>.from(options.queryParameters);
            capturedQueries.add(qp);
            final status = (qp['status'] ?? 'ALL').toString().toUpperCase();
            final search = (qp['search'] ?? '').toString().toLowerCase().trim();
            final sort = (qp['sort'] ?? 'newest').toString().toLowerCase();
            final page = int.tryParse('${qp['page'] ?? 1}') ?? 1;
            final limit = this.pageSize;

            var matched = allItems.where((it) {
              if (search.isNotEmpty) {
                final hay = [
                  it['orderNumber'],
                  it['vendorOrderId'],
                  it['vendorName'],
                  it['cancellation']?['reason'],
                  it['failure']?['reason'],
                  it['rejection']?['reason'],
                ].whereType<String>().join(' ').toLowerCase();
                if (!hay.contains(search)) return false;
              }
              return true;
            }).toList();

            int countCat(String cat) =>
                matched.where((e) => e['historyCategory'] == cat).length;

            final counts = {
              'all': matched.length,
              'completed': countCat('COMPLETED'),
              'cancelled': countCat('CANCELLED'),
              'failed': countCat('FAILED'),
              'rejected': countCat('REJECTED'),
              'expired': countCat('EXPIRED'),
            };

            if (status != 'ALL') {
              matched =
                  matched.where((e) => e['historyCategory'] == status).toList();
            }

            matched.sort((a, b) {
              final da = DateTime.parse(a['eventTimestamp'] as String);
              final db = DateTime.parse(b['eventTimestamp'] as String);
              return sort == 'oldest' ? da.compareTo(db) : db.compareTo(da);
            });

            final totalItems = matched.length;
            final totalPages =
                totalItems == 0 ? 0 : (totalItems / limit).ceil();
            final offset = (page - 1) * limit;
            final slice = offset >= totalItems
                ? <Map<String, dynamic>>[]
                : matched.sublist(
                    offset,
                    (offset + limit) > totalItems
                        ? totalItems
                        : (offset + limit),
                  );

            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'items': slice,
                  'counts': counts,
                  'pagination': {
                    'page': page,
                    'limit': limit,
                    'totalItems': totalItems,
                    'totalPages': totalPages,
                    'hasNextPage': totalItems > 0 && page < totalPages,
                    'hasPreviousPage': totalItems > 0 && page > 1,
                  },
                  'meta': {
                    'earningsConfigured': this.earningsConfigured,
                    'distanceConfigured': false,
                    'syncedAt': '2026-12-03T10:30:00.000Z',
                  },
                },
              ),
            );
            return;
          }

          if (path.startsWith('${ApiEndpoints.deliveryHistory}/')) {
            final id = Uri.decodeComponent(
              path.substring('${ApiEndpoints.deliveryHistory}/'.length),
            );
            final found = allItems.cast<Map<String, dynamic>?>().firstWhere(
                  (e) => e?['vendorOrderId'] == id || e?['shipmentId'] == id,
                  orElse: () => null,
                );
            if (found == null) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 404,
                    data: {'message': 'Not found'},
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
              return;
            }

            final detail = _historyItemJson(
              vendorOrderId: found['vendorOrderId'] as String,
              orderNumber: found['orderNumber'] as String,
              category: found['historyCategory'] as String,
              vendorName: found['vendorName'] as String,
              eventTimestamp: found['eventTimestamp'] as String,
              isMultiVendorSplit: found['isMultiVendorSplit'] == true,
              includeDetail: true,
              earningsConfigured: this.earningsConfigured,
              partnerEarning:
                  (found['metrics']?['partnerEarning'] as num?)?.toDouble(),
            );
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': detail},
              ),
            );
            return;
          }

          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 404,
                data: {'message': 'Unhandled test route $path'},
              ),
            ),
          );
        },
      ),
    );

    final client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));
    gps = _SpyGpsService();

    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(tokens),
        apiClientProvider.overrideWithValue(client),
        socketServiceProvider.overrideWithValue(socket),
        gpsStreamServiceProvider.overrideWithValue(gps),
        historyEnableSocketProvider.overrideWithValue(true),
      ],
    );
    await container.read(authSessionProvider.notifier).restoreSession();
  }

  Future<void> dispose() async {
    await socket.closeFake();
    container.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('1-4. History screen loads items, filter counts, search & reset',
      (tester) async {
    final h = _HistoryHarness();
    await tester.runAsync(() => h.init());
    addTearDown(() => h.dispose());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DeliveryHistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Delivery History'), findsOneWidget);
    expect(find.text('All (6)'), findsOneWidget);
    expect(find.text('Completed (2)'), findsOneWidget);
    expect(find.text('Cancelled (1)'), findsOneWidget);
    expect(find.text('Failed (1)'), findsOneWidget);
    expect(find.text('#ORD-P10-101'), findsOneWidget);
    expect(find.text('#ORD-P10-102'), findsOneWidget);

    // Filter to FAILED
    await tester.tap(find.byKey(const Key('history_filter_failed')));
    await tester.pumpAndSettle();
    expect(find.text('#ORD-P10-102'), findsOneWidget);
    expect(find.text('#ORD-P10-101'), findsNothing);

    // Reset filters -> search by SteelKraft -> multi-vendor split cancelled appears
    await tester.tap(find.byKey(const Key('history_filter_all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('history_search_field')),
      'SteelKraft',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.textContaining('SteelKraft India'), findsOneWidget);
    expect(find.text('#ORD-P10-101'), findsNothing);
    expect(h.gps.watchCalls, 0);
  });

  testWidgets(
      '2. Empty state displays when partner has no historical deliveries',
      (tester) async {
    final h = _HistoryHarness();
    await tester.runAsync(() => h.init(emptyMode: true));
    addTearDown(() => h.dispose());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DeliveryHistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('No Delivery History Yet'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);
  });

  test(
      '5 & 12 & 14. Date range, sort order, pagination & Socket.IO + logout reset',
      () async {
    final h = _HistoryHarness();
    await h.init(pageSize: 2);
    addTearDown(h.dispose);

    final ctrl = h.container.read(historyControllerProvider.notifier);
    await ctrl.initialize();

    var state = h.container.read(historyControllerProvider);
    expect(state.items.length, 2);
    expect(state.hasMore, isTrue);

    await ctrl.loadMore();
    state = h.container.read(historyControllerProvider);
    expect(state.items.length, 4);
    expect(
      state.items.map((e) => e.vendorOrderId).toSet().length,
      4,
    );

    // Sort & Date Range query propagation
    await ctrl.setSort(DeliveryHistorySort.oldest);
    await ctrl.setDateRange(DateTime(2026, 12, 1), DateTime(2026, 12, 2));
    final lastQuery = h.capturedQueries.last;
    expect(lastQuery['sort'], 'oldest');
    expect(lastQuery['from'], '2026-12-01');
    expect(lastQuery['to'], '2026-12-02');

    // Socket.IO terminal delivery triggers refresh; intermediate IN_TRANSIT does NOT
    final callsBeforeSocket = h.refreshCalls;
    h.socket.emitServer(SocketConfig.eventDeliveryAssignmentUpdated, {
      'partnerId': 'dp-p10-1',
      'assignmentStatus': 'IN_TRANSIT',
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(h.refreshCalls, callsBeforeSocket);

    h.socket.emitServer(SocketConfig.eventDeliveryAssignmentUpdated, {
      'partnerId': 'dp-p10-1',
      'assignmentStatus': 'DELIVERED',
    });
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(h.refreshCalls, callsBeforeSocket + 1);

    // Zero GPS triggers
    expect(h.gps.watchCalls, 0);
    expect(h.gps.currentFixCalls, 0);

    // Logout resets HistoryController state completely
    await h.container.read(authSessionProvider.notifier).logout();
    state = h.container.read(historyControllerProvider);
    expect(state.items, isEmpty);
    expect(state.counts, isNull);
  });

  testWidgets(
      '6-10 & 13 & 15. Detail screen shows timeline, POD/OTP safely, unconfigured earnings & 320x568 responsiveness',
      (tester) async {
    final h = _HistoryHarness();
    await tester.runAsync(() => h.init());
    addTearDown(() => h.dispose());

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DeliveryHistoryDetailScreen(historyId: 'vo-cmp-1'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Order #ORD-P10-101'), findsOneWidget);
    expect(find.text('Read-Only Archive'), findsOneWidget);
    expect(find.text('Customer OTP Verified'), findsOneWidget);
    expect(find.text('POD Photo Recorded'), findsOneWidget);
    expect(find.text('Signature Captured'), findsOneWidget);
    expect(
      find.text('Earnings & settlement ledger will be enabled in Phase 11.'),
      findsOneWidget,
    );
    expect(find.text('Dispatch Request Offered'), findsOneWidget);
    expect(find.text('Goods Collected from Vendor'), findsOneWidget);
    expect(find.text('Delivered to Customer'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(h.gps.watchCalls, 0);
  });

  testWidgets(
      '10-11. Router wires /history without placeholder & detail shows Failed ticket',
      (tester) async {
    final h = _HistoryHarness();
    await tester.runAsync(() => h.init());
    addTearDown(() => h.dispose());

    h.container.read(appRouterProvider).go(RoutePaths.history);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: h.container.read(appRouterProvider),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Phase 10 Placeholder'), findsNothing);
    expect(find.text('Delivery History'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history_card_vo-fal-2')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed Delivery'), findsOneWidget);
    expect(find.text('DLV-2026-7711'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '12-15. Sort button, refresh button, Load More button & configured earnings render accurately',
      (tester) async {
    final h = _HistoryHarness();
    await tester.runAsync(
      () => h.init(earningsConfigured: true, pageSize: 2),
    );
    addTearDown(() => h.dispose());

    tester.view.physicalSize = const Size(412, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DeliveryHistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    // Earnings displayed only when backend supplies configured=true
    expect(find.text('₹480'), findsOneWidget);
    expect(find.text('6 records shown'), findsOneWidget);

    // Tap explicit Load More button to fetch page 2
    await tester.tap(find.byKey(const Key('history_load_more_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(
      h.container.read(historyControllerProvider).items.length,
      4,
    );

    // Sort button toggles Newest -> Oldest
    await tester.tap(find.byKey(const Key('history_sort_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Oldest First'), findsOneWidget);

    // Explicit refresh reloads list
    final beforeRefresh = h.refreshCalls;
    await tester.tap(find.byKey(const Key('history_refresh_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(h.refreshCalls, greaterThan(beforeRefresh));
    expect(tester.takeException(), isNull);
  });
}
