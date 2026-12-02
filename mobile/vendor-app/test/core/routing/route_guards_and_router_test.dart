import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/routing/app_router.dart';
import 'package:vendor_app/core/routing/route_guards.dart';
import 'package:vendor_app/core/routing/route_names.dart';
import 'package:vendor_app/core/startup/startup_state.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  group('RouteGuards', () {
    const readyStartup = StartupState.ready();

    test('holds on splash until startup is ready and auth status is resolved',
        () {
      expect(
        RouteGuards.resolveRedirect(
          startupState: const StartupState.initializing(),
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: true,
          location: RoutePaths.login,
        ),
        RoutePaths.splash,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unknown(),
          onboardingCompleted: false,
          location: RoutePaths.dashboard,
        ),
        RoutePaths.splash,
      );
    });

    test('routes first-time unauthenticated user to onboarding before login',
        () {
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: false,
          location: RoutePaths.splash,
        ),
        RoutePaths.welcomeOnboarding,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: false,
          location: RoutePaths.orders,
        ),
        RoutePaths.welcomeOnboarding,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: false,
          location: RoutePaths.welcomeOnboarding,
        ),
        isNull,
      );
    });

    test(
        'skips onboarding and protects private routes when onboarding is completed',
        () {
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: true,
          location: RoutePaths.splash,
        ),
        RoutePaths.login,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: true,
          location: RoutePaths.welcomeOnboarding,
        ),
        RoutePaths.login,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: true,
          location: RoutePaths.orders,
        ),
        RoutePaths.login,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: const AuthState.unauthenticated(),
          onboardingCompleted: true,
          location: RoutePaths.register,
        ),
        isNull,
      );
    });

    test(
        'enforces VendorAccountStatus redirects cleanly for authenticated sessions',
        () {
      const pending = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.pendingReview,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: pending,
          onboardingCompleted: true,
          location: RoutePaths.dashboard,
        ),
        RoutePaths.applicationStatus,
      );

      const rejected = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.rejected,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: rejected,
          onboardingCompleted: true,
          location: RoutePaths.orders,
        ),
        RoutePaths.rejectionDetails,
      );

      const suspended = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.suspended,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: suspended,
          onboardingCompleted: true,
          location: RoutePaths.dashboard,
        ),
        RoutePaths.accountRestricted,
      );

      const approved = AuthState.authenticated(
        VendorSessionSummary(
          vendorId: 'v1',
          tenantId: 'tenant-buildora-blr',
          accountStatus: VendorAccountStatus.approved,
        ),
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: approved,
          onboardingCompleted: false,
          location: RoutePaths.welcomeOnboarding,
        ),
        RoutePaths.dashboard,
      );
      expect(
        RouteGuards.resolveRedirect(
          startupState: readyStartup,
          authState: approved,
          onboardingCompleted: true,
          location: RoutePaths.orders,
        ),
        isNull,
      );
    });
  });

  group('VendorApp & GoRouter startup flows', () {
    testWidgets(
      'first-time user flows Splash -> Onboarding -> Skip -> Vendor Login',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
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
            child: const VendorApp(),
          ),
        );
        await tester.pump();
        expect(find.text('Preparing your vendor workspace...'), findsOneWidget);

        await tester.pumpAndSettle();
        expect(
            find.text('Grow Your Business with BUILDORA 60'), findsOneWidget);

        await tester.tap(find.text('Skip'));
        await tester.pumpAndSettle();

        expect(find.text('Vendor Login'), findsWidgets);
        expect(container.read(onboardingProvider).isCompleted, isTrue);
      },
    );

    testWidgets(
      'returning unauthenticated user skips onboarding and unknown route renders RouteErrorScreen when authenticated',
      (tester) async {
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
            child: const VendorApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Vendor Login'), findsWidgets);

        await container
            .read(authSessionProvider.notifier)
            .setAuthenticatedVendor(
              const VendorSessionSummary(
                vendorId: 'v-approved',
                tenantId: 'tenant-buildora-blr',
                accountStatus: VendorAccountStatus.approved,
                businessName: 'Buildora Cement Co',
              ),
            );
        await tester.pumpAndSettle();

        expect(find.text('Vendor Dashboard'), findsWidgets);

        container.read(appRouterProvider).go('/does-not-exist');
        await tester.pumpAndSettle();

        expect(find.text('Route Not Found'), findsOneWidget);
      },
    );
  });
}
