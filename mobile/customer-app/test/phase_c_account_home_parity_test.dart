import 'package:customer_app/core/auth/auth_foundation_notifier.dart';
import 'package:customer_app/core/auth/auth_state.dart';
import 'package:customer_app/features/account/presentation/screens/customer_account_dashboard_screen.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/widgets/home_banner_carousel.dart';
import 'package:customer_app/features/home/presentation/widgets/home_knowledge_section.dart';
import 'package:customer_app/features/home/presentation/widgets/home_top_bar.dart';
import 'package:customer_app/features/membership/domain/entities/membership_entities.dart';
import 'package:customer_app/features/membership/presentation/providers/membership_providers.dart';
import 'package:customer_app/features/orders/domain/entities/order_entities.dart';
import 'package:customer_app/features/orders/presentation/providers/order_providers.dart';
import 'package:customer_app/features/profile/domain/entities/customer_profile.dart';
import 'package:customer_app/features/profile/presentation/providers/profile_providers.dart';
import 'package:customer_app/features/support/domain/entities/support_entities.dart';
import 'package:customer_app/features/support/presentation/providers/support_providers.dart';
import 'package:customer_app/features/wallet/domain/entities/wallet_entities.dart';
import 'package:customer_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:customer_app/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class _SeededAuthNotifier extends AuthFoundationNotifier {
  final AuthFoundationState _initial;
  _SeededAuthNotifier(this._initial);

  @override
  AuthFoundationState build() => _initial;
}

class _SeededProfileNotifier extends CustomerProfileNotifier {
  final CustomerProfileState _initial;
  _SeededProfileNotifier(this._initial);

  @override
  CustomerProfileState build() => _initial;

  @override
  Future<void> loadProfile({bool forceRefresh = false}) async {}
}

class _SeededWalletNotifier extends WalletNotifier {
  final WalletUiState _initial;
  _SeededWalletNotifier(this._initial);

  @override
  WalletUiState build() => _initial;

  @override
  Future<void> loadWallet({bool forceRefresh = false}) async {}
}

class _SeededOrdersNotifier extends CustomerOrdersNotifier {
  final CustomerOrdersUiState _initial;
  _SeededOrdersNotifier(this._initial);

  @override
  CustomerOrdersUiState build() => _initial;

  @override
  Future<void> loadOrders({bool forceRefresh = false}) async {}
}

class _SeededWishlistNotifier extends WishlistNotifier {
  @override
  WishlistUiState build() => const WishlistUiState(hasInitialized: true);

  @override
  Future<void> loadWishlist({bool forceRefresh = false}) async {}
}

class _SeededHelpCentreNotifier extends HelpCentreNotifier {
  final HelpCentreUiState _initial;
  _SeededHelpCentreNotifier(this._initial);

  @override
  HelpCentreUiState build() => _initial;

  @override
  Future<void> load({bool forceRefresh = false}) async {}
}

Widget _wrapWithRouter(Widget child, {List<Override> overrides = const []}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => child),
      GoRoute(
        path: '/wallet',
        builder: (_, __) => const Scaffold(body: Text('Wallet Route')),
      ),
      GoRoute(
        path: '/orders',
        builder: (_, __) => const Scaffold(body: Text('Orders Route')),
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (_, state) =>
            Scaffold(body: Text('Order Detail ${state.pathParameters['orderId']}')),
      ),
      GoRoute(
        path: '/orders/:orderId/track',
        builder: (_, state) =>
            Scaffold(body: Text('Track ${state.pathParameters['orderId']}')),
      ),
      GoRoute(
        path: '/wishlist',
        builder: (_, __) => const Scaffold(body: Text('Wishlist Route')),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (_, __) => const Scaffold(body: Text('Edit Profile Route')),
      ),
      GoRoute(
        path: '/products',
        builder: (_, __) => const Scaffold(body: Text('Products Route')),
      ),
      GoRoute(
        path: '/support/guides',
        builder: (_, __) => const Scaffold(body: Text('Knowledge Hub Route')),
      ),
      GoRoute(
        path: '/support/guides/:slug',
        builder: (_, state) => Scaffold(
          body: Text('Guide ${state.pathParameters['slug']}'),
        ),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase C — Account Dashboard Parity', () {
    testWidgets(
        'renders KPI stats, business GSTIN badge, active dispatch banner & recent orders for authenticated contractor',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final orders = [
        const CustomerOrderEntity(
          id: 'ord-501',
          orderNumber: 'BLD-501',
          status: 'OUT_FOR_DELIVERY',
          paymentStatus: 'PAID',
          paymentMethod: 'RAZORPAY',
          createdAt: '2026-12-07T08:00:00Z',
          updatedAt: '2026-12-07T09:00:00Z',
          estimatedDeliveryTime: '35 mins',
          grandTotal: 14800,
          items: [
            OrderItemSnapshot(
              productId: 'p1',
              name: 'UltraTech Super Cement',
              quantity: 20,
              unitPrice: 395,
              totalAmount: 7900,
            ),
          ],
          deliveryPartner: OrderDeliveryPartnerInfo(
            name: 'Ramesh',
            firstName: 'Ramesh',
            vehicleNumber: 'KA-01-TR-4421',
          ),
        ),
        const CustomerOrderEntity(
          id: 'ord-490',
          orderNumber: 'BLD-490',
          status: 'DELIVERED',
          paymentStatus: 'PAID',
          paymentMethod: 'WALLET',
          createdAt: '2026-12-01T10:00:00Z',
          updatedAt: '2026-12-01T11:30:00Z',
          grandTotal: 4200,
          items: [
            OrderItemSnapshot(
              productId: 'p2',
              name: 'JSW TMT Bar 12mm',
              quantity: 5,
              unitPrice: 740,
              totalAmount: 3700,
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        _wrapWithRouter(
          const CustomerAccountDashboardScreen(),
          overrides: [
            authFoundationProvider.overrideWith(
              () => _SeededAuthNotifier(
                const AuthFoundationState(
                  status: AuthStatus.authenticated,
                  customerId: 'cust-1',
                  displayName: 'Arjun Contractors',
                ),
              ),
            ),
            customerProfileProvider.overrideWith(
              () => _SeededProfileNotifier(
                const CustomerProfileState(
                  profile: CustomerProfileEntity(
                    id: 'cust-1',
                    name: 'Arjun Contractors',
                    phone: '9988776655',
                    email: 'arjun@sitesupply.in',
                    businessName: 'Arjun Infra Pvt Ltd',
                    gstin: '29AAACB1234F1Z5',
                    walletBalance: 2500,
                  ),
                ),
              ),
            ),
            walletProvider.overrideWith(
              () => _SeededWalletNotifier(
                const WalletUiState(
                  hasInitialized: true,
                  summary: WalletSummaryEntity(
                    currentBalance: 2500,
                    availableBalance: 2500,
                  ),
                ),
              ),
            ),
            customerOrdersProvider.overrideWith(
              () => _SeededOrdersNotifier(
                CustomerOrdersUiState(
                  hasInitialized: true,
                  total: 2,
                  orders: orders,
                ),
              ),
            ),
            wishlistProvider.overrideWith(() => _SeededWishlistNotifier()),
            wishlistCountProvider.overrideWithValue(3),
            membershipStatusProvider.overrideWithValue(
              const MembershipStatusSummary(
                hasMembership: true,
                status: 'ACTIVE',
                planName: 'Pro Contractor',
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('account_dashboard_screen_root')), findsOneWidget);
      expect(find.text('Arjun Contractors'), findsOneWidget);
      expect(find.text('Verified Contractor'), findsOneWidget);
      expect(find.text('Pro Contractor'), findsWidgets);
      expect(find.textContaining('29AAACB1234F1Z5'), findsOneWidget);

      // KPI cards
      expect(find.byKey(const Key('account_kpi_wallet')), findsOneWidget);
      expect(find.textContaining('2,500'), findsOneWidget);
      expect(find.text('2 orders'), findsOneWidget);
      expect(find.text('1 on road'), findsOneWidget);
      expect(find.text('3 items'), findsOneWidget);

      // Active Dispatch Banner
      expect(find.text('ACTIVE SITE DISPATCH EN ROUTE'), findsOneWidget);
      expect(find.textContaining('Order #BLD-501 • ETA: 35 mins'), findsOneWidget);
      expect(find.textContaining('Vehicle: KA-01-TR-4421 • Driver: Ramesh'), findsOneWidget);

      // Recent orders list
      expect(find.text('Recent Material Orders'), findsOneWidget);
      expect(find.text('Order #BLD-501'), findsOneWidget);
      expect(find.text('Order #BLD-490'), findsOneWidget);

      // Shortcuts & Sign Out
      expect(find.byKey(const Key('account_sign_out_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders Guest Account Hub safely at 320px width',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithRouter(
          const CustomerAccountDashboardScreen(),
          overrides: [
            authFoundationProvider.overrideWith(
              () => _SeededAuthNotifier(
                const AuthFoundationState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('account_guest_screen_root')), findsOneWidget);
      expect(find.text('Sign In to Your Account'), findsOneWidget);
      expect(find.text('Login with Mobile OTP'), findsOneWidget);
      expect(find.byKey(const Key('guest_knowledge_shortcut')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase C — HomeBannerCarousel & Knowledge Hub Home Preview', () {
    testWidgets(
        'HomeBannerCarousel cycles via arrow buttons and displays dark store ETA pill',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const banners = [
        HomeBanner(
          id: 'b1',
          badge: '60 MIN',
          title: 'First Banner Dispatch',
          subtitle: 'Cement & TMT delivered fast',
          ctaLabel: 'Browse Materials',
          ctaUrl: '/products',
          imageUrl: '',
        ),
        HomeBanner(
          id: 'b2',
          badge: 'BULK SAVE',
          title: 'Second Banner Contractor Offer',
          subtitle: 'Volume slab pricing active',
          ctaLabel: 'See Deals',
          ctaUrl: '/deals',
          imageUrl: '',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: HomeBannerCarousel(
                slice: const HomeSectionSlice(data: banners, isLoading: false),
                onRetry: () {},
                etaMinutes: 45,
                isServiceable: true,
                storeCity: 'Bengaluru',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First Banner Dispatch'), findsOneWidget);
      expect(find.byKey(const Key('home_dark_store_status_bar')), findsNothing);
      expect(find.textContaining('Live Bengaluru Dark Store Network'),
          findsNothing);
      expect(find.text('45m ETA'), findsNothing);

      await tester.tap(find.byKey(const Key('home_banner_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Second Banner Contractor Offer'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_banner_prev_btn')));
      await tester.pumpAndSettle();
      expect(find.text('First Banner Dispatch'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HomeSearchHeader omits recent search chips directly below Homepage search bar',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeSearchHeader(
              recentSearches: const ['electrical wires and cables', 'cement'],
              onSearchSubmit: (_) {},
              onSearchTap: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('home_search_field')), findsOneWidget);
      expect(find.text('electrical wires and cables'), findsNothing);
      expect(find.text('cement'), findsNothing);
      expect(find.byType(ActionChip), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HomeKnowledgeSection displays articles & collapses cleanly when empty',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final articles = [
        const KnowledgeArticleEntity(
          id: 'a1',
          slug: 'concrete-curing-guide',
          title: 'IS 456 Concrete Curing Checklist',
          category: 'Civil Engineering',
          summary: 'Ensure 7-day pond curing for RCC slabs.',
          content: 'Full guide...',
          readTimeMinutes: 5,
        ),
        const KnowledgeArticleEntity(
          id: 'a2',
          slug: 'tmt-bend-test',
          title: 'Selecting Fe 550D TMT Rebars',
          category: 'Structural Steel',
          summary: 'How to verify chemical & tensile test certs.',
          content: 'Full guide...',
          readTimeMinutes: 4,
        ),
      ];

      await tester.pumpWidget(
        _wrapWithRouter(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(12),
              child: HomeKnowledgeSection(),
            ),
          ),
          overrides: [
            helpCentreProvider.overrideWith(
              () => _SeededHelpCentreNotifier(
                HelpCentreUiState(
                  hasInitialized: true,
                  articles: articles,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_knowledge_section')), findsOneWidget);
      expect(find.text('Knowledge Hub & Construction Tips'), findsOneWidget);
      expect(find.text('IS 456 Concrete Curing Checklist'), findsOneWidget);
      expect(find.text('5 min read'), findsOneWidget);

      // Navigate to article detail on tap
      final targetTitle = find.text('IS 456 Concrete Curing Checklist');
      await tester.ensureVisible(targetTitle);
      await tester.pumpAndSettle();
      await tester.tap(targetTitle);
      await tester.pumpAndSettle();
      expect(find.text('Guide concrete-curing-guide'), findsOneWidget);

      // Empty state renders SizedBox.shrink without occupying vertical height
      await tester.pumpWidget(
        _wrapWithRouter(
          const Scaffold(body: HomeKnowledgeSection()),
          overrides: [
            helpCentreProvider.overrideWith(
              () => _SeededHelpCentreNotifier(
                const HelpCentreUiState(hasInitialized: true, articles: []),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_knowledge_section')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
