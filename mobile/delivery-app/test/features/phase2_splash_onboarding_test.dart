import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/storage/secure_storage_service.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

class _EmptySecureStorage implements FlutterSecureStorage {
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
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  Future<ProviderContainer> buildContainer({
    bool onboardingCompleted = false,
    bool failStartupOnce = false,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (onboardingCompleted) AppConstants.prefOnboardingCompletedKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    const cfg = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'http://localhost:3000/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: false,
      enableDebugLogs: false,
    );

    var failRemaining = failStartupOnce;
    return ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(
            SecureStorageService(storage: _EmptySecureStorage())),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 100)),
        startupVerificationHookProvider.overrideWithValue((r) async {
          if (failRemaining) {
            failRemaining = false;
            throw StateError('Simulated SharedPreferences boot failure');
          }
          r.read(appConfigProvider);
          r.read(localStorageProvider);
        }),
      ],
    );
  }

  group('Phase 2 – Splash Screen & Startup Routing', () {
    testWidgets('First-time user navigates Splash -> Onboarding',
        (tester) async {
      final container = await buildContainer(onboardingCompleted: false);
      addTearDown(container.dispose);

      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));

      expect(
          find.bySemanticsLabel('BUILDORA 60 Delivery Partner'), findsWidgets);
      expect(find.text(AppConstants.appDisplayName), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      semanticsHandle.dispose();

      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);
    });

    testWidgets('Returning user skips Onboarding: Splash -> Login placeholder',
        (tester) async {
      final container = await buildContainer(onboardingCompleted: true);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      expect(find.text('Delivery Partner Login'), findsOneWidget);
      expect(find.text('Deliver with BUILDORA 60'), findsNothing);
    });

    testWidgets(
        'Splash handles startup initialization failure and recovers on Retry',
        (tester) async {
      final container = await buildContainer(
        onboardingCompleted: false,
        failStartupOnce: true,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      expect(find.text('Startup Interrupted'), findsOneWidget);
      expect(find.text('Retry Startup'), findsOneWidget);

      await tester.tap(find.text('Retry Startup'));
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);
    });
  });

  group('Phase 2 – Onboarding Screens, Interactions & Persistence', () {
    testWidgets(
        'Next, Back, PageView indicators, and Get Started complete & persist onboarding',
        (tester) async {
      final container = await buildContainer(onboardingCompleted: false);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      // Slide 1
      expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 1 of 3'), findsOneWidget);
      expect(find.text('Back'), findsNothing);
      expect(find.text('Skip'), findsOneWidget);

      // Next -> Slide 2
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Easy Vendor Pickup'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);

      // Back -> Slide 1
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);

      // Forward to Slide 3 via Next twice
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Deliver. Complete. Earn.'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 3 of 3'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Get Started'), findsOneWidget);

      // Get Started -> persists completion & routes to Login placeholder
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      expect(find.text('Delivery Partner Login'), findsOneWidget);
      expect(
          container.read(localStorageProvider).hasCompletedOnboarding, isTrue);
      // Verify auth session was NOT faked
      expect(container.read(authSessionProvider).isAuthenticated, isFalse);
    });

    testWidgets(
        'Skip completes onboarding, persists SharedPreferences flag, and routes to Login',
        (tester) async {
      final container = await buildContainer(onboardingCompleted: false);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      expect(
          container.read(localStorageProvider).hasCompletedOnboarding, isFalse);

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.text('Delivery Partner Login'), findsOneWidget);
      expect(
          container.read(localStorageProvider).hasCompletedOnboarding, isTrue);
    });

    testWidgets(
        'Onboarding renders cleanly on compact 320x568 Android phone viewport',
        (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 568 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final container = await buildContainer(onboardingCompleted: false);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await tester.pumpAndSettle();

      expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
