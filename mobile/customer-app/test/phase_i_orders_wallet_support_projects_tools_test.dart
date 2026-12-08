import 'dart:typed_data';
import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/core/storage/local_cache_service.dart';
import 'package:customer_app/features/cart/domain/entities/cart_entities.dart';
import 'package:customer_app/features/cart/domain/repositories/cart_repository.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_providers.dart';
import 'package:customer_app/features/filters/domain/entities/filter_entities.dart';
import 'package:customer_app/features/orders/domain/entities/order_entities.dart';
import 'package:customer_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/orders/presentation/screens/order_details_screen.dart';
import 'package:customer_app/features/projects/presentation/providers/projects_providers.dart';
import 'package:customer_app/features/projects/presentation/screens/projects_screen.dart';
import 'package:customer_app/features/search/domain/entities/search_entities.dart';
import 'package:customer_app/features/search/domain/repositories/search_repository.dart';
import 'package:customer_app/features/search/presentation/providers/search_providers.dart';
import 'package:customer_app/features/support/domain/entities/support_entities.dart';
import 'package:customer_app/features/support/domain/repositories/support_repository.dart';
import 'package:customer_app/features/support/presentation/providers/support_providers.dart';
import 'package:customer_app/features/support/presentation/screens/about_screen.dart';
import 'package:customer_app/features/support/presentation/screens/help_centre_screen.dart';
import 'package:customer_app/features/support/presentation/screens/support_ticket_create_screen.dart';
import 'package:customer_app/features/tools/domain/construction_calculator_engine.dart';
import 'package:customer_app/features/tools/domain/material_estimators_engine.dart';
import 'package:customer_app/features/tools/presentation/screens/home_construction_calculator_screen.dart';
import 'package:customer_app/features/tools/presentation/screens/material_estimator_screen.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/features/wallet/presentation/screens/wallet_transactions_screen.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PhaseIWalletRepo implements WalletRepository {
  final List<WalletTransactionsQuery> recordedQueries = [];

  @override
  Future<WalletSummaryEntity> fetchWalletSummary(
      {CancelToken? cancelToken}) async {
    return const WalletSummaryEntity(
      currentBalance: 2500,
      availableBalance: 2500,
      pendingRewardPoints: 40,
      totalCreditedRewardPoints: 120,
    );
  }

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async {
    recordedQueries.add(query);
    return const WalletTransactionsPage(
      items: [
        WalletTransactionEntity(
          id: 'tx-rew-1',
          referenceNumber: 'TX-REW-1',
          type: WalletTransactionType.credit,
          category: WalletTransactionCategory.reward,
          amount: 45,
          balanceAfter: 2500,
          status: WalletTransactionStatus.completed,
          description: 'Order Delivery Reward Points',
          createdAt: '2026-12-06T10:00:00.000Z',
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      totalPages: 1,
      hasMore: false,
      currentBalance: 2500,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PhaseIOrdersRepo implements OrdersRepository {
  final CustomerOrderEntity order;
  _PhaseIOrdersRepo(this.order);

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
  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber) async =>
      const OrderRefundSummary();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PhaseISupportRepo implements SupportRepository {
  String? capturedCategory;
  String? capturedIssueTypeId;
  String? capturedOrderId;
  String? capturedRelatedProductId;
  int? capturedAffectedQuantity;
  String? capturedPreferredContactMethod;

  @override
  Future<SupportMetadataConfig> getCategories({CancelToken? cancelToken}) async {
    return const SupportMetadataConfig(
      categories: [
        SupportCategoryInfo(
          code: 'PRODUCT',
          label: 'Damaged / Wrong Material',
          issueTypes: [
            SupportIssueTypeInfo(
              id: 'damaged_goods',
              label: 'Damaged Material on Site',
              defaultPriority: 'URGENT',
            ),
            SupportIssueTypeInfo(
              id: 'shortage_qty',
              label: 'Missing Units in Dispatch',
              defaultPriority: 'HIGH',
            ),
          ],
        ),
      ],
      priorities: [
        SupportPriorityOption(code: 'LOW', label: 'Low (General)'),
        SupportPriorityOption(code: 'NORMAL', label: 'Normal (Standard)'),
        SupportPriorityOption(code: 'HIGH', label: 'High (Urgent Site Need)'),
        SupportPriorityOption(code: 'URGENT', label: 'Urgent (Critical)'),
      ],
      refundPolicySummary:
          'Refund & return requests undergo specialist review before approval.',
    );
  }

  @override
  Future<SupportContactConfig> getStoreContactConfig(
          {CancelToken? cancelToken}) async =>
      const SupportContactConfig(
        legalName: 'BUILDORA 60 Technologies Pvt Ltd',
        cityState: 'Bengaluru, Karnataka',
        supportPhone: '1800-60-28453',
        supportEmail: 'support@buildora.com',
      );

  @override
  Future<List<KnowledgeArticleEntity>> getKnowledgeArticles(
      {CancelToken? cancelToken}) async {
    return const [
      KnowledgeArticleEntity(
        id: 'art-1',
        slug: 'opc-vs-ppc-cement',
        title: 'OPC vs PPC Cement for Slab Casting',
        category: 'Concrete',
        summary: 'Structural hydration & curing guide for RCC roofs.',
        content: 'Use PPC for plastering & mass concrete; check IS 1489 specs.',
        readTimeMinutes: 5,
        tags: ['Cement', 'IS 456'],
        publishedAt: '05 Dec 2026',
      ),
      KnowledgeArticleEntity(
        id: 'art-2',
        slug: 'tmt-fe550d-selection',
        title: 'Why Fe 550D TMT Matters in Seismic Zones',
        category: 'Steel',
        summary: 'Elongation ratios & bend-rebend testing explained.',
        content: 'Choose BIS 1786 certified Fe 550D bars.',
        readTimeMinutes: 4,
        tags: ['TMT', 'Steel'],
        publishedAt: '04 Dec 2026',
      ),
    ];
  }

  @override
  Future<List<FaqItemEntity>> getFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<SupportTicketsPageResult> getTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async =>
      const SupportTicketsPageResult(items: [], total: 0);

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
    capturedCategory = category;
    capturedIssueTypeId = issueTypeId;
    capturedOrderId = orderId;
    capturedRelatedProductId = relatedProductId;
    capturedAffectedQuantity = affectedQuantity;
    capturedPreferredContactMethod = preferredContactMethod;
    return SupportTicketEntity(
      id: 'tkt-i-1',
      ticketNumber: 'TKT-I-901',
      category: category,
      issueTypeId: issueTypeId,
      orderId: orderId,
      relatedProductId: relatedProductId,
      affectedQuantity: affectedQuantity,
      preferredContactMethod: preferredContactMethod,
      priority: priority,
      subject: subject,
      description: description,
      status: SupportTicketStatus.open,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PhaseICartRepo implements CartRepository {
  final List<({String productId, int? quantity})> addedRequests = [];

  @override
  Future<CartSnapshot> fetchServerCart({CancelToken? cancelToken}) async =>
      const CartSnapshot();

  @override
  Future<CartSnapshot> addServerCartItem({
    required String productId,
    String? variantId,
    int? quantity,
    double? expectedUnitPrice,
  }) async {
    addedRequests.add((productId: productId, quantity: quantity));
    return const CartSnapshot();
  }

  @override
  List<CartItemEntity> loadLocalGuestCart() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PhaseISearchRepo implements SearchRepository {
  final List<CatalogProductItem> catalogItems;
  _PhaseISearchRepo(this.catalogItems);

  @override
  Future<PaginatedProductsResult> searchAndFilterProducts({
    required ActiveCatalogFilters filters,
    required int page,
    required int limit,
    CancelToken? cancelToken,
  }) async {
    return PaginatedProductsResult(
      items: catalogItems,
      total: catalogItems.length,
      page: page,
      limit: limit,
      totalPages: 1,
    );
  }

  @override
  List<String> loadRecentSearches() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StaticAuthNotifier extends AuthFoundationNotifier {
  @override
  AuthFoundationState build() => const AuthFoundationState(
        status: AuthStatus.authenticated,
        customerId: 'cust-i-1',
        displayName: 'Vikram Contractor',
      );
}

void main() {
  final sampleOrder = CustomerOrderEntity(
    id: 'ord-i-1',
    orderNumber: 'BLD-9001',
    status: 'CONFIRMED',
    paymentStatus: 'PAID',
    paymentMethod: 'RAZORPAY',
    createdAt: '2026-12-06T09:00:00.000Z',
    updatedAt: '2026-12-06T09:10:00.000Z',
    grandTotal: 4500,
    payableAmount: 4500,
    subtotal: 3950,
    gstTotal: 550,
    items: const [
      OrderItemSnapshot(
        productId: 'prod-cement-1',
        sku: 'UT-PPC-50',
        name: 'UltraTech Super PPC 50kg',
        quantity: 10,
        unit: 'Bag',
        unitPrice: 395,
        totalAmount: 3950,
      ),
    ],
  );

  const sampleCatalogItem = CatalogProductItem(
    id: 'prod-cement-1',
    slug: 'ultratech-super-cement-ppc-50kg',
    name: 'UltraTech Super Cement PPC (50kg)',
    brand: 'UltraTech',
    mainCategoryName: 'Cement',
    mainCategorySlug: 'cement-concrete',
    unit: 'Bag (50kg)',
    price: 395,
    mrp: 440,
    availableStock: 500,
  );

  Future<ProviderContainer> buildBaseContainer({
    _PhaseIWalletRepo? walletRepo,
    _PhaseIOrdersRepo? ordersRepo,
    _PhaseISupportRepo? supportRepo,
    _PhaseICartRepo? cartRepo,
    _PhaseISearchRepo? searchRepo,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [
        localCacheProvider.overrideWithValue(LocalCacheService(prefs)),
        authFoundationProvider.overrideWith(_StaticAuthNotifier.new),
        walletRepositoryProvider
            .overrideWithValue(walletRepo ?? _PhaseIWalletRepo()),
        ordersRepositoryProvider
            .overrideWithValue(ordersRepo ?? _PhaseIOrdersRepo(sampleOrder)),
        supportRepositoryProvider
            .overrideWithValue(supportRepo ?? _PhaseISupportRepo()),
        cartRepositoryProvider.overrideWithValue(cartRepo ?? _PhaseICartRepo()),
        searchRepositoryProvider.overrideWithValue(
          searchRepo ?? _PhaseISearchRepo([sampleCatalogItem]),
        ),
      ],
    );
  }

  test('MaterialEstimatorsEngine & ConstructionCalculatorEngine math parity', () {
    final concrete = MaterialEstimatorsEngine.calculateConcrete(30, 20, 5);
    expect(concrete.areaSqFt, 600);
    expect(concrete.cementBags, greaterThan(50));

    final paint = MaterialEstimatorsEngine.calculatePaint(1200, coats: 2);
    expect(paint.wallAreaSqFt, 3840);
    expect(paint.paintLitres, greaterThan(20));

    final tiles = MaterialEstimatorsEngine.calculateTiles(16, 14);
    expect(tiles.floorAreaSqFt, 224);
    expect(tiles.tileBoxes, greaterThan(10));

    final waterproof = MaterialEstimatorsEngine.calculateWaterproofing(40, 25);
    expect(waterproof.areaSqFt, 1000);

    final ply = MaterialEstimatorsEngine.calculatePlywood(8, 7);
    expect(ply.plywoodSheets8x4, greaterThan(4));

    final estimate = ConstructionCalculatorEngine.calculate(
      stateName: 'Karnataka',
      cityName: 'Bengaluru',
      builtUpArea: 1200,
    );
    expect(estimate.builtUpAreaSqFt, 1200);
    expect(estimate.categories.length, 13);
    expect(estimate.totalEstimatedCost, greaterThan(2000000));
  });

  testWidgets('Wallet Rewards filter option in bottom sheet queries REWARD category',
      (tester) async {
    final walletRepo = _PhaseIWalletRepo();
    final container = await buildBaseContainer(walletRepo: walletRepo);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: WalletTransactionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('wallet_ledger_filter_btn')), findsOneWidget);
    expect(find.byKey(const Key('wallet_filter_type_REWARD')), findsNothing);

    await tester.tap(find.byKey(const Key('wallet_ledger_filter_btn')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('wallet_filter_type_REWARD')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wallet_filter_apply_btn')));
    await tester.pumpAndSettle();

    expect(
      walletRepo.recordedQueries.any((q) => q.category == 'REWARD'),
      isTrue,
    );
  });

  testWidgets(
      'OrderDetailsScreen always shows Report Damaged / Missing & per-item Get Support',
      (tester) async {
    final container = await buildBaseContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: OrderDetailsScreen(orderIdOrNumber: 'BLD-9001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('order_details_issue_btn')), findsOneWidget);
    expect(
      find.byKey(const Key('order_item_support_btn_prod-cement-1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SupportTicketCreateScreen captures issueType, productId, qty & contact method',
      (tester) async {
    final supportRepo = _PhaseISupportRepo();
    final container = await buildBaseContainer(supportRepo: supportRepo);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: SupportTicketCreateScreen(
            initialCategory: 'PRODUCT',
            initialOrderId: 'BLD-9001',
            initialProductId: 'prod-cement-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ticket_issue_type_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('ticket_refund_policy_banner')), findsOneWidget);
    expect(find.byKey(const Key('ticket_product_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('ticket_affected_qty_field')), findsOneWidget);
    expect(
      find.byKey(const Key('ticket_contact_method_dropdown')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('ticket_subject_field')).first,
      'Damaged cement bags',
    );
    await tester.enterText(
      find.byKey(const Key('ticket_description_field')).first,
      '4 cement bags torn during rain transit at Gate B.',
    );

    final submitBtn = find.byKey(const Key('ticket_submit_btn'));
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(supportRepo.capturedCategory, 'PRODUCT');
    expect(supportRepo.capturedIssueTypeId, 'damaged_goods');
    expect(supportRepo.capturedOrderId, 'BLD-9001');
    expect(supportRepo.capturedRelatedProductId, 'prod-cement-1');
    expect(supportRepo.capturedAffectedQuantity, 1);
    expect(supportRepo.capturedPreferredContactMethod, 'IN_APP');
  });

  testWidgets(
      'ProjectsScreen persists project, adds materials & pushes Add All to Cart',
      (tester) async {
    final cartRepo = _PhaseICartRepo();
    final container = await buildBaseContainer(cartRepo: cartRepo);
    addTearDown(container.dispose);

    final notifier = container.read(projectsProvider.notifier);
    final proj = await notifier.createProject(
      title: 'Koramangala Site G+2',
      location: 'Koramangala',
      pincode: '560034',
      budget: 750000,
    );
    await notifier.addMaterial(
      proj.id,
      const ProjectMaterialItem(
        productId: 'prod-cement-1',
        name: 'UltraTech Super Cement PPC (50kg)',
        slug: 'ultratech-super-cement-ppc-50kg',
        unit: 'Bag',
        price: 395,
        quantity: 20,
      ),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: container.read(appRouterProvider),
        ),
      ),
    );
    container.read(appRouterProvider).go(RouteNames.projects);
    await tester.pumpAndSettle();

    expect(find.text('Koramangala Site G+2'), findsWidgets);
    final addAllBtn = find.byKey(const Key('project_add_all_to_cart_btn'));
    expect(addAllBtn, findsOneWidget);

    await tester.ensureVisible(addAllBtn);
    await tester.tap(addAllBtn);
    await tester.pumpAndSettle();

    expect(cartRepo.addedRequests.length, 1);
    expect(cartRepo.addedRequests.first.productId, 'prod-cement-1');
    expect(cartRepo.addedRequests.first.quantity, 20);
  });

  testWidgets(
      'Responsive zero-overflow checks at 320x640, 390x844, 800x1100 for Estimator, Calculator, Knowledge Hub & About',
      (tester) async {
    final viewports = [
      const Size(320, 640),
      const Size(390, 844),
      const Size(800, 1100),
    ];

    for (final size in viewports) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      final container = await buildBaseContainer();

      for (final screen in [
        const MaterialEstimatorScreen(),
        const HomeConstructionCalculatorScreen(),
        const ProjectsScreen(),
        const KnowledgeHubScreen(articleSlug: 'opc-vs-ppc-cement'),
        const AboutScreen(),
      ]) {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow or exception on ${screen.runtimeType} at $size',
        );
      }

      container.dispose();
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
