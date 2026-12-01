import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app.dart';
import '../config/app_config.dart';
import '../core/logging/app_logger.dart';
import '../core/storage/secure_storage_service.dart';
import '../providers/core_providers.dart';

/// Ordered, non-blocking application bootstrap sequence.
/// Launches immediately into SplashScreen while StartupController restores auth & state.
class AppBootstrap {
  AppBootstrap._();

  static Future<void> run({AppConfig? customConfig}) async {
    WidgetsFlutterBinding.ensureInitialized();

    final config = customConfig ?? AppConfig.fromEnvironment();
    AppLogger.enabled = config.enableDebugLogs;
    AppLogger.debug(
      'Bootstrap',
      'Starting ${config.appName} in ${config.env.label} (${config.apiBaseUrl})',
    );

    final prefs = await SharedPreferences.getInstance();
    final secureStorage = SecureStorageService();

    if (config.firebaseConfigured) {
      try {
        await Firebase.initializeApp();
        AppLogger.debug('Bootstrap', 'Firebase Core initialized');
      } catch (e) {
        AppLogger.warn(
          'Bootstrap',
          'Firebase initialization skipped/failed gracefully',
          e.toString(),
        );
      }
    }

    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(secureStorage),
      ],
    );

    runApp(
      UncontrolledProviderScope(
        container: container,
        child: const BuildoraCustomerApp(),
      ),
    );
  }
}
