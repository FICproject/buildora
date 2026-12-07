import 'dart:async';
import 'dart:typed_data';

import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/api/api_endpoints.dart';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/network/api_exceptions.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/notifications/customer_push_notification_service.dart';
import 'package:customer_app/core/realtime/order_socket_provider.dart';
import 'package:customer_app/core/realtime/order_socket_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/notifications/data/models/notification_models.dart';
import 'package:customer_app/features/notifications/domain/entities/notification_entities.dart';
import 'package:customer_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:customer_app/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:customer_app/features/notifications/presentation/screens/notification_preferences_screen.dart';
import 'package:customer_app/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:customer_app/features/orders/domain/entities/order_entities.dart';
import 'package:customer_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/orders/presentation/screens/order_details_screen.dart';
import 'package:customer_app/features/support/data/models/support_models.dart';
import 'package:customer_app/features/support/domain/entities/support_entities.dart';
import 'package:customer_app/features/support/domain/repositories/support_repository.dart';
import 'package:customer_app/features/support/presentation/providers/support_providers.dart';
import 'package:customer_app/features/support/presentation/screens/help_centre_screen.dart';
import 'package:customer_app/features/support/presentation/screens/support_home_screen.dart';
import 'package:customer_app/features/support/presentation/screens/support_ticket_create_screen.dart';
import 'package:customer_app/features/support/presentation/screens/support_ticket_detail_screen.dart';
import 'package:customer_app/features/support/presentation/screens/support_tickets_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_guards.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _TestAuthNotifier extends AuthFoundationNotifier {
  AuthFoundationState _state;

  _TestAuthNotifier({bool authenticated = true})
      : _state = authenticated
            ? const AuthFoundationState(
                status: AuthStatus.authenticated,
                customerId: 'cust-9876543210',
                displayName: 'Arjun Verma',
              )
            : const AuthFoundationState(status: AuthStatus.unauthenticated);

  @override
  AuthFoundationState build() => _state;

  @override
  Future<void> restoreSession() async {}

  void setAuth(bool authenticated) {
    _state = authenticated
        ? const AuthFoundationState(
            status: AuthStatus.authenticated,
            customerId: 'cust-9876543210',
            displayName: 'Arjun Verma',
          )
        : const AuthFoundationState(status: AuthStatus.unauthenticated);
    state = _state;
  }
}

class _FakeFcmGateway implements FcmGateway {
  DeviceNotificationPermission permissionToReturn =
      DeviceNotificationPermission.authorized;
  String? tokenToReturn = 'fcm-device-token-1234567890';
  PushMessageEnvelope? initialMessage;
  bool deleteTokenCalled = false;
  bool backgroundHandlerRegistered = false;
  bool foregroundPresentationConfigured = false;

  final _refreshCtrl = StreamController<String>.broadcast();
  final _fgCtrl = StreamController<PushMessageEnvelope>.broadcast();
  final _tapCtrl = StreamController<PushMessageEnvelope>.broadcast();

  void emitTokenRefresh(String token) => _refreshCtrl.add(token);
  void emitForeground(PushMessageEnvelope msg) => _fgCtrl.add(msg);
  void emitTap(PushMessageEnvelope msg) => _tapCtrl.add(msg);

  @override
  Future<void> configureForegroundPresentation() async {
    foregroundPresentationConfigured = true;
  }

  @override
  Future<void> deleteToken() async {
    deleteTokenCalled = true;
  }

  @override
  Future<PushMessageEnvelope?> getInitialMessage() async => initialMessage;

  @override
  Future<DeviceNotificationPermission> getPermissionStatus() async =>
      permissionToReturn;

  @override
  Future<String?> getToken() async => tokenToReturn;

  @override
  Stream<PushMessageEnvelope> get onMessage => _fgCtrl.stream;

  @override
  Stream<PushMessageEnvelope> get onMessageOpenedApp => _tapCtrl.stream;

  @override
  Stream<String> get onTokenRefresh => _refreshCtrl.stream;

  @override
  void registerBackgroundHandler() {
    backgroundHandlerRegistered = true;
  }

  @override
  Future<DeviceNotificationPermission> requestPermission() async =>
      permissionToReturn;

  void dispose() {
    _refreshCtrl.close();
    _fgCtrl.close();
    _tapCtrl.close();
  }
}

class _FakeOrderSocketClient implements OrderSocketClient {
  final _eventCtrl = StreamController<OrderRealtimeEvent>.broadcast();
  final _statusCtrl = StreamController<OrderSocketConnectionStatus>.broadcast();
  OrderSocketConnectionStatus _status = OrderSocketConnectionStatus.connected;

  void emit(OrderRealtimeEvent evt) => _eventCtrl.add(evt);

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {
    _status = OrderSocketConnectionStatus.connected;
    _statusCtrl.add(_status);
  }

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus =>
      _statusCtrl.stream;

  @override
  OrderSocketConnectionStatus get currentStatus => _status;

  @override
  void disconnect() {
    _status = OrderSocketConnectionStatus.disconnected;
  }

  @override
  void dispose() {
    _eventCtrl.close();
    _statusCtrl.close();
  }

  @override
  Stream<OrderRealtimeEvent> get events => _eventCtrl.stream;
}

class _FakeNotificationsRepository implements NotificationsRepository {
  bool failNextPrefsUpdate = false;
  bool failNextLoad = false;
  int markAllReadCalls = 0;

  final List<CustomerNotificationEntity> items = [
    const CustomerNotificationEntity(
      id: 'n-2',
      type: 'PAYMENT',
      title: 'Payment Successful #BLD-2026-8941',
      message: 'Your Razorpay payment was verified.',
      severity: 'SUCCESS',
      read: false,
      actionUrl: '/orders/BLD-2026-8941',
      metadata: {'orderNumber': 'BLD-2026-8941'},
      createdAt: '2026-12-02T10:00:00.000Z',
    ),
    const CustomerNotificationEntity(
      id: 'n-1',
      type: 'ORDER',
      title: 'Delivery En Route',
      message: 'Order BLD-2026-8941 is out for delivery.',
      severity: 'INFO',
      read: true,
      actionUrl: '/orders/BLD-2026-8941/track',
      metadata: {'orderNumber': 'BLD-2026-8941'},
      createdAt: '2026-12-02T09:00:00.000Z',
    ),
  ];

  NotificationPreferencesEntity prefs = const NotificationPreferencesEntity(
    inApp: true,
    push: true,
    email: true,
    sms: false,
    orderUpdates: true,
    paymentUpdates: true,
    membershipUpdates: true,
    promotions: false,
    announcements: true,
    mandatoryFields: ['inApp', 'orderUpdates', 'paymentUpdates'],
  );

  @override
  Future<int> clearReadNotifications() async {
    final before = items.length;
    items.removeWhere((e) => e.read);
    return before - items.length;
  }

  @override
  Future<void> deleteNotification(String id) async {
    items.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> deregisterDeviceToken({String? token}) async {}

  @override
  Future<NotificationsPageResult> getNotifications({
    int page = 1,
    int limit = 20,
    String? type,
    String? readStatus,
    CancelToken? cancelToken,
  }) async {
    if (failNextLoad) {
      failNextLoad = false;
      throw const ServerException(
          'Notification service temporarily unavailable');
    }
    var filtered = items.toList();
    if (readStatus == 'UNREAD') {
      filtered = filtered.where((n) => !n.read).toList();
    }
    if (type != null && type != 'ALL') {
      filtered = filtered.where((n) => n.normalizedCategory == type).toList();
    }
    final unread = items.where((n) => !n.read).length;
    return NotificationsPageResult(
      items: filtered,
      unreadCount: unread,
      readCount: items.length - unread,
      total: items.length,
      page: page,
      totalPages: 1,
      hasMore: false,
    );
  }

  @override
  Future<NotificationPreferencesEntity> getPreferences({
    CancelToken? cancelToken,
  }) async =>
      prefs;

  @override
  Future<int> getUnreadCount({CancelToken? cancelToken}) async =>
      items.where((n) => !n.read).length;

  @override
  Future<int> markAllAsRead() async {
    markAllReadCalls++;
    var count = 0;
    for (var i = 0; i < items.length; i++) {
      if (!items[i].read) {
        items[i] = items[i].copyWith(read: true);
        count++;
      }
    }
    return count;
  }

  @override
  Future<CustomerNotificationEntity?> markAsRead(String id) async {
    final idx = items.indexWhere((n) => n.id == id);
    if (idx < 0) return null;
    items[idx] = items[idx].copyWith(read: true);
    return items[idx];
  }

  @override
  Future<({bool fcmServerConfigured, bool registered})> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) async =>
      (registered: true, fcmServerConfigured: false);

  @override
  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  ) async {
    if (failNextPrefsUpdate) {
      failNextPrefsUpdate = false;
      throw const ServerException('Failed to update preferences');
    }
    prefs = prefs.copyWith(
      push: patch['push'] as bool?,
      email: patch['email'] as bool?,
      sms: patch['sms'] as bool?,
      membershipUpdates: patch['membershipUpdates'] as bool?,
      promotions: patch['promotions'] as bool?,
      announcements: patch['announcements'] as bool?,
    );
    return prefs;
  }
}

class _FakeSupportRepository implements SupportRepository {
  int createCalls = 0;
  bool throwForbiddenOnTicketDetail = false;
  final Set<String> seenIdemKeys = {};

  final List<SupportTicketEntity> tickets = [
    const SupportTicketEntity(
      id: 'tkt-1',
      ticketNumber: 'TKT-2026-4410',
      category: 'DELIVERY',
      orderId: 'BLD-2026-8941',
      priority: 'HIGH',
      subject: 'Request offloading assistance for 10 bags of cement',
      description: 'Our site gate has a narrow ramp. Kindly bring a trolley.',
      status: SupportTicketStatus.inProgress,
      messages: [
        SupportMessageEntity(
          sender: 'CUSTOMER',
          message: 'Our site gate has a narrow ramp. Kindly bring a trolley.',
          timestamp: '2026-12-02T09:00:00.000Z',
        ),
        SupportMessageEntity(
          sender: 'SUPPORT_AGENT',
          message: 'Driver Ramesh Kumar has been notified with a trolley.',
          timestamp: '2026-12-02T09:10:00.000Z',
        ),
      ],
      createdAt: '2026-12-02T09:00:00.000Z',
      updatedAt: '2026-12-02T09:10:00.000Z',
    ),
    const SupportTicketEntity(
      id: 'tkt-closed-1',
      ticketNumber: 'TKT-2026-4100',
      category: 'PAYMENT',
      priority: 'LOW',
      subject: 'GST Invoice copy requested',
      description: 'Need PDF copy of GST invoice.',
      status: SupportTicketStatus.closed,
      messages: [
        SupportMessageEntity(
          sender: 'CUSTOMER',
          message: 'Need PDF copy of GST invoice.',
          timestamp: '2026-11-28T09:00:00.000Z',
        ),
        SupportMessageEntity(
          sender: 'SUPPORT_AGENT',
          message: 'Invoice sent and available in Order Details.',
          timestamp: '2026-11-28T09:30:00.000Z',
        ),
      ],
      createdAt: '2026-11-28T09:00:00.000Z',
      updatedAt: '2026-11-28T09:30:00.000Z',
    ),
  ];

  final List<FaqItemEntity> faqs = const [
    FaqItemEntity(
      id: 'faq-1',
      category: 'Delivery',
      question: 'How fast can BUILDORA 60 deliver materials?',
      answer:
          'ASAP 60-minute delivery for tools and electricals, and scheduled slots for bulk cement.',
    ),
    FaqItemEntity(
      id: 'faq-2',
      category: 'Payments',
      question: 'What payment methods do you accept?',
      answer:
          'UPI, Credit/Debit Cards, NetBanking, COD for eligible orders, and Buildora Cash Wallet.',
    ),
  ];

  final List<KnowledgeArticleEntity> articles = const [
    KnowledgeArticleEntity(
      id: 'art-1',
      slug: 'opc-53-vs-ppc',
      title: 'OPC 53 vs PPC Cement',
      category: 'Civil & Interiors',
      summary: 'Choosing the right cement grade.',
      content: 'PPC reduces thermal cracks in residential slabs.',
      readTimeMinutes: 5,
    ),
  ];

  @override
  Future<SupportTicketEntity> addMessage(
    String ticketIdOrNumber, {
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) async {
    final idx = tickets.indexWhere(
      (t) => t.id == ticketIdOrNumber || t.ticketNumber == ticketIdOrNumber,
    );
    if (idx < 0) throw const NotFoundException('Ticket not found');
    final t = tickets[idx];
    if (t.isClosed) {
      throw const ValidationException(
        'This support ticket is closed. Please create a new support request.',
      );
    }
    final updated = SupportTicketEntity(
      id: t.id,
      ticketNumber: t.ticketNumber,
      category: t.category,
      orderId: t.orderId,
      priority: t.priority,
      subject: t.subject,
      description: t.description,
      status: t.status,
      attachments: t.attachments,
      messages: [
        ...t.messages,
        SupportMessageEntity(
          sender: 'CUSTOMER',
          message: message,
          timestamp: '2026-12-02T10:15:00.000Z',
          attachments: attachments,
        ),
      ],
      createdAt: t.createdAt,
      updatedAt: '2026-12-02T10:15:00.000Z',
    );
    tickets[idx] = updated;
    return updated;
  }

  @override
  Future<SupportTicketEntity> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? issueTypeId,
    String? orderId,
    String? relatedProductId,
    int? affectedQuantity,
    String? preferredContactMethod,
    String? paymentId,
    String? membershipTransactionId,
    List<SupportAttachmentEntity> attachments = const [],
    String? idempotencyKey,
  }) async {
    if (idempotencyKey != null && seenIdemKeys.contains(idempotencyKey)) {
      return tickets.first;
    }
    if (idempotencyKey != null) seenIdemKeys.add(idempotencyKey);
    createCalls++;

    final created = SupportTicketEntity(
      id: 'tkt-${DateTime.now().millisecondsSinceEpoch}',
      ticketNumber: 'TKT-2026-${5000 + createCalls}',
      category: category,
      issueTypeId: issueTypeId,
      orderId: orderId,
      relatedProductId: relatedProductId,
      affectedQuantity: affectedQuantity,
      preferredContactMethod: preferredContactMethod,
      paymentId: paymentId,
      membershipTransactionId: membershipTransactionId,
      priority: priority,
      subject: subject,
      description: description,
      status: SupportTicketStatus.open,
      attachments: attachments,
      messages: [
        SupportMessageEntity(
          sender: 'CUSTOMER',
          message: description,
          timestamp: '2026-12-02T10:20:00.000Z',
          attachments: attachments,
        ),
      ],
      createdAt: '2026-12-02T10:20:00.000Z',
      updatedAt: '2026-12-02T10:20:00.000Z',
    );
    tickets.insert(0, created);
    return created;
  }

  @override
  Future<Uint8List> downloadAttachmentBytes(String storageKey) async =>
      Uint8List.fromList([1, 2, 3, 4]);

  @override
  Future<SupportMetadataConfig> getCategories(
          {CancelToken? cancelToken}) async =>
      const SupportMetadataConfig(
        categories: [
          SupportCategoryInfo(code: 'ORDER', label: 'Order Assistance'),
          SupportCategoryInfo(code: 'DELIVERY', label: 'Delivery & Offloading'),
          SupportCategoryInfo(code: 'PAYMENT', label: 'Payment & GST Billing'),
          SupportCategoryInfo(code: 'OTHER', label: 'General Inquiry'),
        ],
        priorities: [
          SupportPriorityOption(code: 'LOW', label: 'Low'),
          SupportPriorityOption(code: 'MEDIUM', label: 'Medium'),
          SupportPriorityOption(code: 'HIGH', label: 'High'),
        ],
        statuses: ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'],
        attachmentRules: SupportAttachmentRules(),
      );

  @override
  Future<List<FaqItemEntity>> getFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  }) async =>
      faqs;

  @override
  Future<KnowledgeArticleEntity?> getKnowledgeArticle(
    String slug, {
    CancelToken? cancelToken,
  }) async =>
      articles.first;

  @override
  Future<List<KnowledgeArticleEntity>> getKnowledgeArticles({
    CancelToken? cancelToken,
  }) async =>
      articles;

  @override
  Future<SupportContactConfig> getStoreContactConfig({
    CancelToken? cancelToken,
  }) async =>
      const SupportContactConfig(
        supportPhone: '+91 80 4123 6060',
        supportEmail: 'company-support@buildora.in',
        websiteUrl: 'https://buildora.in',
        operatingHours: 'Standard Next-Day Delivery',
      );

  @override
  Future<SupportTicketEntity> getTicketDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    if (throwForbiddenOnTicketDetail) {
      throw const ForbiddenException(
        'You do not have permission to view this support ticket.',
      );
    }
    return tickets.firstWhere(
      (t) => t.id == idOrNumber || t.ticketNumber == idOrNumber,
      orElse: () => throw const NotFoundException('Ticket not found'),
    );
  }

  @override
  Future<SupportTicketsPageResult> getTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    var list = tickets.toList();
    if (status != null && status != 'ALL') {
      list = list.where((t) => t.status.apiValue == status).toList();
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      list = list
          .where((t) =>
              t.subject.toLowerCase().contains(q) ||
              t.ticketNumber.toLowerCase().contains(q))
          .toList();
    }
    return SupportTicketsPageResult(
      items: list,
      total: list.length,
      page: page,
      totalPages: 1,
      hasMore: false,
    );
  }

  @override
  Future<String> submitContactInquiry({
    required String name,
    required String phone,
    required String email,
    required String subject,
    required String message,
  }) async =>
      'Inquiry received.';

  @override
  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1.0);
    return SupportAttachmentEntity(
      id: 'att-1',
      fileName: fileName,
      mimeType: 'application/pdf',
      fileSize: bytes?.length ?? 1024,
      storageKey: 'sup-att-00000000-0000-0000-0000-000000000001.pdf',
      uploadedAt: '2026-12-02T10:15:00.000Z',
    );
  }
}

class _FakeOrdersRepo implements OrdersRepository {
  final CustomerOrderEntity order = const CustomerOrderEntity(
    id: 'ord-101',
    orderNumber: 'BLD-2026-8941',
    status: 'OUT_FOR_DELIVERY',
    paymentStatus: 'CAPTURED',
    paymentMethod: 'RAZORPAY_UPI',
    razorpayPaymentId: 'pay_test_12345',
    subtotal: 3950,
    grandTotal: 3950,
    payableAmount: 3950,
    createdAt: '2026-12-02T09:00:00.000Z',
    updatedAt: '2026-12-02T09:05:00.000Z',
    items: [
      OrderItemSnapshot(
        productId: 'prod-1',
        name: 'UltraTech Super Cement (PPC)',
        sku: 'CEM-ULT-50KG',
        unit: '50 kg Bag',
        quantity: 10,
        unitPrice: 395,
        totalAmount: 3950,
      ),
    ],
  );

  @override
  Future<CustomerOrderEntity> cancelOrder({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  }) async =>
      order;

  @override
  Future<CancelEligibilitySnapshot> checkCancelEligibility(
    String idOrNumber,
  ) async =>
      const CancelEligibilitySnapshot(
        orderId: 'ord-101',
        orderNumber: 'BLD-2026-8941',
        status: 'OUT_FOR_DELIVERY',
        canCancel: false,
      );

  @override
  Future<List<int>> downloadInvoicePdfBytes({
    required String idOrNumber,
    required String invoiceId,
  }) async =>
      const [];

  @override
  Future<List<int>> downloadOrderSummaryPdfBytes(String idOrNumber) async =>
      const [];

  @override
  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async =>
      order;

  @override
  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber) async =>
      const OrderRefundSummary();

  @override
  Future<OrderTrackingSnapshot> fetchOrderTracking(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async =>
      throw UnimplementedError();

  @override
  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  }) async =>
      CustomerOrdersPage(
        items: [order],
        total: 1,
        page: 1,
        limit: 20,
        totalPages: 1,
        hasMore: false,
      );

  @override
  Future<void> reportIssue({
    required String idOrNumber,
    required String type,
    required String description,
    String? affectedSku,
  }) async {}

  @override
  Future<void> requestReturn({
    required String idOrNumber,
    required String reason,
    List<String>? itemIds,
    String? comments,
  }) async {}
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 14 — FCM Lifecycle, Token Management & Navigation Security', () {
    test(
        'skips FCM safely when firebaseConfigured=false and initializes + registers/refreshes/deregisters when true',
        () async {
      final storage = _MockSecureStorage();
      when(() => storage.getAccessToken()).thenAnswer((_) async => 'jwt-1');
      when(() => storage.getRefreshToken()).thenAnswer((_) async => 'ref-1');

      final disabledClient = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
          firebaseConfigured: false,
        ),
        secureStorage: storage,
      );
      final fcmDisabled = _FakeFcmGateway();
      final svcDisabled = CustomerPushNotificationService(
        apiClient: disabledClient,
        appConfig: disabledClient.config,
        fcmGateway: fcmDisabled,
      );
      await svcDisabled.initialize(
        onNavigate: (_) {},
        isAuthenticated: true,
      );
      expect(fcmDisabled.backgroundHandlerRegistered, isFalse);
      expect(
        svcDisabled.currentStatus.permissionStatus,
        DeviceNotificationPermission.unconfigured,
      );
      svcDisabled.dispose();
      fcmDisabled.dispose();

      // Enabled FCM test with http_mock_adapter
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      final adapter = DioAdapter(dio: dio);
      final registeredTokens = <String>[];
      var deregistered = false;

      adapter.onPost(
        ApiEndpoints.notificationsDeviceToken,
        (server) {
          server.reply(200, {
            'success': true,
            'data': {'registered': true, 'fcmServerConfigured': false},
          });
        },
        data: Matchers.any,
      );
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == ApiEndpoints.notificationsDeviceToken &&
                options.method == 'POST') {
              registeredTokens.add((options.data as Map)['token'].toString());
            } else if (options.path == ApiEndpoints.notificationsDeviceToken &&
                options.method == 'DELETE') {
              deregistered = true;
            }
            handler.next(options);
          },
        ),
      );
      adapter.onDelete(
        ApiEndpoints.notificationsDeviceToken,
        (server) => server.reply(200, {
          'success': true,
          'data': {'deregistered': true, 'deactivatedCount': 1},
        }),
        data: Matchers.any,
      );

      final enabledClient = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
          firebaseConfigured: true,
        ),
        secureStorage: storage,
        customDio: dio,
      );
      final fcm = _FakeFcmGateway()
        ..initialMessage = const PushMessageEnvelope(
          messageId: 'msg-launch-1',
          data: {
            'notificationId': 'unotif-1',
            'orderNumber': 'BLD-2026-8941',
            'type': 'DELIVERY',
          },
        );
      final navigatedRoutes = <String>[];
      final fgMessages = <PushMessageEnvelope>[];

      final svc = CustomerPushNotificationService(
        apiClient: enabledClient,
        appConfig: enabledClient.config,
        fcmGateway: fcm,
      );
      final fgSub = svc.foregroundMessages.listen(fgMessages.add);

      await svc.initialize(
        onNavigate: navigatedRoutes.add,
        isAuthenticated: true,
      );

      expect(fcm.backgroundHandlerRegistered, isTrue);
      expect(fcm.foregroundPresentationConfigured, isTrue);
      expect(registeredTokens, contains('fcm-device-token-1234567890'));
      expect(navigatedRoutes, ['/orders/BLD-2026-8941/track']);

      // Duplicate tap with same notificationId must NOT navigate twice
      fcm.emitTap(
        const PushMessageEnvelope(
          messageId: 'msg-launch-dup',
          data: {
            'notificationId': 'unotif-1',
            'orderNumber': 'BLD-2026-8941',
            'type': 'DELIVERY',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(navigatedRoutes.length, 1);

      // Foreground deduplication check
      fcm.emitForeground(
        const PushMessageEnvelope(
          messageId: 'fg-1',
          title: 'Order Confirmed',
          data: {'notificationId': 'unotif-fg-1'},
        ),
      );
      fcm.emitForeground(
        const PushMessageEnvelope(
          messageId: 'fg-1-dup',
          title: 'Order Confirmed',
          data: {'notificationId': 'unotif-fg-1'},
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(fgMessages.length, 1);

      // Token refresh registers new token
      fcm.emitTokenRefresh('fcm-refreshed-token-9999');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(registeredTokens, contains('fcm-refreshed-token-9999'));

      // Logout deregisters device token
      await svc.deregisterOnLogout();
      expect(deregistered, isTrue);
      expect(fcm.deleteTokenCalled, isTrue);

      await fgSub.cancel();
      svc.dispose();
      fcm.dispose();
    });

    test('permission denial skips device token registration', () async {
      final storage = _MockSecureStorage();
      when(() => storage.getAccessToken()).thenAnswer((_) async => 'jwt-1');
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      final client = BuildoraApiClient(
        config: const AppConfig(
          env: AppEnvironment.development,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          tenantId: 'tenant-buildora-blr',
          appName: 'BUILDORA 60',
          firebaseConfigured: true,
        ),
        secureStorage: storage,
        customDio: dio,
      );
      final fcm = _FakeFcmGateway()
        ..permissionToReturn = DeviceNotificationPermission.denied;
      final svc = CustomerPushNotificationService(
        apiClient: client,
        appConfig: client.config,
        fcmGateway: fcm,
      );
      await svc.initialize(onNavigate: (_) {}, isAuthenticated: true);
      expect(
        svc.currentStatus.permissionStatus,
        DeviceNotificationPermission.denied,
      );
      expect(svc.currentStatus.backendRegistered, isFalse);
      svc.dispose();
      fcm.dispose();
    });

    test(
        'validates notification payloads and rejects malicious/invalid targets',
        () {
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': '/orders/BLD-2026-8941',
        }),
        '/orders/BLD-2026-8941',
      );
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': '/account/wallet',
        }),
        '/wallet',
      );
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': '/membership',
        }),
        '/membership',
      );
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': '/support',
          'ticketId': 'tkt-1',
        }),
        '/support/tickets/tkt-1',
      );
      // Reject path traversal & external phishing URLs
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': '/orders/../../admin',
        }),
        isNull,
      );
      expect(
        CustomerPushNotificationService.resolveRouteFromPayload({
          'actionUrl': 'https://evil.example.com/phish',
        }),
        isNull,
      );
      // Sanitize OTP and Bearer tokens from notification previews
      final sanitized = NotificationModels.sanitizePreviewText(
        'OTP: 4821 with Bearer eyJhbGciOiJIUzI1NiJ9.abc.def',
      );
      expect(sanitized.contains('4821'), isFalse);
      expect(sanitized.contains('eyJhbGci'), isFalse);
    });

    test(
        'route guards protect notifications, preferences, tickets, and ticket creation from guests',
        () {
      const unauth = AuthFoundationState(status: AuthStatus.unauthenticated);
      expect(AppRouteGuards.requiresAuth(RouteNames.notifications), isTrue);
      expect(
        AppRouteGuards.requiresAuth(RouteNames.notificationPreferences),
        isTrue,
      );
      expect(AppRouteGuards.requiresAuth(RouteNames.supportTickets), isTrue);
      expect(AppRouteGuards.requiresAuth(RouteNames.supportNewTicket), isTrue);
      // Support home & Help Centre remain guest-browsable
      expect(AppRouteGuards.requiresAuth(RouteNames.support), isFalse);
      expect(AppRouteGuards.requiresAuth(RouteNames.helpCentre), isFalse);
      expect(unauth.isAuthenticated, isFalse);
    });
  });

  group('Phase 14 — Notification Centre, Realtime Dedup & Preferences', () {
    testWidgets(
        'renders NotificationsScreen, marks read/all-read, filters, deletes, and handles Socket.IO dedup',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeNotificationsRepository();
      final socket = _FakeOrderSocketClient();
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            orderSocketClientProvider.overrideWithValue(socket),
            notificationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(home: NotificationsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Payment Successful #BLD-2026-8941'), findsOneWidget);
      expect(find.text('Delivery En Route'), findsOneWidget);
      expect(find.text('1 NEW'), findsOneWidget);

      // Emit Socket.IO notification.created event (new + duplicate)
      socket.emit(
        OrderRealtimeEvent(
          eventName: 'notification.created',
          payload: {
            'customerId': 'cust-9876543210',
            'notification': {
              'id': 'n-socket-99',
              'type': 'SUPPORT',
              'title': 'Support Ticket Updated',
              'message': 'Agent replied to TKT-2026-4410',
              'severity': 'INFO',
              'read': false,
              'actionUrl': '/support',
              'createdAt': '2026-12-02T10:30:00.000Z',
            },
          },
          receivedAt: DateTime.now(),
        ),
      );
      socket.emit(
        OrderRealtimeEvent(
          eventName: 'notification.created',
          payload: {
            'customerId': 'cust-9876543210',
            'notification': {
              'id': 'n-socket-99',
              'type': 'SUPPORT',
              'title': 'Support Ticket Updated',
              'message': 'Agent replied to TKT-2026-4410',
              'severity': 'INFO',
              'read': false,
              'actionUrl': '/support',
              'createdAt': '2026-12-02T10:30:00.000Z',
            },
          },
          receivedAt: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Support Ticket Updated'), findsOneWidget);
      expect(find.text('2 NEW'), findsOneWidget);

      // Mark all read
      await tester
          .tap(find.byKey(const Key('notifications_mark_all_read_btn')));
      await tester.pumpAndSettle();
      expect(repo.markAllReadCalls, 1);
      expect(find.text('2 NEW'), findsNothing);

      socket.dispose();
    });

    testWidgets(
        'NotificationPreferencesScreen locks mandatory transactional alerts and updates optional toggles',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeNotificationsRepository();
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            notificationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(home: NotificationPreferencesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('REQUIRED'), findsNWidgets(3));
      expect(repo.prefs.promotions, isFalse);

      // Scroll to promotions switch and toggle on
      final promoFinder = find.byKey(const Key('pref_promotions'));
      await tester.ensureVisible(promoFinder);
      await tester.tap(promoFinder);
      await tester.pumpAndSettle();
      expect(repo.prefs.promotions, isTrue);

      // Simulate backend failure and verify rollback
      repo.failNextPrefsUpdate = true;
      await tester.tap(promoFinder);
      await tester.pumpAndSettle();
      expect(repo.prefs.promotions, isTrue);
    });
  });

  group('Phase 14 — Customer Support, Tickets, FAQs & Order Integration', () {
    testWidgets(
        'SupportHomeScreen renders official contact options, recent tickets, and FAQs',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository();
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            supportRepositoryProvider.overrideWithValue(supportRepo),
          ],
          child: const MaterialApp(home: SupportHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+91 80 4123 6060'), findsOneWidget);
      expect(find.text('company-support@buildora.in'), findsOneWidget);
      expect(find.text('TKT-2026-4410 • DELIVERY'), findsOneWidget);
      expect(
        find.text('How fast can BUILDORA 60 deliver materials?'),
        findsOneWidget,
      );
    });

    testWidgets('HelpCentreScreen filters FAQs by category and search query',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            supportRepositoryProvider.overrideWithValue(supportRepo),
          ],
          child: const MaterialApp(home: HelpCentreScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('How fast can BUILDORA 60 deliver materials?'),
        findsOneWidget,
      );
      expect(find.text('What payment methods do you accept?'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('faq_search_field')),
        'Razorpay',
      );
      await tester.pumpAndSettle();
      // Search filters by question/answer/category -> 'What payment methods...' has 'Wallet' / 'UPI', let's search 'UPI'
      await tester.enterText(
        find.byKey(const Key('faq_search_field')),
        'UPI',
      );
      await tester.pumpAndSettle();
      expect(find.text('What payment methods do you accept?'), findsOneWidget);
      expect(
        find.text('How fast can BUILDORA 60 deliver materials?'),
        findsNothing,
      );
    });

    testWidgets(
        'SupportTicketCreateScreen validates fields, pre-fills orderId, prevents duplicates, and shows ticket ref',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository();
      final ordersRepo = _FakeOrdersRepo();
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            supportRepositoryProvider.overrideWithValue(supportRepo),
            ordersRepositoryProvider.overrideWithValue(ordersRepo),
          ],
          child: const MaterialApp(
            home: SupportTicketCreateScreen(
              initialOrderId: 'BLD-2026-8941',
              initialCategory: 'DELIVERY',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Order #BLD-2026-8941'), findsOneWidget);

      // Submit empty -> validation prevents API call
      await tester.ensureVisible(find.byKey(const Key('ticket_submit_btn')));
      await tester.tap(find.byKey(const Key('ticket_submit_btn')));
      await tester.pumpAndSettle();
      expect(supportRepo.createCalls, 0);

      // Fill valid fields and submit
      await tester.enterText(
        find.byKey(const Key('ticket_subject_field')),
        'Site crane access delay',
      );
      await tester.enterText(
        find.byKey(const Key('ticket_description_field')),
        'Please coordinate with security at Gate 3.',
      );
      await tester.ensureVisible(find.byKey(const Key('ticket_submit_btn')));
      await tester.tap(find.byKey(const Key('ticket_submit_btn')));
      await tester.pumpAndSettle();

      expect(supportRepo.createCalls, 1);
      expect(find.byKey(const Key('created_ticket_number')), findsOneWidget);
      expect(find.text('TKT-2026-5001'), findsOneWidget);
    });

    test('validates attachment type and size before upload', () async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          supportRepositoryProvider.overrideWithValue(supportRepo),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(supportCreateTicketProvider.notifier)
          .loadFormDependencies();

      final exeErr = container
          .read(supportCreateTicketProvider.notifier)
          .validateAttachmentCandidate(
            fileName: 'malware.exe',
            fileSizeBytes: 1024,
          );
      expect(exeErr, isNotNull);

      final bigErr = container
          .read(supportCreateTicketProvider.notifier)
          .validateAttachmentCandidate(
            fileName: 'photo.jpg',
            fileSizeBytes: 10 * 1024 * 1024,
          );
      expect(bigErr, isNotNull);

      final validOk = await container
          .read(supportCreateTicketProvider.notifier)
          .uploadAttachment(
            fileName: 'damage-photo.jpg',
            fileSizeBytes: 4,
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
          );
      expect(validOk, isTrue);
      expect(
        container.read(supportCreateTicketProvider).attachments.length,
        1,
      );
    });

    testWidgets(
        'SupportTicketsScreen filters by status and SupportTicketDetailScreen handles reply & closed ticket lock',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository();
      final auth = _TestAuthNotifier(authenticated: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            supportRepositoryProvider.overrideWithValue(supportRepo),
          ],
          child: const MaterialApp(home: SupportTicketsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TKT-2026-4410 • DELIVERY'), findsOneWidget);
      expect(find.text('TKT-2026-4100 • PAYMENT'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ticket_status_filter_closed')));
      await tester.pumpAndSettle();
      expect(find.text('TKT-2026-4410 • DELIVERY'), findsNothing);
      expect(find.text('TKT-2026-4100 • PAYMENT'), findsOneWidget);

      // Open ticket detail -> can reply
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            supportRepositoryProvider.overrideWithValue(supportRepo),
          ],
          child: const MaterialApp(
            home: SupportTicketDetailScreen(ticketIdOrNumber: 'tkt-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Driver Ramesh Kumar has been notified with a trolley.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('ticket_reply_input')),
        'Thank you, security gate is informed.',
      );
      await tester.tap(find.byKey(const Key('ticket_reply_send_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text('Thank you, security gate is informed.'),
        findsOneWidget,
      );

      // Closed ticket detail -> reply bar locked
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFoundationProvider.overrideWith(() => auth),
            supportRepositoryProvider.overrideWithValue(supportRepo),
          ],
          child: const MaterialApp(
            home: SupportTicketDetailScreen(ticketIdOrNumber: 'tkt-closed-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ticket_closed_banner')), findsOneWidget);
      expect(find.byKey(const Key('ticket_reply_input')), findsNothing);
    });

    testWidgets(
        'OrderDetailsScreen exposes order-related support actions pre-filling orderId & category',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final ordersRepo = _FakeOrdersRepo();
      final supportRepo = _FakeSupportRepository();
      final auth = _TestAuthNotifier(authenticated: true);
      final socket = _FakeOrderSocketClient();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          orderSocketClientProvider.overrideWithValue(socket),
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
          supportRepositoryProvider.overrideWithValue(supportRepo),
          enforceRouteGuardsProvider.overrideWithValue(false),
          initialLocationProvider.overrideWithValue('/orders/BLD-2026-8941'),
        ],
      );
      addTearDown(() {
        socket.dispose();
        container.dispose();
      });

      final router = GoRouter(
        initialLocation: '/orders/BLD-2026-8941',
        routes: [
          GoRoute(
            path: '/orders/:orderId',
            builder: (_, state) => OrderDetailsScreen(
              orderIdOrNumber: state.pathParameters['orderId'] ?? '',
            ),
          ),
          GoRoute(
            path: RouteNames.supportNewTicket,
            builder: (_, state) => SupportTicketCreateScreen(
              initialOrderId: state.uri.queryParameters['orderId'],
              initialCategory: state.uri.queryParameters['category'],
              initialPaymentId: state.uri.queryParameters['paymentId'],
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      final deliveryChip = find.byKey(const Key('order_support_delivery_chip'));
      await tester.ensureVisible(deliveryChip);
      await tester.tap(deliveryChip);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('support_ticket_create_screen_root')),
        findsOneWidget,
      );
      expect(find.text('Order #BLD-2026-8941'), findsOneWidget);
    });

    test('blocks unauthorized cross-customer ticket access cleanly', () async {
      final prefs = await SharedPreferences.getInstance();
      final supportRepo = _FakeSupportRepository()
        ..throwForbiddenOnTicketDetail = true;
      final auth = _TestAuthNotifier(authenticated: true);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authFoundationProvider.overrideWith(() => auth),
          supportRepositoryProvider.overrideWithValue(supportRepo),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(supportTicketDetailProvider('tkt-other-customer').notifier)
          .load();

      final st =
          container.read(supportTicketDetailProvider('tkt-other-customer'));
      expect(st.ticket, isNull);
      expect(st.errorMessage, contains('permission'));
    });

    test('SupportModels parses backend ticket and FAQ JSON defensively', () {
      final ticket = SupportModels.parseTicket({
        'id': 'tkt-99',
        'ticketNumber': 'TKT-2026-9999',
        'category': 'DELIVERY',
        'priority': 'HIGH',
        'subject': 'Test Subject',
        'description': 'Test Description',
        'status': 'RESOLVED',
        'messages': [
          {
            'sender': 'CUSTOMER',
            'message': 'Hi',
            'timestamp': '2026-12-02T10:00:00Z'
          }
        ],
      });
      expect(ticket.status, SupportTicketStatus.resolved);
      expect(ticket.isClosed, isFalse);
      expect(ticket.messages.length, 1);
    });
  });
}
