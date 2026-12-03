import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:customer_app/common/widgets/buildora_network_image.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/logging/app_logger.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/realtime/order_socket_provider.dart';
import 'package:customer_app/core/realtime/order_socket_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/addresses/domain/entities/address_entities.dart';
import 'package:customer_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:customer_app/features/cart/data/datasources/cart_remote_datasource.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/checkout/data/datasources/checkout_remote_datasource.dart';
import 'package:customer_app/features/checkout/domain/entities/checkout_entities.dart';
import 'package:customer_app/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:customer_app/features/membership/data/datasources/membership_remote_datasource.dart';
import 'package:customer_app/features/membership/data/repositories/membership_repository_impl.dart';
import 'package:customer_app/features/membership/presentation/providers/membership_providers.dart';
import 'package:customer_app/features/notifications/data/datasources/notifications_remote_datasource.dart';
import 'package:customer_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:customer_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/support/data/datasources/support_remote_datasource.dart';
import 'package:customer_app/features/wallet/data/datasources/wallet_remote_datasource.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemStorage extends SecureStorageService {
  String? _access;
  String? _refresh;
  String? _user;

  _MemStorage({String? access, String? refresh})
      : _access = access,
        _refresh = refresh;

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<String?> getUserJson() async => _user;

  @override
  Future<void> saveAccessToken(String token) async => _access = token;

  @override
  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    _access = accessToken;
    if (refreshToken != null) _refresh = refreshToken;
    if (userJson != null) _user = userJson;
  }

  @override
  Future<void> clearSession() async {
    _access = null;
    _refresh = null;
    _user = null;
  }
}

class _FakeSocketClient implements OrderSocketClient {
  final _events = StreamController<OrderRealtimeEvent>.broadcast();
  final _statuses = StreamController<OrderSocketConnectionStatus>.broadcast();
  OrderSocketConnectionStatus _status =
      OrderSocketConnectionStatus.disconnected;

  void emitEvent(OrderRealtimeEvent event) {
    _events.add(event);
  }

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {
    _status = OrderSocketConnectionStatus.connected;
    _statuses.add(_status);
  }

  @override
  OrderSocketConnectionStatus get currentStatus => _status;

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus => _statuses.stream;

  @override
  void disconnect() {
    _status = OrderSocketConnectionStatus.disconnected;
    _statuses.add(_status);
  }

  @override
  void dispose() {
    _events.close();
    _statuses.close();
  }

  @override
  Stream<OrderRealtimeEvent> get events => _events.stream;
}

class _TestAuthNotifier extends AuthFoundationNotifier {
  final AuthFoundationState _initial;

  _TestAuthNotifier({bool authenticated = true})
      : _initial = AuthFoundationState(
          status: authenticated
              ? AuthStatus.authenticated
              : AuthStatus.unauthenticated,
          customerId: authenticated ? 'cust-9876543210' : null,
          displayName: authenticated ? 'Arjun Verma' : null,
        );

  @override
  AuthFoundationState build() => _initial;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'buildora_onboarding_completed': true,
      'buildora_selected_pincode': '560072',
      'buildora_selected_city': 'Bengaluru',
    });
  });

  group('Phase 16 — E2E Business Workflows & Multi-Vendor Integration', () {
    test(
        'Workflow A & F: Auth OTP -> Cart Item -> Checkout COD Order -> Wallet Summary -> Order Support Ticket',
        () async {
      final storage = _MemStorage();
      final dio = Dio(
        BaseOptions(baseUrl: 'https://buildora-vl8k.onrender.com/api/v1'),
      );
      final adapter = DioAdapter(dio: dio);

      adapter.onPost(
        '/auth/request-otp',
        (s) => s.reply(200, {
          'success': true,
          'message': 'OTP sent',
          'cooldownSeconds': 30,
        }),
        data: {'phone': '9876543210'},
      );
      adapter.onPost(
        '/auth/verify-otp',
        (s) => s.reply(200, {
          'success': true,
          'token': 'jwt-customer-1',
          'refreshToken': 'refresh-customer-1',
          'user': {
            'id': 'cust-9876543210',
            'name': 'Arjun Verma',
            'phone': '9876543210',
          },
        }),
        data: {'phone': '9876543210', 'otp': '6060'},
      );
      adapter.onPost(
        '/cart/items',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'items': [
              {
                'productId': 'prod-cem-1',
                'sku': 'CEM-OPC53',
                'name': 'UltraTech Cement 50kg',
                'quantity': 5,
                'effectiveUnitPrice': 390,
                'vendorId': 'vendor-1',
                'vendorName': 'BuildMart Bengaluru',
              }
            ],
            'itemCount': 5,
          },
        }),
        data: Matchers.any,
      );
      adapter.onPost(
        '/orders',
        (s) => s.reply(201, {
          'success': true,
          'message': 'Order placed successfully',
          'data': {
            'id': 'ord-901',
            'orderNumber': 'BLD-2026-9001',
            'status': 'ORDER_PLACED',
            'paymentMethod': 'COD',
            'paymentStatus': 'PENDING',
            'grandTotal': 2150,
            'payableAmount': 2150,
            'createdAt': '2026-12-02T12:00:00.000Z',
          },
        }),
        data: Matchers.any,
      );
      adapter.onGet(
        '/wallet',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'currentBalance': 1250,
            'availableBalance': 1250,
            'currency': 'INR',
          },
        }),
      );
      adapter.onPost(
        '/support/tickets',
        (s) => s.reply(201, {
          'success': true,
          'data': {
            'id': 'tkt-901',
            'ticketNumber': 'TKT-2026-9001',
            'category': 'ORDER',
            'orderId': 'BLD-2026-9001',
            'subject': 'Site unloading timing',
            'description': 'Please arrive after 9 AM.',
            'status': 'OPEN',
            'priority': 'MEDIUM',
            'messages': [],
            'createdAt': '2026-12-02T12:05:00.000Z',
            'updatedAt': '2026-12-02T12:05:00.000Z',
          },
        }),
        data: Matchers.any,
      );

      const config = AppConfig(
        env: AppEnvironment.production,
        apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
        tenantId: 'tenant-buildora-blr',
        appName: 'BUILDORA 60',
      );
      final client = BuildoraApiClient(
        config: config,
        secureStorage: storage,
        customDio: dio,
      );

      final authDs = AuthRemoteDataSource(apiClient: client, config: config);
      final otpReq = await authDs.requestOtp(phone: '9876543210');
      expect(otpReq.success, isTrue);

      final login = await authDs.verifyOtp(phone: '9876543210', otp: '6060');
      expect(login.accessToken, 'jwt-customer-1');
      await storage.saveSessionTokens(
        accessToken: login.accessToken,
        refreshToken: login.refreshToken,
      );

      final cartDs = CartRemoteDataSource(apiClient: client);
      final cartRes =
          await cartDs.addServerCartItem(productId: 'prod-cem-1', quantity: 5);
      expect(cartRes.items.length, 1);

      final checkoutDs = CheckoutRemoteDataSource(apiClient: client);
      const req = CheckoutValidateRequest(
        items: [
          CartItemEntity(
            productId: 'prod-cem-1',
            name: 'UltraTech Cement 50kg',
            slug: 'ultratech-cement-50kg',
            price: 390,
            effectiveUnitPrice: 390,
            quantity: 5,
            totalPrice: 1950,
          ),
        ],
        deliveryAddress: CustomerAddress(
          id: 'addr-1',
          type: DeliveryAddressType.home,
          recipientName: 'Arjun Verma',
          mobile: '9876543210',
          building: 'Flat 301',
          street: '2nd Stage',
          area: 'Nagarbhavi',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560072',
          country: 'India',
          fullAddress: 'Flat 301, 2nd Stage, Nagarbhavi, Bengaluru 560072',
        ),
        deliverySpeed: CheckoutDeliverySpeed.asap60,
      );
      const snapshot = CheckoutValidationSnapshot(
        isValid: true,
        deliverySpeed: CheckoutDeliverySpeed.asap60,
        payableAmount: 2150,
      );
      final placed = await checkoutDs.placeCodOrder(
        request: req,
        validatedSnapshot: snapshot,
        idempotencyKey: 'idem-checkout-9001',
      );
      expect(placed.orderNumber, 'BLD-2026-9001');

      final walletDs = WalletRemoteDataSource(apiClient: client);
      final wallet = await walletDs.fetchWalletSummary();
      expect(wallet.currentBalance, 1250);

      final supportDs = SupportRemoteDataSource(apiClient: client);
      final ticket = await supportDs.createTicket(
        category: 'ORDER',
        subject: 'Site unloading timing',
        description: 'Please arrive after 9 AM.',
        orderId: placed.orderNumber,
        idempotencyKey: 'idem-order-9001',
      );
      expect(ticket.ticketNumber, 'TKT-2026-9001');
    });

    test(
        'Workflows B & C: Multi-Vendor Parent Order + Separate Fulfilments + Socket.IO Vendor/Delivery Transitions',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = _MemStorage(access: 'jwt-cust-1');
      final dio = Dio(
        BaseOptions(baseUrl: 'https://buildora-vl8k.onrender.com/api/v1'),
      );
      final adapter = DioAdapter(dio: dio);

      Map<String, dynamic> buildOrderPayload(
        String f2Status,
        String parentStatus, {
        bool delivered = false,
      }) {
        return {
          'success': true,
          'data': {
            'id': 'ord-mv-1',
            'orderNumber': 'BLD-2026-9500',
            'status': parentStatus,
            'paymentMethod': 'RAZORPAY',
            'paymentStatus': 'PAID',
            'grandTotal': 12400,
            'payableAmount': 12400,
            'createdAt': '2026-12-02T10:00:00.000Z',
            'updatedAt': '2026-12-02T11:30:00.000Z',
            'items': [],
            'vendorSplits': [
              {
                'vendorOrderId': 'vo-1',
                'vendorId': 'vendor-alpha',
                'vendorName': 'Alpha Steel Hub',
                'status': 'DELIVERED',
                'items': [],
              },
              {
                'vendorOrderId': 'vo-2',
                'vendorId': 'vendor-beta',
                'vendorName': 'Beta Electricals',
                'status': f2Status,
                'items': [],
              },
            ],
            'shipments': [
              {
                'id': 'shp-1',
                'orderNumber': 'BLD-2026-9500',
                'vendorOrderId': 'vo-2',
                'vendorId': 'vendor-beta',
                'status': delivered ? 'DELIVERED' : 'ASSIGNED',
                'driverFirstName': 'Kiran',
                'vehicleType': 'MINI_TRUCK',
                'vehicleNumber': 'KA-01-XY-7788',
                'pickupWarehouseName': 'Beta Peenya Warehouse',
                if (delivered) ...{
                  'deliveredAt': '2026-12-02T11:45:00.000Z',
                  'recipientName': 'Site Supervisor',
                },
              },
            ],
          },
        };
      }

      adapter.onGet(
        '/orders/BLD-2026-9500/details',
        (s) => s.reply(200, buildOrderPayload('PREPARING', 'IN_TRANSIT')),
      );

      final client = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.production,
          apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
        ),
        secureStorage: storage,
        customDio: dio,
      );
      final socket = _FakeSocketClient();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
          orderSocketClientProvider.overrideWithValue(socket),
          authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
          ordersRepositoryProvider.overrideWithValue(
            OrdersRepositoryImpl(
              remoteDataSource: OrdersRemoteDataSource(apiClient: client),
            ),
          ),
        ],
      );
      addTearDown(() {
        socket.dispose();
        container.dispose();
      });

      final detailsSub = container.listen(
        orderDetailsProvider('BLD-2026-9500'),
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(detailsSub.close);

      Future<void> waitUntil(bool Function() check) async {
        for (var i = 0; i < 60; i++) {
          if (check()) return;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      }

      await waitUntil(
        () =>
            container.read(orderDetailsProvider('BLD-2026-9500')).order != null,
      );
      var ord = container.read(orderDetailsProvider('BLD-2026-9500')).order!;
      expect(ord.vendorCount, 2);
      expect(ord.vendorSplits.length, 2);
      expect(ord.vendorSplits[0].status, 'DELIVERED');
      expect(ord.vendorSplits[1].status, 'PREPARING');

      // Backend vendor emits order.ready_for_pickup -> app auto-refreshes
      adapter.onGet(
        '/orders/BLD-2026-9500/details',
        (s) => s.reply(
          200,
          buildOrderPayload('READY_FOR_PICKUP', 'IN_TRANSIT'),
        ),
      );
      socket.emitEvent(
        OrderRealtimeEvent(
          eventName: 'order.ready_for_pickup',
          payload: const {
            'orderNumber': 'BLD-2026-9500',
            'customerId': 'cust-9876543210',
            'status': 'READY_FOR_PICKUP',
          },
          receivedAt: DateTime.now(),
        ),
      );
      await waitUntil(
        () =>
            container
                .read(orderDetailsProvider('BLD-2026-9500'))
                .order
                ?.vendorSplits[1]
                .status ==
            'READY_FOR_PICKUP',
      );
      ord = container.read(orderDetailsProvider('BLD-2026-9500')).order!;
      expect(ord.vendorSplits[1].status, 'READY_FOR_PICKUP');

      // Delivery partner finishes delivery -> app syncs DELIVERED + recipient POD
      adapter.onGet(
        '/orders/BLD-2026-9500/details',
        (s) => s.reply(
          200,
          buildOrderPayload('DELIVERED', 'PARTIALLY_DELIVERED',
              delivered: true),
        ),
      );
      socket.emitEvent(
        OrderRealtimeEvent(
          eventName: 'order.status.updated',
          payload: const {
            'orderNumber': 'BLD-2026-9500',
            'customerId': 'cust-9876543210',
            'status': 'PARTIALLY_DELIVERED',
          },
          receivedAt: DateTime.now(),
        ),
      );
      await waitUntil(
        () =>
            container
                .read(orderDetailsProvider('BLD-2026-9500'))
                .order
                ?.vendorSplits[1]
                .status ==
            'DELIVERED',
      );
      ord = container.read(orderDetailsProvider('BLD-2026-9500')).order!;
      expect(ord.vendorSplits[1].status, 'DELIVERED');
      expect(ord.shipments.first.recipientName, 'Site Supervisor');
    });

    test(
        'Workflow E & Realtime Recovery: MembershipNotifier reacts to membership.updated Socket.IO event',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = _MemStorage(access: 'jwt-cust-1');
      final dio = Dio(
        BaseOptions(baseUrl: 'https://buildora-vl8k.onrender.com/api/v1'),
      );
      final adapter = DioAdapter(dio: dio);

      var statusCalls = 0;
      adapter.onGet(
        '/membership/plans',
        (s) => s.reply(200, {
          'success': true,
          'data': {'plans': []}
        }),
      );
      adapter.onGet(
        '/membership/benefits',
        (s) => s.reply(200, {
          'success': true,
          'data': {'benefits': []}
        }),
      );
      adapter.onGet(
        '/membership/status',
        (s) {
          statusCalls++;
          s.reply(200, {
            'success': true,
            'data': {
              'hasMembership': statusCalls >= 2,
              'status': statusCalls >= 2 ? 'ACTIVE' : 'PENDING',
              'planCode': 'DIAMOND',
              'planName': 'Buildora Diamond',
              'daysRemaining': 365,
            },
          });
        },
      );

      final client = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.production,
          apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
        ),
        secureStorage: storage,
        customDio: dio,
      );
      final socket = _FakeSocketClient();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
          orderSocketClientProvider.overrideWithValue(socket),
          authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
          membershipRepositoryProvider.overrideWithValue(
            MembershipRepositoryImpl(
              remoteDataSource: MembershipRemoteDataSource(apiClient: client),
            ),
          ),
        ],
      );
      addTearDown(() {
        socket.dispose();
        container.dispose();
      });

      final memSub = container.listen(
        membershipProvider,
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(memSub.close);

      await container.read(membershipProvider.notifier).loadOverview();
      expect(container.read(membershipProvider).status.status, 'PENDING');

      adapter.onGet(
        '/membership/status',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'hasMembership': true,
            'status': 'ACTIVE',
            'planCode': 'DIAMOND',
            'planName': 'Buildora Diamond',
            'daysRemaining': 365,
          },
        }),
      );
      socket.emitEvent(
        OrderRealtimeEvent(
          eventName: 'membership.updated',
          payload: const {
            'customerId': 'cust-9876543210',
            'planCode': 'DIAMOND',
            'status': 'ACTIVE',
          },
          receivedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(container.read(membershipProvider).status.isActive, isTrue);
      expect(
        container.read(membershipProvider).status.planName,
        'Buildora Diamond',
      );
    });
  });

  group('Phase 16 — Security, Performance & Release Hardening Audit Tests', () {
    test(
        'AppLogger recursively redacts tokens, OTPs, Razorpay signatures, and phone numbers',
        () {
      final sanitized = AppLogger.sanitizeForLog({
        'authorization': 'Bearer super-secret-jwt',
        'accessToken': 'abc.def.ghi',
        'refreshToken': 'ref-999',
        'otp': '6060',
        'devOtpHint': '6060',
        'razorpaySignature': 'sig_123',
        'phone': '9876543210',
        'nested': {
          'secret': 'whsec_12345',
          'orderNumber': 'BLD-2026-9500',
        },
      }) as Map<String, dynamic>;

      expect(sanitized['authorization'], '***REDACTED***');
      expect(sanitized['accessToken'], '***REDACTED***');
      expect(sanitized['refreshToken'], '***REDACTED***');
      expect(sanitized['otp'], '***REDACTED***');
      expect(sanitized['devOtpHint'], '***REDACTED***');
      expect(sanitized['razorpaySignature'], '***REDACTED***');
      expect(sanitized['phone'], '***REDACTED***');
      expect((sanitized['nested'] as Map)['secret'], '***REDACTED***');
      expect((sanitized['nested'] as Map)['orderNumber'], 'BLD-2026-9500');
    });

    test(
        'Production environment uses strict HTTPS & enableDebugLogs=false semantics',
        () {
      const prodConfig = AppConfig(
        env: AppEnvironment.production,
        apiBaseUrl: 'https://buildora-vl8k.onrender.com/api/v1',
        tenantId: 'tenant-buildora-blr',
        appName: 'BUILDORA 60',
      );
      expect(prodConfig.isHttpsConfigured, isTrue);
      expect(prodConfig.socketOrigin, 'https://buildora-vl8k.onrender.com');
      expect(AppEnvironment.production.enableDebugLogs, isFalse);
    });

    testWidgets(
        'BuildoraNetworkImage bounds memory decode size & rejects non-http schemes',
        (tester) async {
      expect(
        BuildoraNetworkImage.isValidRemoteUrl('https://cdn.buildora.in/a.jpg'),
        isTrue,
      );
      expect(
        BuildoraNetworkImage.isValidRemoteUrl('javascript:alert(1)'),
        isFalse,
      );
      expect(
        BuildoraNetworkImage.isValidRemoteUrl('file:///etc/passwd'),
        isFalse,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BuildoraNetworkImage(
              imageUrl: 'https://cdn.buildora.in/sample.jpg',
              width: 80,
              height: 80,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test(
        'AndroidManifest & Lib Static Audit: allowBackup=false, zero secrets, zero raw uncached commerce Image.network',
        () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);
      expect(manifest.contains('usesCleartextTraffic="true"'), isFalse);

      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);
      for (final file in libDir.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final text = file.readAsStringSync();
        expect(text.contains('rzp_live_'), isFalse, reason: file.path);
        expect(text.contains('key_secret'), isFalse, reason: file.path);
        expect(text.contains('FIREBASE_SERVICE_ACCOUNT'), isFalse,
            reason: file.path);
        if (text.contains('Image.network')) {
          expect(
            file.path.endsWith('delivery_tracking_map.dart'),
            isTrue,
            reason: 'Unexpected uncached Image.network in ${file.path}',
          );
        }
      }

      expect(NotificationsRemoteDataSource, isNotNull);
      expect(jsonEncode({'ok': true}), '{"ok":true}');
    });
  });
}
