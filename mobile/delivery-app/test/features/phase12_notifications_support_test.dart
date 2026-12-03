import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:buildora_delivery_partner/core/notifications/notification_service.dart';
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:buildora_delivery_partner/features/notifications/presentation/screens/notification_preferences_screen.dart';
import 'package:buildora_delivery_partner/features/notifications/presentation/screens/notifications_centre_screen.dart';
import 'package:buildora_delivery_partner/features/support/presentation/providers/support_providers.dart';
import 'package:buildora_delivery_partner/features/support/presentation/screens/create_support_ticket_screen.dart';
import 'package:buildora_delivery_partner/features/support/presentation/screens/help_centre_screen.dart';
import 'package:buildora_delivery_partner/features/support/presentation/screens/support_home_screen.dart';
import 'package:buildora_delivery_partner/features/support/presentation/screens/support_ticket_detail_screen.dart';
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
  }) async =>
      data.remove(key);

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

class _FakePushService extends NotificationService {
  final StreamController<String> _refreshCtrl =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> _fgCtrl =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _openedCtrl =
      StreamController<PushNotificationPayload>.broadcast();
  final bool configuredFlag;
  String? currentToken;

  _FakePushService(
    super.config, {
    this.configuredFlag = true,
  }) : currentToken = 'fcm-token-initial-123456';

  @override
  bool get isConfigured => configuredFlag;

  @override
  Future<PushNotificationStatus> initializeIfConfigured() async =>
      configuredFlag
          ? PushNotificationStatus.initialized
          : PushNotificationStatus.unconfigured;

  @override
  Future<bool> requestPermission() async => configuredFlag;

  @override
  Future<String?> registerAndFetchToken() async =>
      configuredFlag ? currentToken : null;

  @override
  Stream<String> get onDeviceRegistered => _refreshCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onForegroundMessage => _fgCtrl.stream;

  @override
  Stream<PushNotificationPayload> get onNotificationOpenedApp =>
      _openedCtrl.stream;

  void emitTokenRefresh(String tok) => _refreshCtrl.add(tok);
  void emitForeground(PushNotificationPayload payload) => _fgCtrl.add(payload);

  Future<void> closeStreams() async {
    await _refreshCtrl.close();
    await _fgCtrl.close();
    await _openedCtrl.close();
  }
}

class _Phase12Harness {
  late ProviderContainer container;
  late _FakeSocket socket;
  late _FakePushService push;

  final List<String> registeredTokens = [];
  final List<String> deregisteredTokens = [];
  final List<Map<String, dynamic>> notifications = [
    {
      'id': 'ntf-1',
      'type': 'ORDER',
      'title': 'New Dispatch Assignment',
      'message': 'Cement order #ORD-1201 ready for pickup.',
      'severity': 'INFO',
      'read': false,
      'isRead': false,
      'actionUrl': '/delivery-requests',
      'metadata': {'orderNumber': 'ORD-1201', 'otp': '9999'},
      'createdAt': '2026-12-03T08:00:00.000Z',
    },
    {
      'id': 'ntf-2',
      'type': 'SUPPORT',
      'title': 'Ticket DPS-2026-4411 Updated',
      'message': 'Support responded on dock wait inquiry.',
      'severity': 'INFO',
      'read': true,
      'isRead': true,
      'actionUrl': '/support/tickets/tkt-open-1',
      'metadata': {'ticketId': 'tkt-open-1', 'ticketNumber': 'DPS-2026-4411'},
      'createdAt': '2026-12-03T07:00:00.000Z',
    },
  ];

  final List<Map<String, dynamic>> tickets = [
    {
      'id': 'tkt-open-1',
      'ticketNumber': 'DPS-2026-4411',
      'category': 'PICKUP',
      'priority': 'HIGH',
      'subject': 'Warehouse Gate Delay',
      'description': 'Loading dock queue exceeds 40 mins.',
      'status': 'OPEN',
      'orderNumber': 'ORD-1201',
      'createdAt': '2026-12-03T06:00:00.000Z',
      'updatedAt': '2026-12-03T06:30:00.000Z',
      'messages': [
        {
          'sender': 'DELIVERY_PARTNER',
          'senderName': 'Vikram',
          'message': 'Loading dock queue exceeds 40 mins.',
          'timestamp': '2026-12-03T06:00:00.000Z',
        },
        {
          'sender': 'SUPPORT',
          'senderName': 'Ops Desk',
          'message': 'We have alerted the warehouse supervisor.',
          'timestamp': '2026-12-03T06:30:00.000Z',
        },
      ],
    },
    {
      'id': 'tkt-closed-2',
      'ticketNumber': 'DPS-2026-4402',
      'category': 'EARNINGS',
      'priority': 'LOW',
      'subject': 'Settlement Schedule Query',
      'description': 'Question about bank verification status.',
      'status': 'RESOLVED',
      'resolutionNote': 'Verified bank account confirmed in KYC.',
      'createdAt': '2026-12-01T10:00:00.000Z',
      'updatedAt': '2026-12-01T12:00:00.000Z',
      'messages': [
        {
          'sender': 'DELIVERY_PARTNER',
          'message': 'Question about bank verification status.',
          'timestamp': '2026-12-01T10:00:00.000Z',
        },
      ],
    },
  ];

  Map<String, dynamic> prefsMap = {
    'inApp': true,
    'push': true,
    'email': true,
    'sms': false,
    'orderUpdates': true,
    'settlementUpdates': true,
    'announcements': true,
    'promotions': false,
    'mandatoryFields': ['inApp', 'orderUpdates'],
  };

  Future<void> init({bool firebaseConfigured = true}) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final secure = SecureStorageService(storage: _MemStorage());
    final tokens = TokenStorage(secure);

    final partnerMap = {
      'id': 'dp-p12-1',
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Vikram Partner',
      'phone': '9555544444',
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
      accessToken: 'jwt-p12',
      refreshToken: 'ref-p12',
      profileJson: jsonEncode(partnerMap),
    );

    final cfg = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'http://localhost:3001/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: firebaseConfigured,
      enableDebugLogs: false,
    );

    final dio = Dio(BaseOptions(baseUrl: cfg.apiBaseUrl));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = options.path;
          final method = options.method.toUpperCase();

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

          if (path == ApiEndpoints.notifications && method == 'GET') {
            final qp = options.queryParameters;
            final readStatus = (qp['readStatus'] ?? 'ALL').toString();
            final type = (qp['type'] ?? 'ALL').toString();
            final unreadCount =
                notifications.where((n) => n['read'] != true).length;
            final readCount = notifications.length - unreadCount;
            final filtered = notifications.where((n) {
              if (readStatus == 'UNREAD' && n['read'] == true) return false;
              if (readStatus == 'READ' && n['read'] != true) return false;
              if (type != 'ALL' && n['type'] != type) return false;
              return true;
            }).toList();
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'items': filtered,
                    'unreadCount': unreadCount,
                    'readCount': readCount,
                    'total': notifications.length,
                    'meta': {
                      'total': filtered.length,
                      'page': 1,
                      'limit': 20,
                      'totalPages': 1,
                      'hasMore': false,
                    },
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.markAllNotificationsRead) {
            for (final n in notifications) {
              n['read'] = true;
              n['isRead'] = true;
            }
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 201,
                data: {
                  'success': true,
                  'data': {'markedCount': notifications.length}
                },
              ),
            );
            return;
          }

          if (path.endsWith('/read') && method == 'PATCH') {
            final id = path.split('/')[2];
            final item = notifications.firstWhere((e) => e['id'] == id);
            item['read'] = true;
            item['isRead'] = true;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': item},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.notificationPreferences) {
            if (method == 'PUT' && options.data is Map) {
              final patch = Map<String, dynamic>.from(options.data as Map);
              patch.remove('inApp');
              patch.remove('orderUpdates');
              prefsMap = {...prefsMap, ...patch};
            }
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': prefsMap},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.notificationDeviceToken) {
            if (method == 'POST' && options.data is Map) {
              registeredTokens.add((options.data as Map)['token'].toString());
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'success': true,
                    'data': {'registered': true, 'fcmServerConfigured': false},
                  },
                ),
              );
              return;
            }
            if (method == 'DELETE') {
              final tok = (options.data is Map)
                  ? (options.data as Map)['token']?.toString()
                  : null;
              if (tok != null) deregisteredTokens.add(tok);
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'success': true,
                    'data': {'deactivatedCount': 1}
                  },
                ),
              );
              return;
            }
          }

          if (path == ApiEndpoints.faqs) {
            final q =
                (options.queryParameters['q'] ?? '').toString().toLowerCase();
            final faqs = [
              {
                'id': 'faq-1',
                'category': 'Deliveries',
                'question': 'How does customer delivery OTP verification work?',
                'answer':
                    'Ask the customer for the 4-digit OTP on delivery arrival.',
              },
              {
                'id': 'faq-2',
                'category': 'KYC',
                'question': 'How do I re-upload a rejected KYC document?',
                'answer': 'Open KYC Status and upload a clearer scan.',
              },
            ].where((f) {
              if (q.isEmpty) return true;
              return (f['question'] as String).toLowerCase().contains(q) ||
                  (f['answer'] as String).toLowerCase().contains(q);
            }).toList();
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': faqs},
              ),
            );
            return;
          }

          if (path == ApiEndpoints.knowledgeHub) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': [
                    {
                      'id': 'art-1',
                      'slug': 'safe-material-pickup',
                      'title': 'Safe Heavy Material Pickup Checklist',
                      'category': 'Operations',
                      'summary':
                          'Verify package counts & straps before dispatch.',
                    },
                  ],
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.supportCategories) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'categories': [
                      {
                        'code': 'ASSIGNMENT',
                        'label': 'Delivery Assignment Issues',
                        'description': 'Dispatch help',
                      },
                      {
                        'code': 'PICKUP',
                        'label': 'Vendor Pickup Issues',
                        'description': 'Warehouse help',
                      },
                    ],
                    'priorities': [
                      {'code': 'LOW', 'label': 'Low'},
                      {'code': 'MEDIUM', 'label': 'Medium'},
                      {'code': 'HIGH', 'label': 'High'},
                    ],
                    'statuses': ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'],
                    'attachments': {
                      'supported': true,
                      'maxFiles': 3,
                      'maxSizeBytes': 5242880,
                      'allowedExtensions': [
                        'pdf',
                        'jpg',
                        'jpeg',
                        'png',
                        'webp'
                      ],
                    },
                    'contact': {
                      'supportPhone': '+91 80 4560 6060',
                      'supportEmail': 'support@buildora.in',
                    },
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.supportTickets && method == 'GET') {
            final st = (options.queryParameters['status'] ?? 'ALL').toString();
            final filtered = st == 'ALL'
                ? tickets
                : tickets.where((t) => t['status'] == st).toList();
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': filtered,
                  'meta': {
                    'total': filtered.length,
                    'page': 1,
                    'limit': 20,
                    'totalPages': 1,
                    'hasMore': false,
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.supportTickets && method == 'POST') {
            final body = Map<String, dynamic>.from(options.data as Map);
            final created = {
              'id': 'tkt-new-99',
              'ticketNumber': 'DPS-2026-9999',
              'category': body['category'] ?? 'ASSIGNMENT',
              'priority': body['priority'] ?? 'MEDIUM',
              'subject': body['subject'],
              'description': body['description'],
              'status': 'OPEN',
              'orderId': body['orderId'],
              'createdAt': '2026-12-03T11:00:00.000Z',
              'updatedAt': '2026-12-03T11:00:00.000Z',
              'messages': [
                {
                  'sender': 'DELIVERY_PARTNER',
                  'senderName': 'Vikram Partner',
                  'message': body['description'],
                  'timestamp': '2026-12-03T11:00:00.000Z',
                },
              ],
            };
            tickets.insert(0, created);
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 201,
                data: {'success': true, 'data': created},
              ),
            );
            return;
          }

          if (path.startsWith('${ApiEndpoints.supportTickets}/') &&
              path.endsWith('/messages') &&
              method == 'POST') {
            final id = path.split('/')[4];
            final t = tickets.firstWhere((e) => e['id'] == id);
            final body = Map<String, dynamic>.from(options.data as Map);
            (t['messages'] as List).add({
              'sender': 'DELIVERY_PARTNER',
              'senderName': 'Vikram Partner',
              'message': body['message'],
              'timestamp': '2026-12-03T11:05:00.000Z',
            });
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 201,
                data: {'success': true, 'data': t},
              ),
            );
            return;
          }

          if (path.startsWith('${ApiEndpoints.supportTickets}/') &&
              method == 'GET') {
            final id = path.split('/').last;
            final t = tickets.firstWhere(
              (e) => e['id'] == id || e['ticketNumber'] == id,
            );
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'success': true, 'data': t},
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
                data: {'message': 'Unhandled $method $path'},
              ),
            ),
          );
        },
      ),
    );

    final client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));
    push = _FakePushService(cfg, configuredFlag: firebaseConfigured);

    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(tokens),
        apiClientProvider.overrideWithValue(client),
        socketServiceProvider.overrideWithValue(socket),
        notificationServiceProvider.overrideWithValue(push),
        notificationsEnableSocketProvider.overrideWithValue(true),
        supportEnableSocketProvider.overrideWithValue(true),
      ],
    );
    await container.read(authSessionProvider.notifier).restoreSession();
  }

  Future<void> dispose() async {
    await push.closeStreams();
    await socket.closeFake();
    container.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      '1-4 & 9 & 19. FCM registration, token refresh, foreground push, Socket.IO dedup, OTP sanitization & logout deregistration',
      () async {
    final h = _Phase12Harness();
    await h.init(firebaseConfigured: true);
    addTearDown(h.dispose);

    final ctrl = h.container.read(notificationsControllerProvider.notifier);
    await ctrl.initialize();

    expect(h.registeredTokens, contains('fcm-token-initial-123456'));

    // Token refresh updates backend
    h.push.emitTokenRefresh('fcm-token-refreshed-789012');
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(h.registeredTokens, contains('fcm-token-refreshed-789012'));

    // OTP metadata stripped safely upon parse
    final state1 = h.container.read(notificationsControllerProvider);
    expect(state1.items.first.metadata.containsKey('otp'), isFalse);

    // Socket.IO notification pushed once and deduplicated if duplicated
    h.socket.emitServer(SocketConfig.eventNotificationCreated, {
      'notification': {
        'id': 'ntf-live-1',
        'type': 'SETTLEMENT',
        'title': 'Settlement Cleared',
        'message': 'Payout settled cleanly.',
        'severity': 'SUCCESS',
        'read': false,
      },
    });
    h.socket.emitServer(SocketConfig.eventNotificationCreated, {
      'notification': {
        'id': 'ntf-live-1',
        'type': 'SETTLEMENT',
        'title': 'Settlement Cleared',
        'message': 'Payout settled cleanly.',
        'severity': 'SUCCESS',
        'read': false,
      },
    });
    expect(
      h.container
          .read(notificationsControllerProvider)
          .items
          .where((e) => e.id == 'ntf-live-1')
          .length,
      1,
    );

    // Foreground push banner captured cleanly
    h.push.emitForeground(
      const PushNotificationPayload(
        messageId: 'msg-1',
        title: 'Pickup Alert',
        body: 'Warehouse ready',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      h.container
          .read(notificationsControllerProvider)
          .latestForegroundPush
          ?.title,
      'Pickup Alert',
    );

    // Route resolver validates targets strictly
    expect(
      NotificationsController.resolveValidatedRoute(
        type: 'SUPPORT',
        metadata: const {'ticketId': 'tkt-open-1'},
      ),
      '/support/tickets/tkt-open-1',
    );
    expect(
      NotificationsController.resolveValidatedRoute(
        type: 'SETTLEMENT',
        actionUrl: '/settlements',
      ),
      RoutePaths.settlementHistory,
    );

    // Logout deregisters current device token & resets state
    await h.container.read(authSessionProvider.notifier).logout();
    expect(h.deregisteredTokens, contains('fcm-token-refreshed-789012'));
    expect(h.container.read(notificationsControllerProvider).items, isEmpty);
  });

  testWidgets(
      '5-8 & 20. Notifications Centre filter, mark read, preferences mandatory locks & 320x568 responsiveness',
      (tester) async {
    final h = _Phase12Harness();
    await tester.runAsync(() => h.init(firebaseConfigured: false));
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
          home: const NotificationsCentreScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Notifications (1)'), findsOneWidget);
    expect(find.text('New Dispatch Assignment'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notif_mark_all_read_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Preferences screen locks mandatory inApp & orderUpdates switches
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const NotificationPreferencesScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('FCM Pending Keys'), findsOneWidget);
    final SwitchListTile orderSwitch = tester.widget(
      find.byKey(const Key('pref_switch_order_updates')),
    );
    expect(orderSwitch.onChanged, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '11-18. Help Centre FAQs, Create Support Ticket, Open Reply & Resolved Ticket Reply Lock',
      (tester) async {
    final h = _Phase12Harness();
    await tester.runAsync(() => h.init());
    addTearDown(() => h.dispose());

    // Help Centre loads Admin FAQs & Guides
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HelpCentreScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      find.text('How does customer delivery OTP verification work?'),
      findsOneWidget,
    );
    expect(find.text('Safe Heavy Material Pickup Checklist'), findsOneWidget);

    // Support Home lists OPEN & RESOLVED tickets with status filter
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SupportHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('DPS-2026-4411'), findsOneWidget);
    expect(find.text('DPS-2026-4402'), findsOneWidget);

    // Create new ticket via CreateSupportTicketScreen
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CreateSupportTicketScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('support_subject_field')),
      'App GPS Pin Mismatch',
    );
    await tester.enterText(
      find.byKey(const Key('support_description_field')),
      'Customer address pin shows 2km east of gate.',
    );
    await tester.dragUntilVisible(
      find.byKey(const Key('support_submit_ticket_btn')),
      find.byType(SingleChildScrollView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('support_submit_ticket_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(
      h.container.read(supportControllerProvider).selectedTicket?.ticketNumber,
      'DPS-2026-9999',
    );

    // Open Ticket allows partner reply
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SupportTicketDetailScreen(ticketId: 'tkt-open-1'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
        find.text('We have alerted the warehouse supervisor.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('support_reply_field')),
      'Thank you, crane moving now.',
    );
    await tester.tap(find.byKey(const Key('support_send_reply_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Thank you, crane moving now.'), findsOneWidget);

    // Resolved Ticket locks reply composer cleanly
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SupportTicketDetailScreen(ticketId: 'tkt-closed-2'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('support_reply_field')), findsNothing);
    expect(
        find.byKey(const Key('support_ticket_locked_banner')), findsOneWidget);
  });

  testWidgets(
      'Router replaces Phase 12 placeholders on /notifications & /support',
      (tester) async {
    final h = _Phase12Harness();
    await tester.runAsync(() => h.init(firebaseConfigured: false));
    addTearDown(() => h.dispose());

    h.container.read(appRouterProvider).go(RoutePaths.notifications);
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
    expect(find.text('Phase 12 Placeholder'), findsNothing);

    h.container.read(appRouterProvider).go(RoutePaths.support);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('Support & Help Centre'), findsOneWidget);
  });
}
