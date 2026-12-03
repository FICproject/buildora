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
import 'package:buildora_delivery_partner/core/socket/socket_config.dart';
import 'package:buildora_delivery_partner/core/socket/socket_service.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/earnings/presentation/providers/earnings_providers.dart';
import 'package:buildora_delivery_partner/features/earnings/presentation/screens/earnings_dashboard_screen.dart';
import 'package:buildora_delivery_partner/features/earnings/presentation/screens/settlement_detail_screen.dart';
import 'package:buildora_delivery_partner/features/earnings/presentation/screens/settlement_history_screen.dart';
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

class _EarningsHarness {
  late ProviderContainer container;
  late _FakeSocket socket;
  final List<Map<String, dynamic>> summaryQueries = [];
  int summaryCalls = 0;

  bool configuredMode = false;
  bool walletSupported = false;
  bool settlementsSupported = false;
  bool incentivesSupported = false;
  bool sparseOptionalMode = false;

  Future<void> init({
    bool configuredMode = false,
    bool walletSupported = false,
    bool settlementsSupported = false,
    bool incentivesSupported = false,
    bool sparseOptionalMode = false,
  }) async {
    this.configuredMode = configuredMode;
    this.walletSupported = walletSupported;
    this.settlementsSupported = settlementsSupported;
    this.incentivesSupported = incentivesSupported;
    this.sparseOptionalMode = sparseOptionalMode;

    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final secure = SecureStorageService(storage: _MemStorage());
    final tokens = TokenStorage(secure);

    final partnerMap = {
      'id': 'dp-p11-1',
      'tenantId': AppConstants.defaultTenantId,
      'fullName': 'Karthik Finance',
      'phone': '9666655555',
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
      accessToken: 'jwt-p11',
      refreshToken: 'ref-p11',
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

    final bankJson = {
      'isRegistered': true,
      'accountHolderName': 'Karthik Finance',
      'bankName': 'State Bank of India',
      'accountNumberMasked': 'XXXXXXXXXX8900',
      'ifsc': 'SBIN0001234',
      'accountType': 'SAVINGS',
      'verificationStatus': 'VERIFIED',
      'bankProofDocumentStatus': 'APPROVED',
      'kycStatus': 'APPROVED',
      'canEditInKyc': false,
      'editLockReason': 'Bank details are locked after KYC approval.',
    };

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

          if (path == ApiEndpoints.earningsSummary) {
            summaryCalls += 1;
            final qp = Map<String, dynamic>.from(options.queryParameters);
            summaryQueries.add(qp);
            final period = (qp['period'] ?? 'weekly').toString();

            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'configured': this.configuredMode,
                    'period': period,
                    'currency': 'INR',
                    'overview': this.configuredMode
                        ? {
                            'todayEarnings': 480.0,
                            'weekEarnings': 2150.0,
                            'monthEarnings': 8400.0,
                            'periodEarnings': period == 'daily'
                                ? 480.0
                                : (period == 'monthly' ? 8400.0 : 2150.0),
                            'totalEarnings': 12650.0,
                            'pendingEarnings': 450.0,
                            'availableBalance': 1700.0,
                            'totalSettled': 10500.0,
                          }
                        : {
                            'todayEarnings': null,
                            'weekEarnings': null,
                            'monthEarnings': null,
                            'periodEarnings': null,
                            'totalEarnings': null,
                            'pendingEarnings': null,
                            'availableBalance': null,
                            'totalSettled': null,
                          },
                    'deliveredCountInPeriod': 3,
                    'totalCompletedDeliveries': 18,
                    'lastUpdatedAt': '2026-12-03T10:45:00.000Z',
                    'unavailableReason': this.configuredMode
                        ? null
                        : 'Earnings & settlement ledger is not configured yet on the backend.',
                    'bankAccount': this.sparseOptionalMode
                        ? <String, dynamic>{}
                        : bankJson,
                    'capabilities': {
                      'earningsConfigured': this.configuredMode,
                      'walletSupported': this.walletSupported,
                      'settlementsSupported': this.settlementsSupported,
                      'withdrawalSupported': false,
                      'automaticSettlementSupported': false,
                      'incentivesSupported': this.incentivesSupported,
                      'breakdownConfigured': this.configuredMode,
                      'bankRegistrationSupportedInKyc': true,
                      'postKycBankEditSupported': false,
                    },
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.earningsDeliveries) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'configured': this.configuredMode,
                  'currency': 'INR',
                  'items': [
                    {
                      'id': 'earn-vo-1',
                      'vendorOrderId': 'vo-p11-1',
                      'orderNumber': 'ORD-P11-001',
                      'shipmentId': 'shp-p11-1',
                      'vendorName': 'Apex Cements',
                      'deliveryDate': '2026-12-03T08:00:00.000Z',
                      'deliveryStatus': 'COMPLETED',
                      'isMultiVendorSplit': false,
                      'financialStatus':
                          this.configuredMode ? 'AVAILABLE' : 'UNCONFIGURED',
                      'configured': this.configuredMode,
                      'baseEarning': this.configuredMode ? 400.0 : null,
                      'incentive': this.configuredMode ? 80.0 : null,
                      'bonus': null,
                      'deduction': null,
                      'netEarning': this.configuredMode ? 480.0 : null,
                      'currency': 'INR',
                      'breakdown':
                          this.configuredMode && !this.sparseOptionalMode
                              ? [
                                  {
                                    'name': 'Base Delivery Fee',
                                    'amount': 400.0,
                                    'description': 'Standard trip rate',
                                  },
                                  {
                                    'name': 'Peak Incentive',
                                    'amount': 80.0,
                                    'description': 'Morning Dispatch Slot',
                                  },
                                ]
                              : [],
                      'unavailableReason': this.configuredMode
                          ? null
                          : 'Tariff rules await backend configuration.',
                    },
                  ],
                  'pagination': {
                    'page': 1,
                    'limit': 15,
                    'totalItems': 1,
                    'totalPages': 1,
                    'hasNextPage': false,
                    'hasPreviousPage': false,
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.earningsWallet) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'supported': this.walletSupported,
                    'currency': 'INR',
                    'currentBalance': this.walletSupported ? 2150.0 : null,
                    'availableBalance': this.walletSupported ? 1700.0 : null,
                    'pendingBalance': this.walletSupported ? 450.0 : null,
                    'transactions': this.walletSupported
                        ? [
                            {
                              'id': 'wtx-1',
                              'type': 'CREDIT',
                              'amount': 480.0,
                              'status': 'CONFIRMED',
                              'description': 'Trip ORD-P11-001 payout credit',
                              'reference': 'LDG-101',
                              'createdAt': '2026-12-03T08:05:00.000Z',
                            },
                          ]
                        : [],
                    'pagination': {
                      'page': 1,
                      'limit': 15,
                      'totalItems': this.walletSupported ? 1 : 0,
                      'totalPages': this.walletSupported ? 1 : 0,
                      'hasNextPage': false,
                      'hasPreviousPage': false,
                    },
                    'unavailableReason': this.walletSupported
                        ? null
                        : 'A dedicated Delivery Partner Wallet ledger does not exist yet.',
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.earningsSettlements) {
            final qp = Map<String, dynamic>.from(options.queryParameters);
            final status = (qp['status'] ?? 'ALL').toString().toUpperCase();
            final search = (qp['search'] ?? '').toString().toLowerCase().trim();

            final allSetts = this.settlementsSupported
                ? [
                    {
                      'id': 'stl-1',
                      'reference': 'STL-2026-8801',
                      'amount': 10500.0,
                      'currency': 'INR',
                      'status': 'COMPLETED',
                      'initiatedAt': '2026-12-01T10:00:00.000Z',
                      'processedAt': '2026-12-01T12:00:00.000Z',
                      'paymentMethod': 'NEFT',
                      'maskedDestinationAccount': 'XXXXXXXXXX8900',
                    },
                    {
                      'id': 'stl-2',
                      'reference': 'STL-2026-8802',
                      'amount': 950.0,
                      'currency': 'INR',
                      'status': 'FAILED',
                      'initiatedAt': '2026-12-02T10:00:00.000Z',
                      'paymentMethod': 'IMPS',
                      'maskedDestinationAccount': 'XXXXXXXXXX8900',
                      'failureReason':
                          'Beneficiary bank timeout during NPCI switch',
                    },
                  ]
                : <Map<String, dynamic>>[];

            final filtered = allSetts.where((s) {
              if (status != 'ALL' && s['status'] != status) return false;
              if (search.isNotEmpty &&
                  !(s['reference'] as String).toLowerCase().contains(search) &&
                  !(s['id'] as String).toLowerCase().contains(search)) {
                return false;
              }
              return true;
            }).toList();

            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'supported': this.settlementsSupported,
                  'withdrawalSupported': false,
                  'automaticSettlementSupported': this.settlementsSupported,
                  'currency': 'INR',
                  'items': filtered,
                  'pagination': {
                    'page': 1,
                    'limit': 15,
                    'totalItems': filtered.length,
                    'totalPages': filtered.isEmpty ? 0 : 1,
                    'hasNextPage': false,
                    'hasPreviousPage': false,
                  },
                  'bankAccount': bankJson,
                  'unavailableReason': this.settlementsSupported
                      ? null
                      : 'Delivery Partner settlement batches are not configured yet.',
                },
              ),
            );
            return;
          }

          if (path.startsWith('${ApiEndpoints.earningsSettlements}/')) {
            final sid =
                path.substring('${ApiEndpoints.earningsSettlements}/'.length);
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'id': sid,
                    'reference': 'STL-2026-8802',
                    'amount': 950.0,
                    'currency': 'INR',
                    'status': 'FAILED',
                    'initiatedAt': '2026-12-02T10:00:00.000Z',
                    'paymentMethod': 'IMPS',
                    'maskedDestinationAccount': 'XXXXXXXXXX8900',
                    'failureReason':
                        'Beneficiary bank timeout during NPCI switch',
                  },
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.earningsTransactions) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'supported': this.configuredMode,
                  'currency': 'INR',
                  'items': this.configuredMode
                      ? [
                          {
                            'id': 'txn-1',
                            'type': 'CREDIT',
                            'amount': 480.0,
                            'status': 'CONFIRMED',
                            'description': 'Delivery #ORD-P11-001 payout',
                            'reference': 'TXN-001',
                            'createdAt': '2026-12-03T08:05:00.000Z',
                          },
                          {
                            'id': 'txn-2',
                            'type': 'ADJUSTMENT',
                            'amount': -50.0,
                            'status': 'CONFIRMED',
                            'description': 'Late arrival penalty reversal (-)',
                            'reference': 'ADJ-002',
                            'createdAt': '2026-12-03T08:15:00.000Z',
                          },
                        ]
                      : [],
                  'pagination': {
                    'page': 1,
                    'limit': 15,
                    'totalItems': this.configuredMode ? 2 : 0,
                    'totalPages': this.configuredMode ? 1 : 0,
                    'hasNextPage': false,
                    'hasPreviousPage': false,
                  },
                  'unavailableReason': this.configuredMode
                      ? null
                      : 'Delivery Partner financial ledger transactions are not enabled yet.',
                },
              ),
            );
            return;
          }

          if (path == ApiEndpoints.earningsIncentives) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'supported': this.incentivesSupported,
                    'currency': 'INR',
                    'activeCampaigns': this.incentivesSupported
                        ? [
                            {
                              'id': 'inc-1',
                              'title': 'Morning Rush 5 Deliveries',
                              'description':
                                  'Complete 5 dispatches before 11 AM',
                              'status': 'ACTIVE',
                              'rewardAmount': 250.0,
                              'currency': 'INR',
                              'targetCount': 5,
                              'currentCount': 3,
                              'paymentStatus': 'IN_PROGRESS',
                            },
                          ]
                        : [],
                    'completedIncentives': [],
                    'unavailableReason': this.incentivesSupported
                        ? null
                        : 'Delivery Partner incentive campaigns are not configured yet.',
                  },
                },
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
                data: {'message': 'Unhandled $path'},
              ),
            ),
          );
        },
      ),
    );

    final client = ApiClient(config: cfg, tokenStorage: tokens, customDio: dio);
    socket = _FakeSocket(SocketConfig.fromAppConfig(cfg));

    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(tokens),
        apiClientProvider.overrideWithValue(client),
        socketServiceProvider.overrideWithValue(socket),
        earningsEnableSocketProvider.overrideWithValue(true),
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

  testWidgets(
      '1 & 16. Unconfigured backend state displays honest pending ledger banner, masked bank details, and no fake withdrawal CTA on 320x568',
      (tester) async {
    final h = _EarningsHarness();
    await tester.runAsync(() => h.init(configuredMode: false));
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
          home: const EarningsDashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      find.text('Earnings & Payout Ledger Pending Backend Setup'),
      findsOneWidget,
    );
    expect(find.text('Completed in Period: 3'), findsOneWidget);
    expect(find.text('XXXXXXXXXX8900'), findsOneWidget);
    expect(find.text('SBIN0001234'), findsOneWidget);
    expect(find.textContaining('Withdraw'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '2-5 & 12-13. Configured backend populates balances, period filters, delivery breakdown, immutable transactions & incentives',
      (tester) async {
    final h = _EarningsHarness();
    await tester.runAsync(
      () => h.init(
        configuredMode: true,
        walletSupported: true,
        settlementsSupported: true,
        incentivesSupported: true,
      ),
    );
    addTearDown(() => h.dispose());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const EarningsDashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    // Distinct Earned / Pending / Available / Settled cards
    expect(find.text('₹480.00'), findsOneWidget);
    expect(find.text('₹450.00'), findsWidgets);
    expect(find.text('₹1700.00'), findsWidgets);
    expect(find.text('₹10500.00'), findsOneWidget);

    // Switch Daily period filter
    await tester.tap(find.byKey(const Key('earnings_period_daily')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(h.summaryQueries.last['period'], 'daily');

    // Switch to Deliveries tab -> view earning breakdown & no edit controls
    await tester.tap(find.byKey(const Key('earnings_tab_deliveries')));
    await tester.pumpAndSettle();
    expect(find.text('#ORD-P11-001'), findsOneWidget);
    expect(find.text('Base Delivery Fee (Standard trip rate)'), findsOneWidget);
    expect(find.text('Peak Incentive (Morning Dispatch Slot)'), findsOneWidget);

    // Switch to Transactions tab -> see credit + adjustment (immutable)
    await tester.tap(find.byKey(const Key('earnings_tab_transactions')));
    await tester.pumpAndSettle();
    expect(find.text('Delivery #ORD-P11-001 payout'), findsOneWidget);
    expect(find.text('Late arrival penalty reversal (-)'), findsOneWidget);

    // Switch to Incentives tab -> see campaign target & reward without claim button
    await tester.tap(find.byKey(const Key('earnings_tab_incentives')));
    await tester.pumpAndSettle();
    expect(find.text('Morning Rush 5 Deliveries'), findsOneWidget);
    expect(find.text('Progress: 3 / 5'), findsOneWidget);
    expect(find.text('Claim'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '7-8 & 14. Settlement history filter, search, failed reason display & detail view',
      (tester) async {
    final h = _EarningsHarness();
    await tester.runAsync(
      () => h.init(configuredMode: true, settlementsSupported: true),
    );
    addTearDown(() => h.dispose());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SettlementHistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('STL-2026-8801'), findsOneWidget);
    expect(find.text('STL-2026-8802'), findsOneWidget);
    expect(
      find.text('Failure reason: Beneficiary bank timeout during NPCI switch'),
      findsOneWidget,
    );

    // Filter to FAILED
    await tester.tap(find.byKey(const Key('settlement_filter_failed')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('STL-2026-8802'), findsOneWidget);
    expect(find.text('STL-2026-8801'), findsNothing);

    // Render detail view for failed settlement
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SettlementDetailScreen(settlementId: 'stl-2'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(
      find.text('Failure Reason: Beneficiary bank timeout during NPCI switch'),
      findsOneWidget,
    );
    expect(find.text('IMPS'), findsOneWidget);
  });

  test(
      '15-17. Socket.IO triggers backend API refresh rather than local balance mutation, sparse optional payload safe & logout resets state',
      () async {
    final h = _EarningsHarness();
    await h.init(configuredMode: false, sparseOptionalMode: true);
    addTearDown(h.dispose);

    final ctrl = h.container.read(earningsControllerProvider.notifier);
    await ctrl.initialize();
    final beforeCalls = h.summaryCalls;

    // Socket payload carries bogus huge balance, controller MUST ignore payload & refetch backend
    h.socket.emitServer('delivery_partner.earnings.updated', {
      'partnerId': 'dp-p11-1',
      'availableBalance': 999999,
    });
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(h.summaryCalls, greaterThan(beforeCalls));
    expect(
      h.container
          .read(earningsControllerProvider)
          .summary!
          .overview
          .availableBalance,
      isNull,
    );

    await h.container.read(authSessionProvider.notifier).logout();
    final afterLogout = h.container.read(earningsControllerProvider);
    expect(afterLogout.summary, isNull);
    expect(afterLogout.deliveryEarnings, isNull);
  });

  testWidgets('Router replaces Phase 11 Placeholder on /earnings',
      (tester) async {
    final h = _EarningsHarness();
    await tester.runAsync(() => h.init(configuredMode: false));
    addTearDown(() => h.dispose());

    h.container.read(appRouterProvider).go(RoutePaths.earnings);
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

    expect(find.text('Phase 11 Placeholder'), findsNothing);
    expect(find.text('Earnings & Settlements'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
