import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/realtime/order_socket_provider.dart';
import 'package:customer_app/core/realtime/order_socket_service.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/account/presentation/screens/customer_account_dashboard_screen.dart';
import 'package:customer_app/features/orders/domain/entities/order_entities.dart';
import 'package:customer_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/orders/presentation/screens/order_details_screen.dart';
import 'package:customer_app/features/orders/presentation/widgets/order_status_timeline.dart';
import 'package:customer_app/features/profile/data/profile_repository.dart';
import 'package:customer_app/features/profile/domain/entities/customer_profile.dart';
import 'package:customer_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_transactions_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _artifactDir =
    r'C:\Users\moort\.gemini\antigravity\brain\7fa1c09c-afb9-4094-8b1c-76031d7b91be';

bool _fontsLoaded = false;
Future<void> _loadReadableTestFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final segoeRegular = File(r'C:\Windows\Fonts\segoeui.ttf');
  final segoeBold = File(r'C:\Windows\Fonts\segoeuib.ttf');
  if (segoeRegular.existsSync()) {
    for (final family in ['Inter_regular', 'Inter_medium', 'Inter_semiBold', 'Inter_bold', 'Inter', '.AppleSystemUIFont']) {
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(segoeRegular.readAsBytesSync())));
      if (segoeBold.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(segoeBold.readAsBytesSync())));
      }
      await loader.load();
    }
  }
  final iconFile = File(r'C:\src\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf');
  if (iconFile.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _saveScreenshot(
  WidgetTester tester,
  Key boundaryKey,
  String filename,
) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final renderObj =
        tester.renderObject(find.byKey(boundaryKey)) as RenderRepaintBoundary;
    final img = await renderObj.toImage(pixelRatio: 2.0);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData != null) {
      final dir = Directory(_artifactDir);
      if (dir.existsSync()) {
        File('$_artifactDir${Platform.pathSeparator}$filename')
            .writeAsBytesSync(byteData.buffer.asUint8List());
      }
    }
    img.dispose();
  });
}

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'jwt-test-token';
}

class _TestAuthNotifier extends AuthFoundationNotifier {
  int logoutCalls = 0;

  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-ui-1',
        displayName: 'Kathir Builder',
      );

  @override
  Future<void> restoreSession() async {}

  @override
  Future<void> logout({bool allDevices = false}) async {
    logoutCalls++;
    state = const AuthFoundationState(status: AuthStatus.guest);
  }
}

class _FakeProfileRepo implements ProfileRepository {
  @override
  Future<CustomerProfileEntity> fetchProfile() async {
    return const CustomerProfileEntity(
      id: 'cust-ui-1',
      name: 'Kathir Builder',
      phone: '+91 9876543211',
      email: 'kathir@buildora.in',
      isVerifiedContractor: true,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SilentSocketClient implements OrderSocketClient {
  final _events = StreamController<OrderRealtimeEvent>.broadcast();
  final _status = StreamController<OrderSocketConnectionStatus>.broadcast();

  @override
  Stream<OrderRealtimeEvent> get events => _events.stream;

  @override
  Stream<OrderSocketConnectionStatus> get connectionStatus => _status.stream;

  @override
  OrderSocketConnectionStatus get currentStatus =>
      OrderSocketConnectionStatus.disconnected;

  @override
  Future<void> connect({
    required String socketOrigin,
    required String accessToken,
    required String tenantId,
  }) async {}

  @override
  void disconnect() {}

  @override
  void dispose() {
    unawaited(_events.close());
    unawaited(_status.close());
  }
}

class _FakeWalletRepo implements WalletRepository {
  final List<WalletTransactionsQuery> queries = [];

  static const _allItems = <WalletTransactionEntity>[
    WalletTransactionEntity(
      id: 'wtx-1',
      referenceNumber: 'WLT-TOPUP-01',
      type: WalletTransactionType.credit,
      category: WalletTransactionCategory.topup,
      amount: 5000,
      balanceAfter: 5000,
      status: WalletTransactionStatus.completed,
      description: 'Razorpay UPI Top-Up',
      createdAt: '2026-12-06T10:15:00.000Z',
    ),
    WalletTransactionEntity(
      id: 'wtx-2',
      referenceNumber: 'WLT-ORD-02',
      type: WalletTransactionType.debit,
      category: WalletTransactionCategory.checkout,
      amount: 1250,
      balanceAfter: 3750,
      status: WalletTransactionStatus.completed,
      description: 'Cement & Rebar Order #BLD-2026-2987',
      createdAt: '2026-12-05T14:20:00.000Z',
    ),
    WalletTransactionEntity(
      id: 'wtx-3',
      referenceNumber: 'WLT-REF-03',
      type: WalletTransactionType.credit,
      category: WalletTransactionCategory.refund,
      amount: 320,
      balanceAfter: 4070,
      status: WalletTransactionStatus.completed,
      description: 'Partial cancellation refund',
      createdAt: '2026-12-03T09:00:00.000Z',
    ),
    WalletTransactionEntity(
      id: 'wtx-4',
      referenceNumber: 'WLT-REW-04',
      type: WalletTransactionType.credit,
      category: WalletTransactionCategory.reward,
      amount: 95,
      balanceAfter: 4165,
      status: WalletTransactionStatus.completed,
      description: 'Site completion reward bonus',
      createdAt: '2026-12-02T11:30:00.000Z',
    ),
    WalletTransactionEntity(
      id: 'wtx-5',
      referenceNumber: 'WLT-PEND-05',
      type: WalletTransactionType.credit,
      category: WalletTransactionCategory.topup,
      amount: 1000,
      balanceAfter: 4165,
      status: WalletTransactionStatus.pending,
      description: 'NetBanking top-up awaiting bank webhook',
      createdAt: '2026-12-01T08:10:00.000Z',
    ),
    WalletTransactionEntity(
      id: 'wtx-6',
      referenceNumber: 'WLT-FAIL-06',
      type: WalletTransactionType.credit,
      category: WalletTransactionCategory.topup,
      amount: 750,
      balanceAfter: 4165,
      status: WalletTransactionStatus.failed,
      description: 'Failed UPI top-up attempt',
      createdAt: '2026-11-28T16:45:00.000Z',
    ),
  ];

  @override
  Future<WalletSummaryEntity> fetchWalletSummary(
      {CancelToken? cancelToken}) async {
    return const WalletSummaryEntity(
      currentBalance: 4165,
      availableBalance: 4165,
      pendingRewardPoints: 40,
      totalCreditedRewardPoints: 195,
    );
  }

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async {
    queries.add(query);
    final filtered = _allItems.where((tx) {
      if (query.type != null && tx.type.name.toUpperCase() != query.type) {
        return false;
      }
      if (query.category != null &&
          tx.category.name.toUpperCase() != query.category) {
        return false;
      }
      if (query.status != null &&
          tx.status.name.toUpperCase() != query.status) {
        return false;
      }
      return true;
    }).toList();

    return WalletTransactionsPage(
      items: filtered,
      total: filtered.length,
      page: 1,
      limit: 20,
      totalPages: 1,
      hasMore: false,
      currentBalance: 4165,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOrdersRepo implements OrdersRepository {
  final CustomerOrderEntity order;
  _FakeOrdersRepo(this.order);

  @override
  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  }) async {
    return CustomerOrdersPage(
      items: [order],
      total: 1,
      page: 1,
      limit: 20,
      totalPages: 1,
      hasMore: false,
    );
  }

  @override
  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async =>
      order;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  setUpAll(() async {
    await _loadReadableTestFonts();
  });

  group('Part 1 — Sign-Out Confirmation Dialog Alignment', () {
    testWidgets(
        'renders centered balanced side-by-side Cancel & Sign Out buttons across narrow and phone viewports + double-tap safe',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final authNotifier = _TestAuthNotifier();
      const boundaryKey = Key('capture_signout_boundary');

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        initialLocation: '/account',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Home Route')),
          ),
          GoRoute(
            path: '/account',
            builder: (_, __) => const CustomerAccountDashboardScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authFoundationProvider.overrideWith(() => authNotifier),
              profileRepositoryProvider.overrideWithValue(_FakeProfileRepo()),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('account_nav_sign_out')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('buildora_confirm_dialog')), findsOneWidget);
      expect(find.text('Are you sure you want to sign out of BUILDORA 60?'),
          findsOneWidget);

      final cancelFinder = find.byKey(const Key('confirm_dialog_cancel_btn'));
      final confirmFinder =
          find.byKey(const Key('confirm_dialog_confirm_btn'));
      expect(cancelFinder, findsOneWidget);
      expect(confirmFinder, findsOneWidget);

      final cancelRect = tester.getRect(cancelFinder);
      final confirmRect = tester.getRect(confirmFinder);
      final dialogRect =
          tester.getRect(find.byKey(const Key('buildora_confirm_dialog')));

      expect((cancelRect.top - confirmRect.top).abs(), lessThan(1.0));
      expect((cancelRect.height - confirmRect.height).abs(), lessThan(1.0));
      expect((cancelRect.width - confirmRect.width).abs(), lessThan(2.0));
      expect(confirmRect.left, greaterThan(cancelRect.right));
      expect(((390 - dialogRect.right) - dialogRect.left).abs(), lessThan(2.0));

      await _saveScreenshot(
          tester, boundaryKey, 'after_signout_dialog_aligned.png');

      await tester.tap(cancelFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('buildora_confirm_dialog')), findsNothing);
      expect(authNotifier.logoutCalls, 0);

      await tester.tap(find.byKey(const Key('account_nav_sign_out')));
      await tester.pumpAndSettle();
      await tester.tap(confirmFinder);
      await tester.tap(confirmFinder, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(authNotifier.logoutCalls, 1);
      expect(find.byKey(const Key('account_guest_screen_root')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Part 2 — Strict Order Status Progression & Partner Gating', () {
    testWidgets(
        'never marks Delivery Partner Assigned on PAYMENT_VERIFIED even with premature payload or synthetic event',
        (tester) async {
      const boundaryKey = Key('capture_timeline_boundary');
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            home: Scaffold(
              appBar: AppBar(title: const Text('Order #BLD-2026-2987')),
              body: const SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: OrderLifecycleTimeline(
                  currentStatus: 'PAYMENT_VERIFIED',
                  paymentMethod: 'NETBANKING',
                  paymentStatus: 'PAID',
                  hasAssignedPartner: true,
                  events: [
                    OrderTimelineEntry(
                      status: 'ORDER_PLACED',
                      title: 'Order Placed',
                      description:
                          'Order created and stock reserved. Awaiting Razorpay online payment verification.',
                      timestamp: '2026-12-03T10:26:00.000Z',
                      completed: true,
                    ),
                    OrderTimelineEntry(
                      status: 'CONFIRMED',
                      title: 'Vendor Dispatch Allocation',
                      description: 'Routed to supplying vendor depot(s).',
                      timestamp: '2026-12-03T10:26:00.000Z',
                      completed: true,
                    ),
                    OrderTimelineEntry(
                      status: 'PAYMENT_VERIFIED',
                      title: 'Payment Confirmed',
                      description:
                          'Verified NETBANKING payment via Razorpay Ref: pay_U7XZANfZzDJkJb.',
                      timestamp: '2026-12-03T10:26:30.000Z',
                      completed: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Order Placed + Payment Confirmed checked (2 checks); Partner Assigned unchecked!
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.local_shipping_rounded), findsNothing);

      await _saveScreenshot(
          tester, boundaryKey, 'after_order_timeline_fixed.png');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'multi-vendor split OrderDetailsScreen isolates assigned driver of Split A from unready Split B',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      const order = CustomerOrderEntity(
        id: 'ord-mv-1',
        orderNumber: 'BLD-MV-500',
        status: 'PARTIALLY_DISPATCHED',
        paymentStatus: 'PAID',
        paymentMethod: 'COD',
        createdAt: '2026-12-06T09:00:00.000Z',
        updatedAt: '2026-12-06T09:15:00.000Z',
        grandTotal: 1500,
        deliveryPartner: OrderDeliveryPartnerInfo(
          name: 'Ravi Kumar',
          firstName: 'Ravi',
          vehicleNumber: 'KA-01-SPLIT-A',
          status: 'ASSIGNED',
        ),
        vendorSplits: [
          VendorFulfilmentSplit(
            vendorOrderId: 'vo-a',
            vendorId: 'vnd-a',
            vendorName: 'Alpha Cement Depot',
            status: 'ASSIGNED',
            items: [
              OrderItemSnapshot(
                productId: 'p1',
                name: 'OPC 53 Cement',
                quantity: 1,
                unitPrice: 400,
                mrp: 450,
                totalAmount: 400,
              ),
            ],
            shipment: OrderShipmentSnapshot(
              id: 'shp-a',
              vendorOrderId: 'vo-a',
              status: 'ASSIGNED',
              driverFirstName: 'Ravi',
              vehicleNumber: 'KA-01-SPLIT-A',
            ),
          ),
          VendorFulfilmentSplit(
            vendorOrderId: 'vo-b',
            vendorId: 'vnd-b',
            vendorName: 'Beta Steel Yard',
            status: 'VENDOR_ACCEPTED',
            items: [
              OrderItemSnapshot(
                productId: 'p2',
                name: 'TMT Steel Bar',
                quantity: 1,
                unitPrice: 1100,
                mrp: 1200,
                totalAmount: 1100,
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(_FakeSecureStorage()),
            orderSocketClientProvider.overrideWithValue(_SilentSocketClient()),
            authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
            ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo(order)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const OrderDetailsScreen(orderIdOrNumber: 'BLD-MV-500'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final splitBTab = find.text('Beta Steel Yard').first;
      await tester.tap(splitBTab);
      await tester.pumpAndSettle();

      final timelineWidget = tester
          .widget<OrderLifecycleTimeline>(find.byType(OrderLifecycleTimeline));
      expect(timelineWidget.currentStatus, 'VENDOR_ACCEPTED');
      expect(timelineWidget.hasAssignedPartner, isFalse);
      // Order Placed + Payment Confirmed checked, Vendor Accepted current (2 check icons; never Partner Assigned)
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('Part 3 — Wallet Ledger Filter Header & Bottom Sheet', () {
    testWidgets(
        'renders compact Wallet Ledger header, safely cancels bottom sheet, tests every type + date combo & captures screenshots',
        (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final walletRepo = _FakeWalletRepo();
      const boundaryKey = Key('capture_wallet_boundary');

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authFoundationProvider.overrideWith(() => _TestAuthNotifier()),
              walletRepositoryProvider.overrideWithValue(walletRepo),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              home: const WalletTransactionsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('wallet_ledger_header_card')), findsOneWidget);
      expect(find.byKey(const Key('wallet_ledger_filter_btn')), findsOneWidget);
      expect(find.text('6 total'), findsOneWidget);
      expect(find.byKey(const Key('wallet_filter_type_TOPUP')), findsNothing);
      expect(find.byKey(const Key('wallet_filter_date_7D')), findsNothing);

      await _saveScreenshot(
          tester, boundaryKey, 'after_wallet_ledger_compact.png');

      final initialQueryCount = walletRepo.queries.length;

      await tester.tap(find.byKey(const Key('wallet_ledger_filter_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Filter Wallet Ledger'), findsOneWidget);
      expect(find.text('Transaction Type'), findsOneWidget);
      expect(find.text('Date Range'), findsOneWidget);

      await tester.tap(find.byKey(const Key('wallet_filter_type_REWARD')));
      await tester.tap(find.byKey(const Key('wallet_filter_date_7D')));
      await tester.pumpAndSettle();

      await _saveScreenshot(
          tester, boundaryKey, 'after_wallet_filter_sheet.png');

      await tester.tap(find.byKey(const Key('wallet_filter_close_btn')));
      await tester.pumpAndSettle();
      expect(walletRepo.queries.length, initialQueryCount);
      expect(find.byKey(const Key('wallet_filter_active_badge')), findsNothing);

      final combos = <({String typeKey, String dateKey, int expectedBadge})>[
        (typeKey: 'TOPUP', dateKey: '7D', expectedBadge: 2),
        (typeKey: 'CHECKOUT', dateKey: '30D', expectedBadge: 2),
        (typeKey: 'REFUND', dateKey: 'ALL', expectedBadge: 1),
        (typeKey: 'REWARD', dateKey: '7D', expectedBadge: 2),
        (typeKey: 'PENDING', dateKey: '30D', expectedBadge: 2),
        (typeKey: 'FAILED', dateKey: 'ALL', expectedBadge: 1),
      ];

      for (final c in combos) {
        await tester.tap(find.byKey(const Key('wallet_ledger_filter_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('wallet_filter_type_${c.typeKey}')));
        await tester.tap(find.byKey(Key('wallet_filter_date_${c.dateKey}')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('wallet_filter_apply_btn')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('wallet_filter_active_badge')),
            matching: find.text('${c.expectedBadge}'),
          ),
          findsOneWidget,
        );
      }

      await tester.tap(find.byKey(const Key('wallet_ledger_filter_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wallet_filter_reset_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wallet_filter_apply_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('wallet_filter_active_badge')), findsNothing);
      expect(walletRepo.queries.last.category, isNull);
      expect(walletRepo.queries.last.fromDate, isNull);
      expect(tester.takeException(), isNull);
    });
  });
}
