import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_repository.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/notifications/firebase_push_service.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/notifications/data/models/notification_models.dart';
import 'package:vendor_app/features/notifications/data/notifications_api_service.dart';
import 'package:vendor_app/features/notifications/data/notifications_repository.dart';
import 'package:vendor_app/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:vendor_app/features/notifications/presentation/screens/vendor_notification_detail_screen.dart';
import 'package:vendor_app/features/notifications/presentation/screens/vendor_notification_preferences_screen.dart';
import 'package:vendor_app/features/notifications/presentation/screens/vendor_notifications_screen.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockPushService extends Mock implements PushNotificationService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

class _MockAuthRepository extends Mock implements AuthRepository {}

ApiClient _buildTestApiClient(Dio dio) {
  final secure = _MockSecureStorage();
  final prefs = _MockPreferences();
  when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-notif');
  return ApiClient(
    config: const AppConfig(
      environment: AppEnvironment.development,
      appName: 'BUILDORA Test',
      apiBaseUrl: 'https://test.local',
      socketOriginUrl: 'https://test.local',
      defaultTenantId: 'tenant-buildora-blr',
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
}

NotificationFeedPage _sampleFeed() {
  final now = DateTime.now().toUtc().toIso8601String();
  final old = DateTime.now()
      .toUtc()
      .subtract(const Duration(days: 5))
      .toIso8601String();
  return NotificationFeedPage(
    items: <VendorNotificationItem>[
      VendorNotificationItem(
        id: 'notif-1',
        type: 'ORDER',
        category: NotificationCategoryFilter.order,
        title: 'New Order #BLD-9001',
        message: 'Confirmed B2B cement order awaiting acceptance.',
        severity: NotificationSeverity.info,
        isRead: false,
        actionUrl: '/orders/vord-1',
        metadata: const <String, dynamic>{
          'orderId': 'vord-1',
          'orderNumber': 'BLD-9001',
        },
        createdAt: now,
      ),
      VendorNotificationItem(
        id: 'notif-2',
        type: 'WAREHOUSE',
        category: NotificationCategoryFilter.warehouse,
        title: 'Warehouse Verified: Peenya Depot',
        message: 'Peenya Depot approved by Company Admin.',
        severity: NotificationSeverity.success,
        isRead: true,
        actionUrl: '/warehouses/wh-1',
        metadata: const <String, dynamic>{'warehouseId': 'wh-1'},
        createdAt: old,
      ),
    ],
    unreadCount: 1,
    readCount: 1,
    total: 2,
    filteredTotal: 2,
    page: 1,
    limit: 20,
    totalPages: 1,
    hasMore: false,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(NotificationCategoryFilter.all);
    registerFallbackValue(NotificationReadFilter.all);
    registerFallbackValue(const NotificationPreferencesModel());
    registerFallbackValue(
      const VendorNotificationItem(id: 'fb', title: 'fb', message: 'fb'),
    );
  });

  group('Phase 13 Models, Safe Parsing & Socket Dedup', () {
    test(
        'handles missing fields safely and infers WAREHOUSE/FINANCE categories',
        () {
      final emptyFeed =
          NotificationFeedPage.fromJson(const <String, dynamic>{});
      expect(emptyFeed.items, isEmpty);
      expect(emptyFeed.unreadCount, 0);

      final whItem = VendorNotificationItem.fromJson(const <String, dynamic>{
        'id': 'n-wh',
        'type': 'SYSTEM',
        'actionUrl': '/warehouses/wh-2',
      });
      expect(whItem.category, NotificationCategoryFilter.warehouse);
      expect(whItem.title, 'Notification');

      final prefs =
          NotificationPreferencesModel.fromJson(const <String, dynamic>{
        'inApp': false,
        'mandatoryFields': <String>['inApp'],
      });
      expect(prefs.copyWith(inApp: false).inApp, isTrue);
    });

    test(
        'SocketService deduplicates nested notification.created payloads cleanly',
        () async {
      final socket = SocketService(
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
        logger: AppLogger(enabled: false),
        dedupTtl: const Duration(seconds: 5),
      );
      addTearDown(socket.dispose);

      final seen = <SocketEventEnvelope>[];
      final sub = socket.events.listen(seen.add);
      addTearDown(sub.cancel);

      socket.ingestRawEvent(SocketEvents.notificationCreated, <String, dynamic>{
        'notification': <String, dynamic>{'id': 'unotif-dup-1'},
      });
      socket.ingestRawEvent(SocketEvents.notificationCreated, <String, dynamic>{
        'notification': <String, dynamic>{'id': 'unotif-dup-1'},
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(seen.length, 1);
    });
  });

  group('Phase 13 API Service, Ownership Deep-Link Guard & Push Token Sync',
      () {
    test(
        'sends X-Portal VENDOR header, registers/deregisters FCM token, and blocks expired deep links',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      final requests = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            if (options.path == '/vendor/orders/vord-1') {
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{'id': 'vord-1'},
                ),
              );
              return;
            }
            if (options.path == '/vendor/products/vp-expired') {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.badResponse,
                  response: Response<dynamic>(
                    requestOptions: options,
                    statusCode: 404,
                    data: <String, dynamic>{'message': 'Product not found'},
                  ),
                ),
              );
              return;
            }
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{'fcmServerConfigured': false},
                },
              ),
            );
          },
        ),
      );

      final api = NotificationsApiService(_buildTestApiClient(dio));
      final fcmConfigured = await api.registerDeviceToken(
        token: 'fcm-tok-123456789',
        platform: 'ANDROID',
      );
      expect(fcmConfigured, isFalse);
      expect(requests.last.headers['X-Portal'], 'VENDOR');

      await api.deregisterDeviceToken(token: 'fcm-tok-123456789');
      expect(requests.last.method, 'DELETE');

      final validLink = await api.verifyAndResolveDeepLinkTarget(
        const VendorNotificationItem(
          id: 'n-ord',
          type: 'ORDER',
          category: NotificationCategoryFilter.order,
          title: 'Order',
          message: 'Ready',
          actionUrl: '/orders/vord-1',
          metadata: <String, dynamic>{'orderId': 'vord-1'},
        ),
      );
      expect(validLink.isAvailable, isTrue);
      expect(validLink.routePath, '/orders/vord-1');

      final expiredLink = await api.verifyAndResolveDeepLinkTarget(
        const VendorNotificationItem(
          id: 'n-prod',
          type: 'PRODUCT',
          category: NotificationCategoryFilter.product,
          title: 'Product',
          message: 'Removed',
          actionUrl: '/products/vp-expired',
          metadata: <String, dynamic>{'productId': 'vp-expired'},
        ),
      );
      expect(expiredLink.isAvailable, isFalse);
      expect(expiredLink.unavailableReason, isNotEmpty);
    });

    test('controller reacts to Socket.IO & Push token refresh streams cleanly',
        () async {
      final repo = _MockNotificationsRepository();
      final socket = _MockSocketService();
      final push = _MockPushService();
      final socketCtrl = StreamController<SocketEventEnvelope>.broadcast();
      final fgCtrl = StreamController<PushNotificationMessage>.broadcast();
      final openCtrl = StreamController<PushNotificationMessage>.broadcast();
      final tokenCtrl = StreamController<String>.broadcast();

      when(() => socket.events).thenAnswer((_) => socketCtrl.stream);
      when(() => push.status).thenReturn(PushServiceStatus.ready);
      when(() => push.onForegroundMessage).thenAnswer((_) => fgCtrl.stream);
      when(() => push.onMessageOpenedApp).thenAnswer((_) => openCtrl.stream);
      when(() => push.onTokenRefresh).thenAnswer((_) => tokenCtrl.stream);
      when(() => push.getDeviceToken())
          .thenAnswer((_) async => 'fcm-init-token-12345');

      var fetchCount = 0;
      when(
        () => repo.fetchNotifications(
          category: any(named: 'category'),
          readFilter: any(named: 'readFilter'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        fetchCount++;
        return _sampleFeed();
      });
      when(
        () => repo.registerDeviceToken(
          token: any(named: 'token'),
          platform: any(named: 'platform'),
          deviceId: any(named: 'deviceId'),
          appVersion: any(named: 'appVersion'),
        ),
      ).thenAnswer((_) async => false);

      final container = ProviderContainer(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
          pushNotificationServiceProvider.overrideWithValue(push),
        ],
      );
      addTearDown(() {
        socketCtrl.close();
        fgCtrl.close();
        openCtrl.close();
        tokenCtrl.close();
        container.dispose();
      });

      final ctrl = container.read(notificationsControllerProvider.notifier);
      await ctrl.initialize();
      expect(fetchCount, 1);

      tokenCtrl.add('fcm-refreshed-token-99999');
      socketCtrl.add(
        SocketEventEnvelope(
          eventName: SocketEvents.notificationCreated,
          payload: const <String, dynamic>{},
          receivedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(fetchCount, greaterThanOrEqualTo(2));
      verify(
        () => repo.registerDeviceToken(
          token: 'fcm-refreshed-token-99999',
          platform: any(named: 'platform'),
          deviceId: any(named: 'deviceId'),
          appVersion: any(named: 'appVersion'),
        ),
      ).called(1);
    });
  });

  group('Phase 13 Widget & Navigation Tests', () {
    testWidgets(
        'Notification Centre groups by Today/Earlier, supports Details & Preferences navigation',
        (tester) async {
      final repo = _MockNotificationsRepository();
      final socket = _MockSocketService();
      final push = _MockPushService();

      when(() => socket.events)
          .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());
      when(() => push.status).thenReturn(PushServiceStatus.unconfigured);
      when(() => push.onForegroundMessage)
          .thenAnswer((_) => const Stream<PushNotificationMessage>.empty());
      when(() => push.onMessageOpenedApp)
          .thenAnswer((_) => const Stream<PushNotificationMessage>.empty());
      when(() => push.onTokenRefresh)
          .thenAnswer((_) => const Stream<String>.empty());
      when(() => push.getDeviceToken()).thenAnswer((_) async => null);

      when(
        () => repo.fetchNotifications(
          category: any(named: 'category'),
          readFilter: any(named: 'readFilter'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => _sampleFeed());
      when(() => repo.fetchNotificationById('notif-1'))
          .thenAnswer((_) async => _sampleFeed().items.first);
      when(() => repo.markAsRead('notif-1')).thenAnswer(
          (_) async => _sampleFeed().items.first.copyWith(isRead: true));
      when(() => repo.fetchPreferences()).thenAnswer(
        (_) async => const NotificationPreferencesModel(
          inApp: true,
          push: true,
          email: true,
          sms: false,
          stockAlerts: true,
          warehouseUpdates: true,
          mandatoryFields: <String>['inApp'],
        ),
      );
      when(() => repo.updatePreferences(any())).thenAnswer(
        (inv) async =>
            inv.positionalArguments.first as NotificationPreferencesModel,
      );

      final router = GoRouter(
        initialLocation: '/notifications',
        routes: <RouteBase>[
          GoRoute(
            path: '/notifications',
            builder: (_, __) => const VendorNotificationsScreen(),
          ),
          GoRoute(
            name: 'notificationPreferences',
            path: '/notifications/preferences',
            builder: (_, __) => const VendorNotificationPreferencesScreen(),
          ),
          GoRoute(
            name: 'notificationDetail',
            path: '/notifications/:notificationId',
            builder: (_, state) => VendorNotificationDetailScreen(
              notificationId: state.pathParameters['notificationId']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(socket),
            pushNotificationServiceProvider.overrideWithValue(push),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Notification Centre Assertions
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget);
      expect(find.text('New Order #BLD-9001'), findsOneWidget);
      expect(find.text('Warehouse Verified: Peenya Depot'), findsOneWidget);

      // Navigate to Notification Detail
      await tester.tap(find.text('Details').first);
      await tester.pumpAndSettle();
      expect(find.text('Notification Details'), findsOneWidget);
      expect(find.text('Open Related Module'), findsOneWidget);

      // Navigate back and open Preferences
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Notification Preferences'), findsOneWidget);
      expect(
        find.textContaining('FCM native config pending'),
        findsOneWidget,
      );
      expect(find.text('In-App Notification Centre'), findsOneWidget);

      // Toggle Inventory Alerts switch
      final stockSwitch = find.widgetWithText(
        SwitchListTile,
        'Inventory & Low-Stock Alerts',
      );
      await tester.ensureVisible(stockSwitch);
      await tester.pumpAndSettle();
      await tester.tap(stockSwitch);
      await tester.pumpAndSettle();
      verify(() => repo.updatePreferences(any())).called(1);
    });

    test(
        'AuthSessionNotifier registers push token on login and deregisters on signOut',
        () async {
      final authRepo = _MockAuthRepository();
      final socket = _MockSocketService();
      final push = _MockPushService();
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();

      when(() => authRepo.logout()).thenAnswer((_) async {});
      when(() => secure.readAccessToken())
          .thenAnswer((_) async => 'jwt-session-token');
      when(() => push.getDeviceToken())
          .thenAnswer((_) async => 'fcm-device-token-logout-999');
      when(() => push.clearTokenOnLogout()).thenAnswer((_) async {});

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      final methods = <String>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            methods.add('${options.method} ${options.path}');
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: const <String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{}
                },
              ),
            );
          },
        ),
      );
      final apiClient = ApiClient(
        config: const AppConfig(
          environment: AppEnvironment.development,
          appName: 'BUILDORA Test',
          apiBaseUrl: 'https://test.local',
          socketOriginUrl: 'https://test.local',
          defaultTenantId: 'tenant-buildora-blr',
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

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          socketServiceProvider.overrideWithValue(socket),
          pushNotificationServiceProvider.overrideWithValue(push),
          secureStorageServiceProvider.overrideWithValue(secure),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authSessionProvider.notifier);
      await notifier.setAuthenticatedVendor(
        const VendorSessionSummary(
          vendorId: 'vnd-1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.approved,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(methods, contains('POST /notifications/device-token'));

      await notifier.signOut();
      expect(methods, contains('DELETE /notifications/device-token'));
      verify(() => push.clearTokenOnLogout()).called(1);
    });

    test('maps Orders, Stock Alerts, and Settlements notification aliases accurately', () {
      expect(NotificationCategoryFilter.all.label, 'All Alerts');
      expect(NotificationCategoryFilter.stock.label, 'Stock Alerts');
      expect(NotificationCategoryFilter.settlement.label, 'Settlements');

      expect(
        NotificationCategoryFilter.fromType('LOW_STOCK'),
        NotificationCategoryFilter.stock,
      );
      expect(
        NotificationCategoryFilter.fromType('SYSTEM', actionUrl: '/inventory'),
        NotificationCategoryFilter.stock,
      );
      expect(
        NotificationCategoryFilter.fromType('RETURN'),
        NotificationCategoryFilter.order,
      );
      expect(
        NotificationCategoryFilter.fromType('SETTLEMENTS'),
        NotificationCategoryFilter.settlement,
      );
      expect(
        NotificationCategoryFilter.fromType('FINANCE'),
        NotificationCategoryFilter.settlement,
      );
    });
  });
}
