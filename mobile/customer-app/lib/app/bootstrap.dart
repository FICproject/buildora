import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app.dart';
import '../config/app_config.dart';
import '../core/logging/app_logger.dart';
import '../core/storage/secure_storage_service.dart';
import '../providers/core_providers.dart';
import '../theme/app_theme.dart';

/// Ordered, non-blocking application bootstrap sequence.
/// Launches immediately into SplashScreen while StartupController restores auth & state.
class AppBootstrap {
  AppBootstrap._();

  static void _installErrorHandlers() {
    FlutterError.onError = (FlutterErrorDetails details) {
      AppLogger.error(
        'FlutterFramework',
        '${details.library ?? 'widgets'} | ${details.context?.toDescription() ?? 'no-context'}',
        details.exceptionAsString(),
        details.stack,
      );
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      AppLogger.error('PlatformAsync', 'Uncaught async error', error, stack);
      return false;
    };
  }

  static Future<void> run({AppConfig? customConfig}) async {
    await runZonedGuarded(
      () async {
        WidgetsFlutterBinding.ensureInitialized();
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setSystemUIOverlayStyle(AppTheme.lightSystemUiOverlayStyle);
        _installErrorHandlers();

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
          observers: [BuildoraProviderObserver()],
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
      },
      (Object error, StackTrace stack) {
        AppLogger.error('RootZone', 'Unhandled zoned exception', error, stack);
      },
    );
  }
}
