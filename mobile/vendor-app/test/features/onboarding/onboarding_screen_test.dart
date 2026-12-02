import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/storage/preferences_service.dart';
import 'package:vendor_app/core/theme/app_theme.dart';
import 'package:vendor_app/features/onboarding/domain/onboarding_slide.dart';
import 'package:vendor_app/features/onboarding/presentation/onboarding_screen.dart';

class _MockPreferencesService extends Mock implements PreferencesService {}

void main() {
  Widget buildTestApp({
    required ProviderContainer container,
    Size viewportSize = const Size(390, 844),
  }) {
    final router = GoRouter(
      initialLocation: RoutePaths.welcomeOnboarding,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePaths.welcomeOnboarding,
          builder: (_, __) => const VendorIntroOnboardingScreen(),
        ),
        GoRoute(
          path: RoutePaths.login,
          builder: (_, __) => const Scaffold(
            body: Center(child: Text('Login Placeholder')),
          ),
        ),
      ],
    );

    return UncontrolledProviderScope(
      container: container,
      child: MediaQuery(
        data: MediaQueryData(size: viewportSize),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
  }

  group('VendorIntroOnboardingScreen', () {
    testWidgets(
      'navigates through all three slides via Next/Back, updates indicator, and persists Get Started',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(buildTestApp(container: container));
        await tester.pumpAndSettle();

        // Slide 1
        expect(
            find.text('Grow Your Business with BUILDORA 60'), findsOneWidget);
        expect(find.bySemanticsLabel('Step 1 of 3'), findsOneWidget);
        expect(find.text('Back'), findsNothing);
        expect(find.text('Next'), findsOneWidget);

        // Slide 1 -> 2
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Manage Your Products Easily'), findsOneWidget);
        expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);

        // Back 2 -> 1
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(
            find.text('Grow Your Business with BUILDORA 60'), findsOneWidget);

        // Advance 1 -> 2 -> 3
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(find.text('Manage Orders with Confidence'), findsOneWidget);
        expect(find.bySemanticsLabel('Step 3 of 3'), findsOneWidget);
        expect(find.text('Get Started'), findsOneWidget);

        // Complete onboarding
        await tester.tap(find.text('Get Started'));
        await tester.pumpAndSettle();

        expect(find.text('Login Placeholder'), findsOneWidget);
        expect(container.read(onboardingProvider).isCompleted, isTrue);
        expect(
          prefs.getBool('buildora_vendor_onboarding_completed'),
          isTrue,
        );
      },
    );

    testWidgets('Skip completes onboarding immediately and persists status', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container: container));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.text('Login Placeholder'), findsOneWidget);
      expect(container.read(onboardingProvider).isCompleted, isTrue);
    });

    testWidgets(
        'renders cleanly on compact small Android screen without overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          container: container,
          viewportSize: const Size(320, 568),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Grow Your Business with BUILDORA 60'), findsOneWidget);
    });

    testWidgets(
        'shows friendly error message if saving onboarding persistence fails', (
      tester,
    ) async {
      final mockPrefs = _MockPreferencesService();
      when(() => mockPrefs.getThemeModeName()).thenReturn('light');
      when(() => mockPrefs.setOnboardingCompleted(true))
          .thenAnswer((_) async => false);

      final container = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(mockPrefs),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(buildTestApp(container: container));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(
        find.text('Could not save onboarding progress. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Grow Your Business with BUILDORA 60'), findsOneWidget);
    });

    testWidgets(
        'renders fallback illustration gracefully when image asset is missing',
        (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      const brokenSlides = <OnboardingSlide>[
        OnboardingSlide(
          title: 'Missing Asset Slide',
          description: 'Fallback illustration test.',
          assetPath: 'assets/images/does_not_exist_placeholder.png',
          badgeLabel: 'Fallback Test',
          fallbackIcon: Icons.storefront_rounded,
        ),
      ];

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const VendorIntroOnboardingScreen(
              slidesOverride: brokenSlides,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.storefront_rounded), findsWidgets);
    });
  });
}
