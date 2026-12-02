import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/secure_storage_service.dart';
import 'app.dart';
import 'app_providers.dart';

/// Builds the root [ProviderContainer] with pre-bound device services.
///
/// Startup checks (onboarding persistence, health warmup, session check) can run
/// either synchronously here (for deterministic tests) or asynchronously inside
/// [SplashScreen] via `startupProvider`.
Future<ProviderContainer> createBootstrapContainer({
  SharedPreferences? sharedPreferencesOverride,
  SecureStorageService? secureStorageOverride,
  bool runStartupInitialize = true,
  bool runSessionRestore = true,
  bool runWarmup = true,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs =
      sharedPreferencesOverride ?? await SharedPreferences.getInstance();

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      if (secureStorageOverride != null)
        secureStorageServiceProvider.overrideWithValue(secureStorageOverride),
    ],
  );

  if (runStartupInitialize && runSessionRestore) {
    await container.read(startupProvider.notifier).initialize(
          runWarmup: runWarmup,
          requireAnimationBeat: false,
        );
  } else if (runStartupInitialize) {
    await container.read(onboardingProvider.notifier).loadStatus();
  }

  return container;
}

/// Entrypoint invoked by `main.dart` — mounts Splash immediately while startup initializes.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Handled inside StartupNotifier when sharedPreferencesProvider is accessed.
  }

  final container = ProviderContainer(
    overrides: [
      if (prefs != null) sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const VendorApp(),
    ),
  );
}
