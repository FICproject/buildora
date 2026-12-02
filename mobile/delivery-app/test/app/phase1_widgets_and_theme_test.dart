import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/app/theme/app_dimensions.dart';
import 'package:buildora_delivery_partner/app/theme/app_theme.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/core/widgets/app_button.dart';
import 'package:buildora_delivery_partner/core/widgets/app_dialog.dart';
import 'package:buildora_delivery_partner/core/widgets/app_empty_view.dart';
import 'package:buildora_delivery_partner/core/widgets/app_error_view.dart';
import 'package:buildora_delivery_partner/core/widgets/app_loading.dart';
import 'package:buildora_delivery_partner/core/widgets/app_page_indicator.dart';
import 'package:buildora_delivery_partner/core/widgets/app_text_field.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

void main() {
  Future<ProviderContainer> createTestContainer() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    const cfg = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'http://localhost:3000/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: false,
      enableDebugLogs: false,
    );
    return ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(cfg),
        sharedPreferencesProvider.overrideWithValue(prefs),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 100)),
      ],
    );
  }

  testWidgets(
      'BuildoraDeliveryApp boots through Splash to Onboarding and enforces /dashboard -> /login guard',
      (tester) async {
    final container = await createTestContainer();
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
    expect(find.bySemanticsLabel('BUILDORA 60 Delivery Partner'), findsWidgets);
    expect(find.text(AppConstants.appDisplayName), findsOneWidget);
    semanticsHandle.dispose();

    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);

    // Attempting protected /dashboard while unauthenticated must redirect to /login
    container.read(appRouterProvider).go(RoutePaths.dashboard);
    await tester.pumpAndSettle();
    expect(find.text('Delivery Partner Login'), findsOneWidget);

    // Unknown route renders recoverable error view
    container.read(appRouterProvider).go('/unknown-module-xyz');
    await tester.pumpAndSettle();
    expect(find.text('Unknown Route'), findsOneWidget);
  });

  testWidgets(
      'Reusable buttons, inputs, indicator, loading, empty, error, and dialog work & stay responsive',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    var pressed = 0;
    var retried = 0;
    final phoneCtrl = TextEditingController();
    addTearDown(phoneCtrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                AppButton(
                  label: 'Primary Action',
                  onPressed: () => pressed++,
                ),
                const AppButton(
                  label: 'Loading Action',
                  isLoading: true,
                  onPressed: null,
                ),
                const AppPageIndicator(count: 3, currentIndex: 1),
                AppPhoneField(controller: phoneCtrl),
                const AppLoadingIndicator(message: 'Loading shift...'),
                const AppEmptyView(
                  title: 'No Tasks',
                  message: 'No assignments available.',
                ),
                AppErrorView(
                  message: 'Network failure',
                  onRetry: () => retried++,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final btnBox =
        tester.renderObject<RenderBox>(find.byType(ElevatedButton).first);
    expect(
        btnBox.size.height, greaterThanOrEqualTo(AppDimensions.minTouchTarget));
    expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);

    await tester.tap(find.text('Primary Action'));
    expect(pressed, 1);

    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('AppDialog.confirm returns boolean selection', (tester) async {
    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  confirmed = await AppDialog.confirm(
                    ctx,
                    title: 'Go Offline?',
                    message: 'Confirm status switch.',
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Go Offline?'), findsOneWidget);

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });
}
