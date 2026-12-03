import 'package:customer_app/app.dart';
import 'package:customer_app/config/app_config.dart';
import 'package:customer_app/config/environment.dart';
import 'package:customer_app/core/network/dio_client.dart';
import 'package:customer_app/core/storage/secure_storage_service.dart';
import 'package:customer_app/features/deals/data/models/deal_models.dart';
import 'package:customer_app/features/home/data/models/home_models.dart';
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

  group('Admin Website Content CMS (5 Blocks) Integration', () {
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
        'Filters drafts, expired blocks, invalid CTAs & sorts strictly by Admin position',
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
          'id': 'pos-2',
          'contentType': 'HOMEPAGE_SECTION',
          'title': 'Second Position Section',
          'ctaUrl': 'javascript:alert(1)',
          'status': 'PUBLISHED',
          'position': 2,
        },
        {
          'id': 'pos-1',
          'contentType': 'HOMEPAGE_SECTION',
          'title': 'First Position Section',
          'ctaLabel': 'Explore Tools',
          'ctaUrl': '/categories',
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
    });

    testWidgets(
        'HomeScreen renders Announcement (with dismiss), Banner, New Launch Highlight, Deal Block & Custom Section',
        (tester) async {
      mainAdapter.onGet(
        '/config/store',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'city': 'Bengaluru',
            'content': {
              'announcements': [
                {
                  'id': 'ann-live-1',
                  'contentType': 'ANNOUNCEMENT',
                  'title': 'Zero Delivery Fee on Cement Today',
                  'subtitle': 'Use code BUILD60',
                  'badge': 'FLASH',
                  'ctaLabel': 'View Deals',
                  'ctaUrl': '/deals',
                  'status': 'PUBLISHED',
                  'position': 1,
                },
                {
                  'id': 'ann-draft',
                  'contentType': 'ANNOUNCEMENT',
                  'title': 'Unpublished Announcement',
                  'status': 'UNPUBLISHED',
                  'position': 2,
                },
              ],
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
                  'id': 'deal-cms-1',
                  'contentType': 'DEAL',
                  'title': 'Contractor Steel & Cement Saver',
                  'subtitle': 'Flat 12% savings on bulk dispatches',
                  'badge': 'SAVE 12%',
                  'ctaLabel': 'Open Deals',
                  'ctaUrl': '/deals',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
              'newLaunches': [
                {
                  'id': 'nl-cms-1',
                  'contentType': 'NEW_LAUNCH',
                  'title': 'Waterproof Tile Adhesive Launch',
                  'subtitle': 'Now stocked in Bengaluru hubs',
                  'badge': 'NEW LAUNCH',
                  'ctaLabel': 'See Collection',
                  'ctaUrl': '/new-launches',
                  'status': 'PUBLISHED',
                  'position': 1,
                }
              ],
              'sections': [
                {
                  'id': 'sec-cms-2',
                  'contentType': 'HOMEPAGE_SECTION',
                  'title': 'Site Delivery Second Block',
                  'status': 'PUBLISHED',
                  'position': 2,
                },
                {
                  'id': 'sec-cms-1',
                  'contentType': 'HOMEPAGE_SECTION',
                  'title': 'B2B GST & Bulk Desk',
                  'subtitle': 'Automated credit & site supervisor approvals',
                  'badge': 'B2B PRO',
                  'ctaLabel': 'Browse Catalog',
                  'ctaUrl': '/products',
                  'status': 'PUBLISHED',
                  'position': 1,
                  'publishedPayload': {
                    'highlights': ['GST ITC', 'Dedicated Desk']
                  },
                },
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
          'data': {'collections': [], 'products': []},
        }),
      );
      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, const {
          'success': true,
          'data': {
            'coupons': [],
            'promotions': [],
            'dealsContent': [],
            'products': [],
          },
        }),
      );
      mainAdapter.onGet(
        '/products',
        (s) => s.reply(200, {'success': true, 'data': []}),
        queryParameters: {'page': 1, 'limit': 24},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureStorageProvider.overrideWithValue(mockStorage),
            apiClientProvider.overrideWithValue(apiClient),
            initialLocationProvider.overrideWithValue(RouteNames.home),
          ],
          child: const BuildoraCustomerApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Top Announcement Bar shown & draft hidden
      expect(
          find.byKey(const Key('home_top_announcement_bar')), findsOneWidget);
      expect(find.text('Zero Delivery Fee on Cement Today'), findsOneWidget);
      expect(find.text('Unpublished Announcement'), findsNothing);

      // Dismiss works cleanly
      await tester
          .tap(find.byKey(const Key('dismiss_announcement_ann-live-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_top_announcement_bar')), findsNothing);

      // 2. Hero Banner
      expect(find.text('Direct Mill Supply Hero'), findsOneWidget);

      // Scroll through SliverList to verify 3. New Launch Highlight, 4. Deal Block & 5. Custom Sections
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Waterproof Tile Adhesive Launch'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('Waterproof Tile Adhesive Launch'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Contractor Steel & Cement Saver'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('Contractor Steel & Cement Saver'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('B2B GST & Bulk Desk'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('B2B GST & Bulk Desk'), findsOneWidget);
      expect(find.text('GST ITC'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Site Delivery Second Block'),
        220,
        scrollable: scrollable,
      );
      expect(find.text('Site Delivery Second Block'), findsOneWidget);
    });

    testWidgets(
        'DealsScreen displays Admin Featured Deal Blocks from dealsContent',
        (tester) async {
      final parsedDeals = DealsCatalogDataModel.fromJson(const {
        'coupons': [],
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
      expect(parsedDeals.dealsContent.length, 1);
      expect(parsedDeals.isEmpty, isFalse);

      mainAdapter.onGet(
        '/deals',
        (s) => s.reply(200, {
          'success': true,
          'data': {
            'coupons': [],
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

      expect(find.text('Featured Deal Highlights'), findsOneWidget);
      expect(find.text('Monsoon Concrete Bundle'), findsOneWidget);
      expect(find.text('LIMITED'), findsOneWidget);
    });
  });
}
