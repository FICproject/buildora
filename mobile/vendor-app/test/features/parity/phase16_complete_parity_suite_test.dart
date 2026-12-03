import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/routing/route_guards.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/socket/socket_events.dart';
import 'package:vendor_app/core/socket/socket_service.dart';
import 'package:vendor_app/core/startup/startup_state.dart';
import 'package:vendor_app/features/commerce/data/commerce_repository.dart';
import 'package:vendor_app/features/commerce/data/models/commerce_models.dart';
import 'package:vendor_app/features/commerce/presentation/providers/commerce_providers.dart';
import 'package:vendor_app/features/commerce/presentation/screens/vendor_pricing_offers_screen.dart';
import 'package:vendor_app/features/notifications/data/models/notification_models.dart';
import 'package:vendor_app/features/notifications/data/notifications_repository.dart';
import 'package:vendor_app/features/notifications/presentation/providers/notifications_providers.dart';

class _MockCommerceRepository extends Mock implements CommerceRepository {}

class _MockNotifRepository extends Mock implements NotificationsRepository {}

class _MockSocketService extends Mock implements SocketService {}

class _FakeAuthSessionNotifier extends AuthSessionNotifier {
  @override
  AuthState build() => const AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-apex-01',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.approved,
          storeName: 'Apex Steel & Wires',
        ),
      );
}

void main() {
  setUpAll(() {
    registerFallbackValue(<BulkTierDraft>[]);
    registerFallbackValue(NotificationCategoryFilter.all);
    registerFallbackValue(NotificationReadFilter.all);
  });

  group('Phase 16 Route Parity & Account Status Guards', () {
    const ready = StartupState.ready();

    test('APPROVED vendor can access every operational module route', () {
      const auth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-apex-01',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.approved,
          storeName: 'Apex Steel',
        ),
      );

      final operationalPaths = <String>[
        RoutePaths.dashboard,
        RoutePaths.products,
        RoutePaths.productCreate,
        RoutePaths.inventory,
        RoutePaths.inventoryMovements,
        RoutePaths.warehouses,
        RoutePaths.warehouseCreate,
        RoutePaths.orders,
        RoutePaths.pricingOffers,
        RoutePaths.newLaunches,
        RoutePaths.delivery,
        RoutePaths.returns,
        RoutePaths.earnings,
        RoutePaths.invoices,
        RoutePaths.reports,
        RoutePaths.customers,
        RoutePaths.notifications,
        RoutePaths.notificationPreferences,
        RoutePaths.businessProfile,
        RoutePaths.settings,
        RoutePaths.securitySettings,
        RoutePaths.support,
        RoutePaths.supportFaqs,
        RoutePaths.supportCreateTicket,
      ];

      for (final path in operationalPaths) {
        expect(
          RouteGuards.resolveRedirect(
            startupState: ready,
            authState: auth,
            onboardingCompleted: true,
            location: path,
          ),
          isNull,
          reason: 'Approved vendor must be allowed on $path',
        );
      }

      // Approved vendor should not stay on pre-approval gate paths
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: auth,
          onboardingCompleted: true,
          location: RoutePaths.kycWizard,
        ),
        RoutePaths.dashboard,
      );
    });

    test(
        'SUSPENDED vendor is restricted to /account-restricted across operational routes',
        () {
      const suspAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-suspend-05',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.suspended,
          storeName: 'Metro Aggregates',
        ),
      );

      for (final blockedPath in <String>[
        RoutePaths.dashboard,
        RoutePaths.products,
        RoutePaths.orders,
        RoutePaths.pricingOffers,
        RoutePaths.earnings,
        RoutePaths.warehouses,
      ]) {
        expect(
          RouteGuards.resolveRedirect(
            startupState: ready,
            authState: suspAuth,
            onboardingCompleted: true,
            location: blockedPath,
          ),
          RoutePaths.accountRestricted,
          reason:
              'Suspended vendor must redirect from $blockedPath to accountRestricted',
        );
      }
    });

    test('REJECTED and UNDER_REVIEW vendors enforce Vendor Website gate parity',
        () {
      const reviewAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-review-02',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.pendingReview,
          storeName: 'Under Review Vendor',
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: reviewAuth,
          onboardingCompleted: true,
          location: RoutePaths.orders,
        ),
        RoutePaths.applicationStatus,
      );

      const rejectedAuth = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'vnd-reject-04',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.rejected,
          storeName: 'Rejected Vendor',
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: rejectedAuth,
          onboardingCompleted: true,
          location: RoutePaths.orders,
        ),
        RoutePaths.rejectionDetails,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: ready,
          authState: rejectedAuth,
          onboardingCompleted: true,
          location: RoutePaths.kycWizard,
        ),
        isNull,
        reason: 'Rejected vendor may re-enter KYC wizard for resubmission',
      );
    });
  });

  group('Phase 16 BUG-P16-02 Interactive Bulk Pricing Parity', () {
    late _MockCommerceRepository commerceRepo;
    late _MockNotifRepository notifRepo;
    late _MockSocketService socketService;

    setUp(() {
      commerceRepo = _MockCommerceRepository();
      notifRepo = _MockNotifRepository();
      socketService = _MockSocketService();
      when(() => socketService.events)
          .thenAnswer((_) => const Stream<SocketEventEnvelope>.empty());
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
      when(() => commerceRepo.fetchProducts()).thenAnswer(
        (_) async => <CommerceProductSummary>[
          const CommerceProductSummary(
            id: 'vp-wire-1',
            name: 'Copper Wire Coil 2.5 sqmm',
            sku: 'SKU-BLR-6166',
            price: 1000,
            mrp: 1200,
            stockCount: 50,
            bulkPricing: <BulkTierDraft>[
              BulkTierDraft(
                minQuantity: 10,
                discountPercentage: 5,
                unitPrice: 950,
              ),
              BulkTierDraft(
                minQuantity: 50,
                discountPercentage: 10,
                unitPrice: 900,
              ),
            ],
          ),
        ],
      );
      when(() => commerceRepo.fetchPromotions())
          .thenAnswer((_) async => const <VendorPromotionModel>[]);
      when(
        () => commerceRepo.updateBulkPricing(
          productId: any(named: 'productId'),
          tiers: any(named: 'tiers'),
        ),
      ).thenAnswer((_) async => const <BulkTierDraft>[]);
    });

    Widget buildHarness() {
      return ProviderScope(
        overrides: [
          authSessionProvider.overrideWith(_FakeAuthSessionNotifier.new),
          commerceRepositoryProvider.overrideWithValue(commerceRepo),
          notificationsRepositoryProvider.overrideWithValue(notifRepo),
          socketServiceProvider.overrideWithValue(socketService),
        ],
        child: const MaterialApp(
          home: VendorPricingOffersScreen(),
        ),
      );
    }

    testWidgets(
      'supports Add Tier, Remove Tier, web-parity validation, and saving edited tiers',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(buildHarness());
        await tester.pumpAndSettle();

        expect(find.text('Volume Tiers (2)'), findsOneWidget);
        expect(find.byKey(const Key('add_bulk_tier_button')), findsOneWidget);

        // 1. Add Tier parity: adds Tier 3 with doubled qty (100) and +3% disc (13%)
        await tester.tap(find.byKey(const Key('add_bulk_tier_button')));
        await tester.pumpAndSettle();
        expect(find.text('Volume Tiers (3)'), findsOneWidget);
        expect(find.byKey(const Key('bulk_qty_2')), findsOneWidget);

        // 2. Remove Tier 3
        await tester.tap(find.byKey(const Key('remove_bulk_tier_2')));
        await tester.pumpAndSettle();
        expect(find.text('Volume Tiers (2)'), findsOneWidget);

        // 3. Invalid minQuantity (< 2) is rejected without backend API call
        await tester.enterText(find.byKey(const Key('bulk_qty_0')), '1');
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('save_bulk_tiers_button')),
        );
        await tester.tap(find.byKey(const Key('save_bulk_tiers_button')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Minimum quantity must be at least 2 units'),
          findsWidgets,
        );
        verifyNever(
          () => commerceRepo.updateBulkPricing(
            productId: any(named: 'productId'),
            tiers: any(named: 'tiers'),
          ),
        );

        // 4. Non-ascending tier minQuantity (Tier 2 <= Tier 1) is rejected
        await tester.enterText(find.byKey(const Key('bulk_qty_0')), '20');
        await tester.enterText(find.byKey(const Key('bulk_qty_1')), '20');
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_bulk_tiers_button')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Tier 2 minimum quantity must exceed Tier 1'),
          findsWidgets,
        );

        // 5. Invalid discount % (> 50) is rejected
        await tester.enterText(find.byKey(const Key('bulk_qty_1')), '40');
        await tester.enterText(find.byKey(const Key('bulk_disc_1')), '65');
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_bulk_tiers_button')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Bulk discount must be between 1% and 50%'),
          findsWidgets,
        );

        // 6. Valid edit saves recalculated unit price via CommerceRepository
        await tester.enterText(find.byKey(const Key('bulk_disc_1')), '15');
        await tester.pump();
        await tester.tap(find.byKey(const Key('save_bulk_tiers_button')));
        await tester.pumpAndSettle();

        final captured = verify(
          () => commerceRepo.updateBulkPricing(
            productId: 'vp-wire-1',
            tiers: captureAny(named: 'tiers'),
          ),
        ).captured.single as List<BulkTierDraft>;

        expect(captured.length, 2);
        expect(captured[0].minQuantity, 20);
        expect(captured[1].minQuantity, 40);
        expect(captured[1].discountPercentage, 15);
        expect(captured[1].unitPrice, 850);
      },
    );

    testWidgets('rejects saving empty bulk tiers after removing all rows', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildHarness());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('remove_bulk_tier_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove_bulk_tier_0')));
      await tester.pumpAndSettle();

      expect(find.text('Volume Tiers (0)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save_bulk_tiers_button')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
            'Add at least one bulk pricing tier before saving.'),
        findsWidgets,
      );
      verifyNever(
        () => commerceRepo.updateBulkPricing(
          productId: any(named: 'productId'),
          tiers: any(named: 'tiers'),
        ),
      );
    });
  });
}
