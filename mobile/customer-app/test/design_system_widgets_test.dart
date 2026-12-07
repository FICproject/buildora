import 'package:customer_app/app.dart';
import 'package:customer_app/common/widgets/app_buttons.dart';
import 'package:customer_app/common/widgets/app_text_field.dart';
import 'package:customer_app/common/widgets/buildora_logo.dart';
import 'package:customer_app/common/widgets/category_card.dart';
import 'package:customer_app/common/widgets/empty_error_states.dart';
import 'package:customer_app/common/widgets/network_error_banner.dart';
import 'package:customer_app/common/widgets/product_card.dart';
import 'package:customer_app/common/widgets/search_field.dart';
import 'package:customer_app/common/widgets/section_header.dart';
import 'package:customer_app/common/widgets/status_badge.dart';
import 'package:customer_app/features/home/domain/entities/home_entities.dart';
import 'package:customer_app/features/home/domain/repositories/home_repository.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:customer_app/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _IdleHomeRepo implements HomeRepository {
  @override
  Future<({List<HomeBanner> banners, String? storeCity})> loadBanners(
          {CancelToken? cancelToken}) async =>
      (banners: const <HomeBanner>[], storeCity: null);
  @override
  Future<({List<HomeCategory> exploreCategories, List<HomeCategory> quickCategories})>
      loadCategories({CancelToken? cancelToken}) async => (
            quickCategories: const <HomeCategory>[],
            exploreCategories: const <HomeCategory>[]
          );
  @override
  Future<({List<HomeProduct> dealProducts, List<HomeDealOffer> offers})>
      loadDeals({CancelToken? cancelToken}) async => (
            offers: const <HomeDealOffer>[],
            dealProducts: const <HomeProduct>[]
          );
  @override
  Future<HomeDeliveryLocation?> loadDefaultAddressLocation(
          {CancelToken? cancelToken}) async =>
      null;
  @override
  Future<({List<HomeNewLaunchCollection> collections, List<HomeProduct> newLaunchProducts})>
      loadNewLaunches({CancelToken? cancelToken}) async => (
            collections: const <HomeNewLaunchCollection>[],
            newLaunchProducts: const <HomeProduct>[]
          );
  @override
  Future<List<HomeProduct>> loadProducts(
          {int page = 1,
          int limit = 24,
          String? sortBy,
          CancelToken? cancelToken}) async =>
      const <HomeProduct>[];
  @override
  Future<int> loadUnreadNotificationCount({CancelToken? cancelToken}) async =>
      0;

  @override
  Future<
      ({
        List<HomeProduct> items,
        int page,
        int total,
        int totalPages,
        bool hasMore,
      })> loadDiscoveryProductsPage({
    int page = 1,
    int limit = 10,
    required String seed,
    CancelToken? cancelToken,
  }) async =>
      (
        items: const <HomeProduct>[],
        page: page,
        total: 0,
        totalPages: 0,
        hasMore: false,
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Design system buttons, inputs, badges, headers & states render',
      (tester) async {
    var tapped = false;
    var retried = false;
    var cleared = false;
    final searchCtrl = TextEditingController(text: 'cement');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const BuildoraLogo(showTagline: true),
                BuildoraPrimaryButton(
                  label: 'Proceed',
                  onPressed: () => tapped = true,
                ),
                const BuildoraSecondaryButton(
                    label: 'Secondary', onPressed: null),
                const BuildoraOutlinedButton(
                    label: 'Outlined', onPressed: null),
                const BuildoraTextButton(label: 'Text Action', onPressed: null),
                const BuildoraTextField(label: 'Pincode', hint: '560072'),
                BuildoraSearchField(
                  controller: searchCtrl,
                  onClear: () => cleared = true,
                ),
                BuildoraSectionHeader(
                  title: 'Categories',
                  subtitle: 'All construction supplies',
                  onActionTap: () {},
                ),
                const BuildoraNetworkBanner(),
                StatusBadge.fromStatus('OUT_FOR_DELIVERY'),
                const BuildoraLoadingIndicator(label: 'Loading'),
                const BuildoraEmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing here',
                  subtitle: 'Try another filter',
                ),
                BuildoraErrorState(
                  message: 'Network timeout',
                  onRetry: () => retried = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('BUILDORA 60', findRichText: true), findsOneWidget);
    expect(find.text('OUT FOR DELIVERY'), findsOneWidget);
    expect(find.text('Nothing here'), findsOneWidget);

    await tester.ensureVisible(find.text('Proceed'));
    await tester.tap(find.text('Proceed'));
    await tester.ensureVisible(find.byIcon(Icons.close_rounded));
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.ensureVisible(find.text('Try Again'));
    await tester.tap(find.text('Try Again'));
    expect(tapped, isTrue);
    expect(cleared, isTrue);
    expect(retried, isTrue);
  });

  testWidgets(
      'BuildoraProductCard computes discount & toggles Add to Cart / Stepper',
      (tester) async {
    var added = false;
    var wished = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SizedBox(
            width: 190,
            height: 300,
            child: BuildoraProductCard(
              name: 'UltraTech Super Cement (50kg)',
              brand: 'UltraTech',
              sellingPrice: 380,
              mrp: 420,
              unit: '50 kg Bag',
              onAddToCart: () => added = true,
              onToggleWishlist: () => wished = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('10% OFF'), findsOneWidget);
    expect(find.text('60 MIN'), findsOneWidget);
    expect(find.text('₹380'), findsOneWidget);

    await tester.tap(find.text('ADD TO CART'));
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    expect(added, isTrue);
    expect(wished, isTrue);
  });

  testWidgets('BuildoraCategoryCard renders title cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: SizedBox(
            width: 140,
            height: 160,
            child: BuildoraCategoryCard(
              name: 'Cement & Concrete',
              badgeText: '60m',
            ),
          ),
        ),
      ),
    );

    expect(find.text('Cement & Concrete'), findsOneWidget);
    expect(find.text('60m'), findsOneWidget);
  });

  testWidgets(
      'BuildoraCustomerApp boots responsively on small phone (320px) & tablet (800px)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    for (final size in [const Size(320, 640), const Size(800, 1200)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            homeRepositoryProvider.overrideWithValue(_IdleHomeRepo()),
            enforceRouteGuardsProvider.overrideWithValue(false),
            initialLocationProvider.overrideWithValue(RouteNames.home),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_screen_root')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.tap(find.text('Orders').last);
    await tester.pumpAndSettle();
    expect(find.text('My Orders'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
