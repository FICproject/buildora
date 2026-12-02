import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendor_app/app/app_providers.dart';
import 'package:vendor_app/app/bootstrap.dart';
import 'package:vendor_app/core/auth/auth_state.dart';
import 'package:vendor_app/core/startup/startup_state.dart';
import 'package:vendor_app/core/storage/secure_storage_service.dart';
import 'package:vendor_app/core/theme/app_colors.dart';
import 'package:vendor_app/core/theme/app_shadows.dart';
import 'package:vendor_app/core/theme/app_theme.dart';
import 'package:vendor_app/core/widgets/app_button.dart';
import 'package:vendor_app/core/widgets/app_card.dart';
import 'package:vendor_app/core/widgets/app_empty_state.dart';
import 'package:vendor_app/core/widgets/app_error_view.dart';
import 'package:vendor_app/core/widgets/app_loading_indicator.dart';
import 'package:vendor_app/core/widgets/app_page_indicator.dart';
import 'package:vendor_app/core/widgets/app_scaffold.dart';
import 'package:vendor_app/core/widgets/app_text_field.dart';
import 'package:vendor_app/core/widgets/status_badge.dart';
import 'package:vendor_app/core/widgets/vendor_app_bar.dart';
import 'package:vendor_app/core/widgets/vendor_logo.dart';

class _MockSecureStorage extends Mock implements SecureStorageService {}

void main() {
  group('AppTheme', () {
    test('uses Terracotta, Gold, and Warm Sand branding tokens', () {
      final light = AppTheme.light();
      expect(light.colorScheme.primary, AppColors.primary);
      expect(light.colorScheme.secondary, AppColors.gold);
      expect(light.scaffoldBackgroundColor, AppColors.background);

      final dark = AppTheme.dark();
      expect(dark.colorScheme.primary, AppColors.primaryDarkMode);
      expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);
    });
  });

  group('Reusable UI Kit', () {
    testWidgets(
      'renders logo, card, badge, text field, empty state, and error retry',
      (tester) async {
        var tappedPrimary = false;
        var tappedRetry = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: AppScaffold(
              scrollable: true,
              appBar: const VendorAppBar(
                title: 'UI Kit',
                subtitle: 'Verification',
              ),
              body: Column(
                children: <Widget>[
                  const VendorLogo(),
                  const AppPageIndicator(count: 3, currentIndex: 1),
                  const StatusBadge(
                      label: 'APPROVED', tone: StatusTone.success),
                  const AppCard(
                    elevated: true,
                    child: AppTextField(
                      label: 'Business Name',
                      hintText: 'Enter legal entity',
                    ),
                  ),
                  AppButton(
                    label: 'Submit',
                    onPressed: () => tappedPrimary = true,
                  ),
                  const AppButton(
                    label: 'Secondary Action',
                    variant: AppButtonVariant.secondary,
                    onPressed: null,
                  ),
                  const AppLoadingIndicator(message: 'Loading...'),
                  const AppEmptyState(
                    title: 'No orders yet',
                    description: 'Incoming vendor orders appear here.',
                  ),
                  AppErrorView(
                    message: 'Could not sync data',
                    onRetry: () => tappedRetry = true,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('BUILDORA'), findsOneWidget);
        expect(find.text('60'), findsOneWidget);
        expect(find.text('VENDOR PORTAL'), findsOneWidget);
        expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
        expect(find.text('APPROVED'), findsOneWidget);
        expect(find.text('Business Name'), findsOneWidget);
        expect(find.text('No orders yet'), findsOneWidget);
        expect(AppShadows.card, isNotEmpty);

        await tester.ensureVisible(find.text('Submit'));
        await tester.tap(find.text('Submit'));
        await tester.ensureVisible(find.text('Try Again'));
        await tester.tap(find.text('Try Again'));

        expect(tappedPrimary, isTrue);
        expect(tappedRetry, isTrue);
      },
    );
  });

  group('Bootstrap container', () {
    test(
      'createBootstrapContainer resolves unauthenticated state cleanly when no tokens exist',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final mockSecureStorage = _MockSecureStorage();
        when(() => mockSecureStorage.readAccessToken())
            .thenAnswer((_) async => null);
        when(() => mockSecureStorage.readRefreshToken())
            .thenAnswer((_) async => null);

        final container = await createBootstrapContainer(
          sharedPreferencesOverride: prefs,
          secureStorageOverride: mockSecureStorage,
          runSessionRestore: true,
          runWarmup: false,
        );
        addTearDown(container.dispose);

        expect(
          container.read(authSessionProvider).status,
          AuthStatus.unauthenticated,
        );
        expect(
          container.read(startupProvider).status,
          StartupStatus.ready,
        );
      },
    );
  });
}
