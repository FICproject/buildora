import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildora_delivery_partner/app/app.dart';
import 'package:buildora_delivery_partner/app/config/app_config.dart';
import 'package:buildora_delivery_partner/app/config/environment.dart';
import 'package:buildora_delivery_partner/app/router/app_router.dart';
import 'package:buildora_delivery_partner/app/router/route_paths.dart';
import 'package:buildora_delivery_partner/core/constants/app_constants.dart';
import 'package:buildora_delivery_partner/features/splash/presentation/controllers/startup_controller.dart';
import 'package:buildora_delivery_partner/shared/providers/core_providers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'App startup, Splash -> Onboarding -> Login persistence & guard flow',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    const config = AppConfig(
      env: AppEnvironment.development,
      appName: AppConstants.appDisplayName,
      apiBaseUrl: 'http://localhost:3000/api/v1',
      tenantId: AppConstants.defaultTenantId,
      firebaseConfigured: false,
      enableDebugLogs: true,
    );

    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        sharedPreferencesProvider.overrideWithValue(prefs),
        splashMinDurationProvider
            .overrideWithValue(const Duration(milliseconds: 20)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authSessionProvider.notifier).restoreSession();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BuildoraDeliveryApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Deliver with BUILDORA 60'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery Partner Login'), findsOneWidget);

    container.read(appRouterProvider).go(RoutePaths.register);
    await tester.pumpAndSettle();
    expect(find.text('Delivery Partner Registration'), findsOneWidget);
  });
}
