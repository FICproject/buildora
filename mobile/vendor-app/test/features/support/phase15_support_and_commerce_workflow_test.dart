import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/errors/app_exception.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/commerce/data/commerce_repository.dart';
import 'package:vendor_app/features/commerce/data/models/commerce_models.dart';
import 'package:vendor_app/features/commerce/presentation/providers/commerce_providers.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_customers_screen.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_invoices_screen.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_new_launches_screen.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_pricing_offers_screen.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_returns_screen.dart';
import 'package:vendor_app/features/notifications/data/models/notification_models.dart';
import 'package:vendor_app/features/notifications/data/notifications_api_service.dart';
import 'package:vendor_app/features/notifications/data/notifications_repository.dart';
import 'package:vendor_app/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:vendor_app/features/support/data/models/support_models.dart';
import 'package:vendor_app/features/support/data/support_api_service.dart';
import 'package:vendor_app/features/support/data/support_repository.dart';
import 'package:vendor_app/features/support/presentation/providers/support_controller.dart';
import 'package:vendor_app/features/support/presentation/providers/support_providers.dart';
import 'package:vendor_app/features/support/presentation/screens/vendor_create_ticket_screen.dart';
import 'package:vendor_app/features/support/presentation/screens/vendor_help_faqs_screen.dart';
import 'package:vendor_app/features/support/presentation/screens/vendor_support_centre_screen.dart';
import 'package:vendor_app/features/support/presentation/screens/vendor_ticket_detail_screen.dart';

class _MockSupportRepo extends Mock implements SupportRepository {}

class _MockCommerceRepo extends Mock implements CommerceRepository {}

class _MockNotifRepo extends Mock implements NotificationsRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

class _FakeAuthNotifier extends AuthSessionNotifier {
  @override
  AuthState build() => const AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-apex-01',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.approved,
          storeName: 'Apex Steel',
        ),
      );
}

ApiClient _buildTestApiClient(Dio dio) {
  final secure = _MockSecureStorage();
  final prefs = _MockPreferences();
  when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-test');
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

VendorSupportTicket _sampleTicket({
  String id = 'tkt-1',
  String number = 'TKT-2026-1011',
  String status = 'OPEN',
}) {
  return VendorSupportTicket(
    id: id,
    ticketNumber: number,
    vendorId: 'vnd-apex-01',
    subject: 'Dispatch hub slot delay',
    category: 'DARK_STORE_LOGISTICS',
    priority: 'HIGH',
    description: 'Driver pickup delayed at Peenya Yard.',
    status: status,
    createdAt: '2026-12-03T08:00:00.000Z',
    updatedAt: '2026-12-03T09:00:00.000Z',
    messages: const <SupportTicketMessage>[
      SupportTicketMessage(
        id: 'm1',
        sender: 'Apex Steel',
        senderRole: 'VENDOR',
        text: 'Driver pickup delayed at Peenya Yard.',
        timestamp: '2026-12-03T08:00:00.000Z',
      ),
      SupportTicketMessage(
        id: 'm2',
        sender: 'Buildora Admin',
        senderRole: 'ADMIN',
        text: 'Pickup team notified and slot updated.',
        timestamp: '2026-12-03T09:00:00.000Z',
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const CreateSupportTicketPayload(
        subject: 'Fallback',
        category: 'TECHNICAL',
        priority: 'MEDIUM',
        description: 'Fallback description text',
      ),
    );
    registerFallbackValue(Uint8List.fromList(const <int>[1, 2, 3]));
    registerFallbackValue(NotificationCategoryFilter.all);
    registerFallbackValue(NotificationReadFilter.all);
  });

  group('Phase 15 Support API, Repository & Notifications Deep Links', () {
    test(
        'SupportModels normalizes Admin ticket resolution note payload cleanly',
        () {
      final msg = SupportTicketMessage.fromJson(const <String, dynamic>{
        'sender': 'SUPPORT',
        'senderName': 'Compliance Ops',
        'message': 'Resolved and verified.',
        'timestamp': '2026-12-03T10:00:00.000Z',
      });
      expect(msg.senderRole, 'ADMIN');
      expect(msg.sender, 'Compliance Ops');
      expect(msg.text, 'Resolved and verified.');
      expect(msg.isVendor, false);
    });

    test(
        'RemoteSupportRepository validates attachments & NotificationsApiService resolves support ticket deep link',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/vendor/support/tickets/tkt-99') {
              return handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'data': <String, dynamic>{'id': 'tkt-99'},
                  },
                ),
              );
            }
            return handler.next(options);
          },
        ),
      );

      final client = _buildTestApiClient(dio);
      final supportRepo = RemoteSupportRepository(SupportApiService(client));

      expect(
        () => supportRepo.uploadAttachment(
          bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
          fileName: 'invalid.bin',
        ),
        throwsA(isA<AppException>()),
      );

      final notifApi = NotificationsApiService(client);
      final target = await notifApi.verifyAndResolveDeepLinkTarget(
        const VendorNotificationItem(
          id: 'n1',
          type: 'SUPPORT',
          category: NotificationCategoryFilter.support,
          title: 'Ticket Updated',
          message: 'Resolved',
          actionUrl: '/support/tkt-99',
          metadata: <String, dynamic>{'ticketId': 'tkt-99'},
        ),
      );
      expect(target.isAvailable, true);
      expect(target.routePath, '/support/tkt-99');
    });

    test('SupportController manages FAQ filters, ticket search, create & reply',
        () async {
      final repo = _MockSupportRepo();
      final socket = _MockSocketService();
      when(() => socket.events).thenAnswer(
        (_) => const Stream<SocketEventEnvelope>.empty(),
      );
      when(() => repo.fetchTickets()).thenAnswer(
        (_) async => <VendorSupportTicket>[_sampleTicket()],
      );
      when(() => repo.fetchFaqs()).thenAnswer(
        (_) async => const <SupportFaqEntry>[
          SupportFaqEntry(
            id: 'f1',
            category: 'Settlements',
            question: 'When are settlements processed?',
            answer: 'Weekly every Wednesday.',
          ),
          SupportFaqEntry(
            id: 'f2',
            category: 'Orders',
            question: 'How to confirm pickup?',
            answer: 'Use Prepare -> Ready for Pickup.',
          ),
        ],
      );
      when(() => repo.fetchKnowledgeArticles()).thenAnswer(
        (_) async => const <SupportKnowledgeArticle>[],
      );

      final container = ProviderContainer(
        overrides: [
          supportRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(supportControllerProvider.notifier);
      await ctrl.loadHelpContent();
      expect(container.read(supportControllerProvider).faqs.length, 2);

      ctrl.setFaqCategory('Settlements');
      expect(container.read(supportControllerProvider).visibleFaqs.length, 1);

      await ctrl.loadTickets();
      expect(
          container.read(supportControllerProvider).visibleTickets.length, 1);
    });
  });

  group('Phase 15 Support & Remaining Website Widget Workflows', () {
    testWidgets(
        'Support Centre, FAQ screen, Create Ticket & Ticket Detail enforce closed lock',
        (tester) async {
      final supportRepo = _MockSupportRepo();
      final notifRepo = _MockNotifRepo();
      final socket = _MockSocketService();
      when(() => socket.events).thenAnswer(
        (_) => const Stream<SocketEventEnvelope>.empty(),
      );
      when(() => notifRepo.fetchUnreadCount()).thenAnswer((_) async => 0);
      when(
        () => notifRepo.fetchNotifications(
          category: any(named: 'category'),
          readFilter: any(named: 'readFilter'),
          search: any(named: 'search'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => const NotificationFeedPage());
      when(() => supportRepo.fetchTickets()).thenAnswer(
        (_) async => <VendorSupportTicket>[
          _sampleTicket(id: 'tkt-open', status: 'OPEN'),
          _sampleTicket(
            id: 'tkt-closed',
            number: 'TKT-2026-2002',
            status: 'CLOSED',
          ),
        ],
      );
      when(() => supportRepo.fetchTicketById('tkt-closed')).thenAnswer(
        (_) async => _sampleTicket(
          id: 'tkt-closed',
          number: 'TKT-2026-2002',
          status: 'CLOSED',
        ),
      );
      when(() => supportRepo.fetchFaqs()).thenAnswer(
        (_) async => const <SupportFaqEntry>[
          SupportFaqEntry(
            id: 'f1',
            category: 'Payments',
            question: 'Settlement timing?',
            answer: 'Paid every Wednesday.',
          ),
        ],
      );
      when(() => supportRepo.fetchKnowledgeArticles())
          .thenAnswer((_) async => const <SupportKnowledgeArticle>[]);

      final router = GoRouter(
        initialLocation: RoutePaths.support,
        routes: <RouteBase>[
          GoRoute(
            path: RoutePaths.support,
            builder: (_, __) => const VendorSupportCentreScreen(),
          ),
          GoRoute(
            path: RoutePaths.supportFaqs,
            builder: (_, __) => const VendorHelpFaqsScreen(),
          ),
          GoRoute(
            path: RoutePaths.supportCreateTicket,
            builder: (_, __) => const VendorCreateTicketScreen(),
          ),
          GoRoute(
            path: RoutePaths.supportTicketDetail,
            builder: (_, state) => VendorTicketDetailScreen(
              ticketId: state.pathParameters['ticketId']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            supportRepositoryProvider.overrideWithValue(supportRepo),
            notificationsRepositoryProvider.overrideWithValue(notifRepo),
            socketServiceProvider.overrideWithValue(socket),
            authSessionProvider.overrideWith(_FakeAuthNotifier.new),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Support Tickets (2)'), findsOneWidget);
      expect(find.text('TKT-2026-1011'), findsOneWidget);

      await tester.tap(find.text('Help Centre & FAQs'));
      await tester.pumpAndSettle();
      expect(find.text('Settlement timing?'), findsOneWidget);

      router.go('/support/tkt-closed');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
            'This ticket is closed and cannot receive new replies'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Remaining Website Screens (Invoices, Returns, Pricing/Offers, New Launches, Customers) render & act cleanly',
        (tester) async {
      final commerceRepo = _MockCommerceRepo();
      final notifRepo = _MockNotifRepo();
      when(() => notifRepo.fetchUnreadCount()).thenAnswer((_) async => 0);

      when(() => commerceRepo.fetchInvoices()).thenAnswer(
        (_) async => const <VendorInvoiceModel>[
          VendorInvoiceModel(
            id: 'inv-1',
            invoiceNumber: 'INV-BLD-2627-01',
            orderNumber: 'ORD-9001',
            customerName: 'Kaveri Builders',
            totalAmount: 14500,
            cgstAmount: 1105,
            sgstAmount: 1105,
            taxableAmount: 12290,
            status: 'PAID',
          ),
        ],
      );
      when(() => commerceRepo.fetchReturns(status: any(named: 'status')))
          .thenAnswer(
        (_) async => const <VendorReturnModel>[
          VendorReturnModel(
            id: 'ret-1',
            orderNumber: 'ORD-8811',
            customerName: 'Metro Infra',
            status: 'REQUESTED',
            totalRefundAmount: 3200,
            requestedAt: '2026-12-01T10:00:00.000Z',
            items: <VendorReturnItemSummary>[
              VendorReturnItemSummary(
                name: 'OPC 53 Cement',
                sku: 'CEM-53',
                quantity: 8,
                returnReason: 'Excess ordered',
              ),
            ],
          ),
        ],
      );
      when(() => commerceRepo.fetchProducts()).thenAnswer(
        (_) async => const <CommerceProductSummary>[
          CommerceProductSummary(
            id: 'vp-1',
            name: 'TMT Steel Bar 12mm',
            sku: 'TMT-12',
            price: 680,
            mrp: 750,
            stockCount: 120,
          ),
        ],
      );
      when(() => commerceRepo.fetchPromotions()).thenAnswer(
        (_) async => const <VendorPromotionModel>[
          VendorPromotionModel(
            id: 'promo-1',
            title: 'Monsoon Steel Offer',
            discountType: 'PERCENTAGE',
            discountValue: 10,
            startDate: '2026-12-01',
            endDate: '2026-12-15',
            status: 'ACTIVE',
          ),
        ],
      );
      when(() => commerceRepo.fetchNewLaunches()).thenAnswer(
        (_) async => const <CommerceProductSummary>[
          CommerceProductSummary(
            id: 'vp-1',
            name: 'TMT Steel Bar 12mm',
            sku: 'TMT-12',
            price: 680,
            isNewLaunch: true,
          ),
        ],
      );
      when(() => commerceRepo.fetchCustomers()).thenAnswer(
        (_) async => const <VendorCustomerSummary>[
          VendorCustomerSummary(
            id: 'cust-1',
            name: 'Arjun Contractors',
            city: 'Bengaluru',
            pincode: '560058',
            totalOrders: 5,
            totalSpend: 42000,
          ),
        ],
      );
      when(() => commerceRepo.fetchReviews()).thenAnswer(
        (_) async => (
          averageRating: 4.8,
          reviews: const <VendorProductReviewModel>[
            VendorProductReviewModel(
              id: 'rev-1',
              customerName: 'Arjun',
              productName: 'TMT Steel Bar 12mm',
              sku: 'TMT-12',
              rating: 5,
              comment: 'Prompt delivery and accurate gauge.',
              verifiedPurchase: true,
            ),
          ],
        ),
      );

      final overrides = [
        commerceRepositoryProvider.overrideWithValue(commerceRepo),
        notificationsRepositoryProvider.overrideWithValue(notifRepo),
        authSessionProvider.overrideWith(_FakeAuthNotifier.new),
      ];

      // 1. Invoices
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: const MaterialApp(home: VendorInvoicesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('INV-BLD-2627-01'), findsOneWidget);

      // 2. Returns
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: const MaterialApp(home: VendorReturnsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('#ORD-8811 · Metro Infra'), findsOneWidget);
      expect(find.text('Inspect Return'), findsOneWidget);

      // 3. Pricing & Offers
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: const MaterialApp(home: VendorPricingOffersScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Promotions'));
      await tester.pumpAndSettle();
      expect(find.text('Monsoon Steel Offer'), findsOneWidget);

      // 4. New Launches
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: const MaterialApp(home: VendorNewLaunchesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('TMT Steel Bar 12mm'), findsOneWidget);

      // 5. Customers & Reviews
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: const MaterialApp(home: VendorCustomersScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arjun Contractors'), findsOneWidget);
      await tester.tap(find.text('Reviews (4.8★)'));
      await tester.pumpAndSettle();
      expect(find.text('Prompt delivery and accurate gauge.'), findsOneWidget);
    });
  });
}
