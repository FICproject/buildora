import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/config/app_config.dart';
import 'package:vendor_app/core/config/environment.dart';
import 'package:vendor_app/core/network/api_client.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/utils/app_logger.dart';
import 'package:vendor_app/features/earnings/data/earnings_api_service.dart';
import 'package:vendor_app/features/earnings/data/earnings_repository.dart';
import 'package:vendor_app/features/earnings/data/models/earnings_models.dart';
import 'package:vendor_app/features/earnings/domain/earnings_validators.dart';
import 'package:vendor_app/features/earnings/presentation/providers/earnings_providers.dart';
import 'package:vendor_app/features/earnings/presentation/screens/vendor_earnings_screen.dart';
import 'package:vendor_app/features/earnings/presentation/screens/vendor_settlement_detail_screen.dart';

class _MockEarningsRepository extends Mock implements EarningsRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _MockSecureStorage extends Mock implements SecureStorageService {}

class _MockPreferences extends Mock implements PreferencesService {}

FinancialSummaryModel _sampleSummary({
  bool bankVerified = true,
  double availableBalance = 18500,
}) {
  return FinancialSummaryModel(
    totalSales: 40000,
    todaySales: 5000,
    thisMonthSales: 25000,
    grossOrderValue: 47200,
    totalEligibleEarnings: 33500,
    holdingPendingDeliveryEarnings: 9000,
    availableBalance: availableBalance,
    pendingPayout: 5000,
    completedPayout: 10000,
    platformCommission: 2400,
    taxDeducted: 400,
    refundDeductions: 1200,
    totalDeductions: 4000,
    netEarnings: 36000,
    failedPayoutCount: 1,
    failedPayoutAmount: 2000,
    commissionRatePercent: 6,
    tdsRatePercent: 1,
    lastUpdated: '2026-12-03T10:30:00Z',
    bankAccount: MaskedBankAccount(
      accountHolderName: 'Apex Suppliers Pvt Ltd',
      bankName: 'HDFC Bank',
      accountNumberMasked: '•••• 4321',
      ifsc: 'HDFC0001234',
      accountType: 'CURRENT',
      isVerified: bankVerified,
      verificationStatus: bankVerified ? 'VERIFIED' : 'PENDING',
    ),
    orderBreakdowns: const <OrderFinancialBreakdown>[
      OrderFinancialBreakdown(
        orderId: 'vord-1',
        orderNumber: 'BLD-8100',
        parentOrderId: 'ord-8100',
        isMultiVendorOrder: true,
        parentOrderTotal: 52000,
        orderDate: '2026-12-03T08:00:00Z',
        subtotal: 20000,
        gstAmount: 3600,
        grossTotal: 23600,
        commissionAmount: 1200,
        tdsAmount: 200,
        netEligibleAmount: 18600,
        paymentMethod: 'RAZORPAY',
        paymentStatus: 'PAID',
        fulfilmentStatus: 'DELIVERED',
        settlementStatus: 'ELIGIBLE',
      ),
    ],
    refundAdjustments: const <RefundAdjustmentRecord>[
      RefundAdjustmentRecord(
        id: 'adj-1',
        orderId: 'vord-2',
        orderNumber: 'BLD-8095',
        type: 'RETURN_REFUND',
        amount: 1200,
        reason: 'Damaged cement bags returned',
        status: 'COMPLETED',
        timestamp: '2026-12-02T14:00:00Z',
      ),
    ],
  );
}

VendorSettlementModel _sampleSettlement({
  String id = 'stl-1',
  String settlementNumber = 'SETTL-BLD-9001',
  SettlementStatusFilter status = SettlementStatusFilter.failed,
  String? failureReason = 'IFSC beneficiary mismatch at NPCI',
}) {
  return VendorSettlementModel(
    id: id,
    settlementNumber: settlementNumber,
    vendorId: 'vnd-a',
    period: '25 Nov 2026 - 02 Dec 2026',
    orderCount: 4,
    grossRevenue: 20000,
    platformCommission: 1200,
    taxDeductions: 200,
    netPayable: 18600,
    status: status,
    rawStatus: status.apiValue,
    utr: status == SettlementStatusFilter.paid ? 'NEFT99887766' : null,
    failureReason: failureReason,
    createdAt: '2026-12-03T06:00:00Z',
    maskedDestinationBank: const MaskedBankAccount(
      bankName: 'HDFC Bank',
      accountNumberMasked: '•••• 4321',
      ifsc: 'HDFC0001234',
      isVerified: true,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(FinancialPeriodFilter.all);
    registerFallbackValue(SettlementStatusFilter.all);
  });

  group('Phase 11 Financial Models & Validators', () {
    test(
        'enforces bank verification, balance bounds, masking, and safe missing fields',
        () {
      final unverified = _sampleSummary(bankVerified: false);
      expect(EarningsValidators.canRequestPayout(unverified), isFalse);
      expect(
        EarningsValidators.getPayoutBlockingReason(unverified),
        contains('verified by Admin'),
      );

      final verified =
          _sampleSummary(bankVerified: true, availableBalance: 5000);
      expect(EarningsValidators.canRequestPayout(verified), isTrue);
      expect(
        EarningsValidators.validatePayoutAmount('6500', availableBalance: 5000),
        contains('exceeds available balance'),
      );
      expect(
        EarningsValidators.validatePayoutAmount('5000', availableBalance: 5000),
        isNull,
      );

      // Missing optional fields never crash parsing, raw account number stays masked
      final minimal = FinancialSummaryModel.fromJson(const <String, dynamic>{
        'grossSales': 12000,
        'bankAccount': <String, dynamic>{
          'bankName': 'SBI',
          'accountNumber': '123456789012',
          'ifsc': 'SBIN0001234',
        },
      });
      expect(minimal.totalSales, 12000);
      expect(minimal.bankAccount.accountNumberMasked, '•••• 9012');
      expect(minimal.walletCapability.vendorWalletSupported, isFalse);
    });
  });

  group('Phase 11 API & Controller Idempotency / Socket Sync', () {
    test('attaches Idempotency-Key on payout and prevents duplicate submission',
        () async {
      final secure = _MockSecureStorage();
      final prefs = _MockPreferences();
      when(() => secure.readAccessToken()).thenAnswer((_) async => 'tok-11');
      when(() => prefs.getTenantId()).thenReturn('tenant-1');

      String? capturedKey;
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/settlements/request-payout')) {
              capturedKey = options.headers['Idempotency-Key']?.toString();
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'success': true,
                    'message': 'Payout submitted',
                    'data': <String, dynamic>{
                      'id': 'stl-new',
                      'settlementNumber': 'SETTL-BLD-999',
                      'status': 'PROCESSING',
                      'netPayable': 10000,
                    },
                  },
                ),
              );
              return;
            }
            handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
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
        secureStorage: secure,
        preferences: prefs,
        logger: AppLogger(enabled: false),
        onSessionExpired: () async {},
        dioOverride: dio,
        refreshDioOverride: dio,
      );

      final remoteRepo =
          RemoteEarningsRepository(EarningsApiService(apiClient));
      final payout = await remoteRepo.requestPayout(
        amount: 10000,
        idempotencyKey: 'pay-idem-1',
      );
      expect(capturedKey, 'pay-idem-1');
      expect(payout.settlement.status, SettlementStatusFilter.processing);
    });

    test(
        'prevents double payout submission & refreshes on Socket.IO settlement event',
        () async {
      final repo = _MockEarningsRepository();
      final socket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

      when(
        () => repo.fetchFinancialSummary(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
        ),
      ).thenAnswer((_) async => _sampleSummary());
      when(
        () => repo.fetchSettlements(
          status: any(named: 'status'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => SettlementListPage(
          items: <VendorSettlementModel>[_sampleSettlement()],
          total: 1,
        ),
      );

      final payoutCompleter = Completer<PayoutRequestResult>();
      when(
        () => repo.requestPayout(
          amount: 18500,
          idempotencyKey: any(named: 'idempotencyKey'),
        ),
      ).thenAnswer((_) => payoutCompleter.future);

      final container = ProviderContainer(
        overrides: [
          earningsRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(() async {
        await streamCtrl.close();
        container.dispose();
      });

      final ctrl = container.read(earningsControllerProvider.notifier);
      await ctrl.initialize();

      final f1 = ctrl.requestPayout(amount: 18500);
      final f2 = ctrl.requestPayout(amount: 18500);
      expect(await f2, isFalse);

      payoutCompleter.complete(
        PayoutRequestResult(
          settlement:
              _sampleSettlement(status: SettlementStatusFilter.processing),
          message: 'Payout submitted',
        ),
      );
      expect(await f1, isTrue);

      // Delayed / realtime socket event triggers fresh REST reload
      streamCtrl.add(
        SocketEventEnvelope(
          eventName: SocketEvents.settlementStatusUpdated,
          payload: const <String, dynamic>{'settlementId': 'stl-1'},
          receivedAt: DateTime(2026, 12, 3),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(
        () => repo.fetchFinancialSummary(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
        ),
      ).called(greaterThanOrEqualTo(3));
    });
  });

  group('Phase 11 Widget & Navigation Tests', () {
    testWidgets(
        'VendorEarningsScreen displays overview, order ledger, failed settlements + detail, and masked bank payout',
        (tester) async {
      final repo = _MockEarningsRepository();
      final socket = _MockSocketService();
      final streamCtrl = StreamController<SocketEventEnvelope>.broadcast();
      when(() => socket.events).thenAnswer((_) => streamCtrl.stream);

      when(
        () => repo.fetchFinancialSummary(
          period: any(named: 'period'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
        ),
      ).thenAnswer((_) async => _sampleSummary());
      when(
        () => repo.fetchSettlements(
          status: any(named: 'status'),
          search: any(named: 'search'),
          dateFrom: any(named: 'dateFrom'),
          dateTo: any(named: 'dateTo'),
          page: any(named: 'page'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer(
        (_) async => SettlementListPage(
          items: <VendorSettlementModel>[_sampleSettlement()],
          total: 1,
        ),
      );
      when(() => repo.fetchSettlementById('stl-1'))
          .thenAnswer((_) async => _sampleSettlement());

      final router = GoRouter(
        initialLocation: '/earnings',
        routes: <RouteBase>[
          GoRoute(
            path: '/earnings',
            builder: (_, __) => const VendorEarningsScreen(),
          ),
          GoRoute(
            path: '/earnings/settlements/:settlementId',
            builder: (_, state) => VendorSettlementDetailScreen(
              settlementId: state.pathParameters['settlementId']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            earningsRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(socket),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Overview tab
      expect(find.text('Payments & Settlements'), findsOneWidget);
      expect(find.text('₹40,000'), findsOneWidget);
      expect(find.text('₹18,500'), findsOneWidget);
      final verticalOverviewScroll = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(
        find.text('Vendor Wallet & Ledger Integration'),
        200,
        scrollable: verticalOverviewScroll.first,
      );
      expect(
          find.textContaining('Vendor Wallet ledger service'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Damaged cement bags returned'),
        200,
        scrollable: verticalOverviewScroll.first,
      );
      expect(
          find.textContaining('Damaged cement bags returned'), findsOneWidget);

      // Order Ledger tab
      await tester.tap(find.text('Order Ledger'));
      await tester.pumpAndSettle();
      expect(find.text('#BLD-8100'), findsOneWidget);
      expect(find.textContaining('Multi-Vendor Split'), findsOneWidget);

      // Settlements tab & Detail screen
      await tester.tap(find.text('Settlements'));
      await tester.pumpAndSettle();
      expect(find.text('SETTL-BLD-9001'), findsOneWidget);
      expect(
        find.text('Failure Reason: IFSC beneficiary mismatch at NPCI'),
        findsOneWidget,
      );
      await tester.tap(find.text('SETTL-BLD-9001'));
      await tester.pumpAndSettle();
      expect(find.text('Settlement Details'), findsOneWidget);
      expect(find.text('IFSC beneficiary mismatch at NPCI'), findsOneWidget);

      // Back to Bank & Payout tab
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bank & Payout'));
      await tester.pumpAndSettle();
      expect(find.text('HDFC Bank · •••• 4321'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);

      await streamCtrl.close();
    });
  });
}
