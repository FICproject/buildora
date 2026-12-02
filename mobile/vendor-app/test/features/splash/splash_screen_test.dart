import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/startup/startup_state.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/theme/app_theme.dart';
import 'package:vendor_app/core/widgets/vendor_logo.dart';
import 'package:vendor_app/features/splash/presentation/splash_screen.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  group('SplashScreen', () {
    testWidgets('renders logo, app name, animations, and completes startup', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'buildora_vendor_onboarding_completed': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockSecureStorage = _MockSecureStorage();
      when(() => mockSecureStorage.readAccessToken())
          .thenAnswer((_) async => null);
      when(() => mockSecureStorage.readRefreshToken())
          .thenAnswer((_) async => null);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageServiceProvider.overrideWithValue(mockSecureStorage),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SplashScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(VendorLogo), findsOneWidget);
      expect(find.text('BUILDORA 60 Vendor'), findsOneWidget);
      expect(find.byType(FadeTransition), findsWidgets);
      expect(find.byType(ScaleTransition), findsWidgets);
      expect(find.text('Preparing your vendor workspace...'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(container.read(startupProvider).status, StartupStatus.ready);
      expect(
        container.read(authSessionProvider).status,
        AuthStatus.unauthenticated,
      );
    });

    testWidgets(
        'handles SharedPreferences failure with retry and continue recovery', (
      tester,
    ) async {
      // Do NOT override sharedPreferencesProvider to simulate SharedPreferences failure.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SplashScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(startupProvider).status, StartupStatus.error);
      expect(find.text('Startup Interrupted'), findsOneWidget);
      expect(find.text('Retry Startup'), findsOneWidget);
      expect(find.text('Continue to Login'), findsOneWidget);
    });

    testWidgets('handles SecureStorage failure gracefully with retry UI', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final brokenSecureStorage = _MockSecureStorage();
      when(() => brokenSecureStorage.readAccessToken()).thenThrow(
        Exception('Keystore unavailable'),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageServiceProvider.overrideWithValue(brokenSecureStorage),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SplashScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(startupProvider).status, StartupStatus.error);
      expect(
        find.text('Unable to access secure credential storage.'),
        findsOneWidget,
      );
      expect(find.text('Retry Startup'), findsOneWidget);
    });
  });
}
