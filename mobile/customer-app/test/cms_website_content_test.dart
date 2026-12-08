import 'package:customer_app/app.dart';
import 'package:customer_app/common/widgets/buildora_logo.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/deals/data/models/deal_models.dart';
import 'package:customer_app/features/home/data/models/home_models.dart';
import 'package:customer_app/features/home/presentation/providers/home_providers.dart';
import 'package:customer_app/features/home/presentation/widgets/home_banner_carousel.dart';
import 'package:customer_app/features/home/presentation/widgets/home_top_bar.dart';
import 'package:customer_app/providers/core_providers.dart';
import 'package:customer_app/routing/app_router.dart';
import 'package:customer_app/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Admin Website Content CMS Audit, Sync & Header Alignment', () {
    late MockSecureStorage mockStorage;
    late Dio mainDio;
    late Dio refreshDio;
    late DioAdapter mainAdapter;
    late BuildoraApiClient apiClient;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'buildora_onboarding_completed': true,
      });
      prefs = await SharedPreferences.getInstance();
      mockStorage = MockSecureStorage();

      const config = AppConfig(
        env: AppEnvironment.development,
        apiBaseUrl: 'http://localhost:3000/api/v1',
        tenantId: 'tenant-buildora-blr',
        appName: 'BUILDORA 60',
      );
      final opts = BaseOptions(baseUrl: config.apiBaseUrl);
      mainDio = Dio(opts);
      refreshDio = Dio(opts);
      mainAdapter = DioAdapter(dio: mainDio);

      when(() => mockStorage.getAccessToken()).thenAnswer((_) async => null);
      when(() => mockStorage.getRefreshToken()).thenAnswer((_) async => null);
      when(() => mockStorage.saveSessionTokens(
            accessToken: any(named: 'accessToken'),
            refreshToken: any(named: 'refreshToken'),
            userJson: any(named: 'userJson'),
          )).thenAnswer((_) async {});
      when(() => mockStorage.clearSession()).thenAnswer((_) async {});

      apiClient = BuildoraApiClient(
        config: config,
        secureStorage: mockStorage,
        customDio: mainDio,
        customRefreshDio: refreshDio,
      );
    });

    test(
        'Filters drafts, expired blocks, placeholder "coming", ignores deprecated CMS types & sorts by Admin position',
        () {
      final parsed = HomeCmsBlockModel.parseList([
        {
          'id': 'draft-ann',
          'contentType': 'ANNOUNCEMENT',
          'title': 'Hidden Draft Announcement',
          'status': 'DRAFT',
          'position': 1,
        },
        {
          'id': 'expired-ann',
          'contentType': 'ANNOUNCEMENT',
          'title': 'Expired Old Offer',
          'status': 'PUBLISHED',
          'endDate': '2020-01-01T00:00:00.000Z',
          'position': 1,
        },
        {
          'id': 'placeholder-coming',
          'contentType': 'NEW_LAUNCH',
          'title': 'coming',
          'status': 'PUBLISHED',
          'position': 1,
        },
        {
          'id': 'pos-2',
          'contentType': 'ANNOUNCEMENT',
          'title': 'Second Position Announcement',
          'ctaUrl': 'javascript:alert(1)',
          'status': 'PUBLISHED',
          'position': 2,
        },
        {
          'id': 'pos-1',
          'contentType': 'ANNOUNCEMENT',
          'title': 'First Position Announcement',
          'ctaLabel': 'Explore Deals',
          'ctaUrl': '/deals',
          'status': 'PUBLISHED',
          'position': 1,
          'publishedPayload': const {
            'highlights': ['GST Invoice', '60 Min Delivery']
          },
        },
      ]);

      expect(parsed.length, 2);
      expect(parsed[0].id, 'pos-1');
      expect(parsed[0].highlights, ['GST Invoice', '60 Min Delivery']);
      expect(parsed[1].id, 'pos-2');
      // Unsafe CTA scheme sanitized cleanly
      expect(parsed[1].ctaUrl, '');

      // Storefront CMS exposes active ANNOUNCEMENT blocks; deprecated DEAL / NEW_LAUNCH / HOMEPAGE_SECTION are cleared.
      final storefront = HomeStorefrontCmsContentModel.fromConfigJson(const {
        'content': {
          'announcements': [
            {
              'id': 'ann-1',
              'contentType': 'ANNOUNCEMENT',
              'title': 'Monsoon Protection Offer',
              'status': 'PUBLISHED',
              'position': 1,
            }
          ],
          'banners': [
            {
              'id': 'ban-1',
              'contentType': 'BANNER',
              'title': 'Direct Mill Supply',
              'status': 'PUBLISHED',
              'position': 1,
            }
          ],
          'deals': [
            {
              'id': 'cnt-deal-1',
              'contentType': 'DEAL',
              'title': 'Steel & Cement Contractor Super Saver',
              'status': 'PUBLISHED',
              'position': 1,
            }
          ],
          'newLaunches': [
            {
              'id': 'cnt-nl-1',
              'contentType': 'NEW_LAUNCH',
              'title': 'coming',
              'status': 'PUBLISHED',
              'position': 1,
            }
          ],
          'sections': [
            {
              'id': 'sec-1',
              'contentType': 'HOMEPAGE_SECTION',
              'title': 'Orphan Section',
              'status': 'PUBLISHED',
              'position': 1,
            }
          ],
        },
      });
      expect(storefront.announcements.length, 1);
      expect(storefront.deals, isEmpty);
      expect(storefront.newLaunches, isEmpty);
      expect(storefront.sections, isEmpty);
    });

    void registerCommonHomeEndpoints({
      required List<Map<String, dynamic>> announcements,
    }) {
      mainAdapter.onGet(
        '/config/store',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'city': 'Bengaluru',
            'content': {
              'announcements': announcements,
              'banners': [
                {
                  'id': 'ban-1',
                  'contentType': 'BANNER',
                  'badge': 'HERO',
                  'title': 'Direct Mill Supply Hero',
                  'ctaUrl': '/products',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
              'deals': [
                {
                  'id': 'cnt-deal-1',
                  'contentType': 'DEAL',
                  'title': 'Steel & Cement Contractor Super Saver',
                  'subtitle': 'Up to 12% extra volume discount',
                  'badge': 'SAVE 12%',
                  'ctaLabel': 'View Bulk Deals',
                  'ctaUrl': '/deals',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
              'newLaunches': [
                {
                  'id': 'cnt-1796357468108',
                  'contentType': 'NEW_LAUNCH',
                  'title': 'coming',
                  'subtitle': 'very useful things to get',
                  'badge': 'NEW',
                  'ctaLabel': 'launches',
                  'ctaUrl': '/new-launches',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
              'sections': [
                {
                  'id': 'sec-cms-1',
                  'contentType': 'HOMEPAGE_SECTION',
                  'title': 'Orphan Custom Section',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
            },
          },
        }),
      );
      mainAdapter.onGet(
        '/taxonomy',
        (s) => s.reply(200, {
          'success': true,
          'data': {'mainCategories': [], 'exploreCategories': []},
        }),
      );
      mainAdapter.onGet(
        '/new-launches',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'collections': [
              {
                'id': 'col-cab',
                'name': 'Cabinet Hardware',
                'slug': 'cabinet-hardware',
                'productCount': 10,
              }
            ],
            'products': [],
          },
        }),
      );
      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'coupons': [
              {
                'id': 'cp-1',
                'code': 'BUILD60',
                'description': 'Flat Rs 300 off on first order',
              }
            ],
            'promotions': [],
            'dealsContent': [],
            'products': [
              {
                'id': 'p-deal-1',
                'name': 'UltraTech Super Cement 50kg',
                'price': 395,
                'mrp': 440,
                'discountPercent': 10,
                'unit': '50kg Bag',
              }
            ],
          },
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {'success': true, 'data': []}),
        queryParameters: {'page': 1, 'limit': 24},
      );
    }

    testWidgets(
        'HomeScreen hides orphaned NEW_LAUNCH/DEAL/SECTION blocks, preserves New Launches & Offers, aligns location under BUILDORA 60 & syncs unpublished announcements',
        timeout: const Timeout(Duration(seconds: 15)),
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      registerCommonHomeEndpoints(
        announcements: [
          {
            'id': 'cnt-announce-1',
            'contentType': 'ANNOUNCEMENT',
            'title': 'Monsoon Protection Offer: Zero Delivery Fee',
            'subtitle': 'Valid across Bengaluru with promo BUILD60PRO',
            'badge': 'LIVE PROMO',
            'ctaLabel': 'Apply BUILD60PRO',
            'ctaUrl': '/deals',
            'status': 'PUBLISHED',
            'position': 1,
          },
          {
            'id': 'ann-unpub',
            'contentType': 'ANNOUNCEMENT',
            'title': 'Unpublished Announcement',
            'status': 'UNPUBLISHED',
            'position': 2,
          },
          {
            'id': 'ann-exp',
            'contentType': 'ANNOUNCEMENT',
            'title': 'Expired Promo Announcement',
            'status': 'PUBLISHED',
            'endDate': '2020-01-01T00:00:00.000Z',
            'position': 3,
          },
        ],
      );
      mainAdapter.onGet(
        '/serviceability/pincode/400001',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'pincode': '400001',
            'country': 'India',
            'state': 'Maharashtra',
            'city': 'Mumbai',
            'district': 'Mumbai',
            'localities': ['Fort', 'Mumbai GPO'],
            'isServiceable': true,
            'etaMinutes': 90,
            'etaText': 'Delivery in 90 mins',
            'expressAvailable': false,
            'message': 'Delivery available in Mumbai',
          },
        }),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(mockStorage),
          apiClientProvider.overrideWithValue(apiClient),
          initialLocationProvider.overrideWithValue(RouteNames.home),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Header Alignment: location selector sits directly below BUILDORA 60 and above search bar
      final logoRect = tester.getRect(find.byType(BuildoraLogo));
      final locationRect =
          tester.getRect(find.byKey(const Key('home_location_selector')));
      final searchRect = tester.getRect(find.byType(HomeSearchHeader));
      expect(locationRect.top, greaterThan(logoRect.bottom - 1));
      expect(locationRect.bottom, lessThanOrEqualTo(searchRect.top));
      expect((locationRect.left - logoRect.left).abs(), lessThan(4));

      // Verify small & tablet widths have zero layout overflow
      for (final size in [const Size(320, 640), const Size(800, 1100)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpAndSettle();

      // Location picker modal opens & updates location dynamically
      await tester.tap(find.byKey(const Key('home_location_selector')));
      await tester.pumpAndSettle();
      expect(find.text('Delivery Location'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, '6-Digit Pincode'),
        '400001',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'City'),
        'Mumbai',
      );
      await tester.tap(find.text('Apply Pincode'));
      await tester.pumpAndSettle();
      expect(find.text('Mumbai • 400001'), findsOneWidget);

      // 1. Mobile Home Screen never displays the Top Announcement Bar even when backend CMS has active announcements
      expect(
          find.byKey(const Key('home_top_announcement_bar')), findsNothing);
      expect(find.text('Monsoon Protection Offer: Zero Delivery Fee'),
          findsNothing);
      expect(find.text('Unpublished Announcement'), findsNothing);
      expect(find.text('Expired Promo Announcement'), findsNothing);

      // Verify Hero Banner sits directly below Search Bar without leftover empty gap
      final searchBottom = tester
          .getBottomLeft(find.byType(HomeSearchHeader))
          .dy;
      final heroTop = tester
          .getTopLeft(find.byType(HomeBannerCarousel))
          .dy;
      expect(heroTop - searchBottom, lessThanOrEqualTo(16.0));
      expect(heroTop - searchBottom, greaterThanOrEqualTo(8.0));

      // 2. Hero Banner shown; orphaned NEW_LAUNCH ("coming"), DEAL ("Super Saver"), SECTION never rendered
      expect(find.text('Direct Mill Supply Hero'), findsOneWidget);
      expect(find.text('coming'), findsNothing);
      expect(find.text('very useful things to get'), findsNothing);
      expect(find.text('Featured Deal Highlights'), findsNothing);
      expect(find.text('Steel & Cement Contractor Super Saver'), findsNothing);
      expect(find.text('Orphan Custom Section'), findsNothing);

      // Genuine sections remain preserved across scroll
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('New Launches'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('New Launches'), findsOneWidget);
      expect(find.text('Cabinet Hardware'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Promotional Offers'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('Promotional Offers'), findsOneWidget);
      expect(find.text('BUILD60'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Deals & Site Savings'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('Deals & Site Savings'), findsOneWidget);
      expect(find.text('UltraTech Super Cement 50kg'), findsOneWidget);

      // Scroll back to top and simulate Admin unpublishing all announcements
      await tester.drag(scrollable, const Offset(0, 800));
      await tester.pumpAndSettle();

      registerCommonHomeEndpoints(announcements: []);
      await container
          .read(homeRemoteDataSourceProvider)
          .invalidateStorefrontCmsCache();
      final retryFuture = container.read(homeProvider.notifier).retryBanners();
      await tester.pumpAndSettle();
      await retryFuture;

      expect(find.byKey(const Key('home_top_announcement_bar')), findsNothing);
      expect(find.text('Monsoon Protection Offer: Zero Delivery Fee'),
          findsNothing);
    });

    testWidgets(
        'DealsScreen ignores deprecated dealsContent while displaying active coupons & promotions',
        (tester) async {
      final parsedDeals = DealsCatalogDataModel.fromJson(const {
        'coupons': [
          {
            'id': 'cp-1',
            'code': 'BUILD60',
            'description': 'Flat Rs 300 off',
          }
        ],
        'promotions': [],
        'dealsContent': [
          {
            'id': 'cms-deal-20',
            'contentType': 'DEAL',
            'title': 'Monsoon Concrete Bundle',
            'subtitle': 'Special site pricing valid this week',
            'badge': 'LIMITED',
            'ctaLabel': 'Shop Now',
            'ctaUrl': '/products',
            'status': 'PUBLISHED',
            'position': 1,
          }
        ],
        'products': [],
      });
      expect(parsedDeals.dealsContent, isEmpty);
      expect(parsedDeals.coupons.length, 1);

      mainAdapter.onGet(
        '/taxonomy',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'mainCategories': [
              {
                'id': 'mc-1',
                'name': 'Civil & Interiors',
                'slug': 'civil-interiors',
                'sortOrder': 1,
                'isActive': true,
                'showInNavigation': true,
                'childCategories': [
                  {
                    'id': 'cat-1',
                    'name': 'Cement',
                    'slug': 'cement',
                    'mainCategoryId': 'mc-1',
                    'mainCategorySlug': 'civil-interiors',
                    'mainCategoryName': 'Civil & Interiors',
                    'isActive': true,
                    'sortOrder': 1,
                  }
                ],
              }
            ],
            'childCategories': [
              {
                'id': 'cat-1',
                'name': 'Cement',
                'slug': 'cement',
                'mainCategoryId': 'mc-1',
                'mainCategorySlug': 'civil-interiors',
                'mainCategoryName': 'Civil & Interiors',
                'isActive': true,
                'sortOrder': 1,
              }
            ],
          },
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {
          'success': true,
          'data': [
            {
              'id': 'prod-deal-cms-1',
              'name': 'UltraTech Super Cement 50kg',
              'slug': 'ultratech-super-cement',
              'brand': 'UltraTech',
              'price': 365,
              'mrp': 410,
              'discount': 11,
              'unit': 'Bag',
              'availableStock': 120,
              'inStock': true,
              'isAsap60': true,
            }
          ],
          'meta': {'total': 1, 'page': 1, 'limit': 12, 'totalPages': 1},
        }),
      );
      mainAdapter.onGet(
        '/filters',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'hasFilterConfiguration': true,
            'filterConfigVersion': 1,
            'totalMatchingProducts': 1,
            'availableFilters': [
              {
                'id': 'brand',
                'name': 'Brand',
                'type': 'checkbox',
                'options': [
                  {'value': 'UltraTech', 'label': 'UltraTech', 'count': 1},
                ],
              },
            ],
          },
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(mockStorage),
            apiClientProvider.overrideWithValue(apiClient),
            initialLocationProvider.overrideWithValue(RouteNames.deals),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Featured Deal Highlights'), findsNothing);
      expect(find.text('Monsoon Concrete Bundle'), findsNothing);
      expect(find.text('Deals'), findsWidgets);
      expect(find.text('UltraTech Super Cement 50kg'), findsOneWidget);
    });
  });

  group('Responsive Hero Banner Model & Approval Filtering', () {
    test('Filters out non-published or unapproved vendor banners and prefers mobileImageUrl with desktop fallback', () {
      final pendingVendor = HomeBannerModel.tryFromJson({
        'id': 'ban-pending',
        'title': 'Pending Vendor Banner',
        'ctaUrl': '/products',
        'status': 'DRAFT',
        'approvalStatus': 'PENDING',
        'desktopImageUrl': 'https://cdn.example/desktop.webp',
        'mobileImageUrl': 'https://cdn.example/mobile.webp',
      });
      expect(pendingVendor, isNull);

      final publishedUnapproved = HomeBannerModel.tryFromJson({
        'id': 'ban-unapproved',
        'title': 'Published Without Approval',
        'ctaUrl': '/products',
        'status': 'PUBLISHED',
        'approvalStatus': 'REJECTED',
      });
      expect(publishedUnapproved, isNull);

      final approvedPublished = HomeBannerModel.tryFromJson({
        'id': 'ban-live',
        'title': 'Monsoon Concrete Sale',
        'ctaUrl': '/deals',
        'status': 'PUBLISHED',
        'approvalStatus': 'APPROVED',
        'isActive': true,
        'position': 2,
        'desktopImageUrl': 'https://cdn.example/desktop-hero.webp',
        'mobileImageUrl': 'https://cdn.example/mobile-hero.webp',
      });
      expect(approvedPublished, isNotNull);
      expect(approvedPublished!.imageUrl, 'https://cdn.example/mobile-hero.webp');
      expect(approvedPublished.desktopImageUrl, 'https://cdn.example/desktop-hero.webp');
      expect(approvedPublished.mobileImageUrl, 'https://cdn.example/mobile-hero.webp');
      expect(approvedPublished.position, 2);

      final fallbackToDesktop = HomeBannerModel.tryFromJson({
        'id': 'ban-fallback',
        'title': 'Steel Bundle Offer',
        'ctaUrl': '/products',
        'status': 'PUBLISHED',
        'approvalStatus': 'APPROVED',
        'desktopImageUrl': 'https://cdn.example/desktop-only.webp',
      });
      expect(fallbackToDesktop, isNotNull);
      expect(fallbackToDesktop!.imageUrl, 'https://cdn.example/desktop-only.webp');
    });
  });
}
