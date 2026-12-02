import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/errors/error_mapper.dart';
import '../core/notifications/notification_service.dart';
import '../core/storage/secure_storage_service.dart';
import '../core/utils/logger.dart';
import '../shared/providers/core_providers.dart';
import 'app.dart';
import 'config/app_config.dart';

/// Ordered, resilient startup bootstrap implementing Section 14 steps 1–11:
/// 1. Flutter bindings
/// 2. Load environment (`AppConfig`)
/// 3. Configure redacted logging
/// 4. Initialize secure storage
/// 5. Initialize shared preferences
/// 6. Initialize Firebase cleanly if configured
/// 7. Wire Dio API Client & Socket.IO service without premature socket connection
/// 8. Restore local auth session metadata without fake auth bypass
/// 9. Render [BuildoraDeliveryApp] or recoverable startup error screen with Retry
class AppBootstrap {
  AppBootstrap._();

  static Future<void> run({AppConfig? customConfig}) async {
    WidgetsFlutterBinding.ensureInitialized();
    final config = customConfig ?? AppConfig.fromEnvironment();
    AppLogger.enabled = config.enableDebugLogs;
    AppLogger.info(
      'Bootstrap',
      'Initializing ${config.appName} (${config.env.label} -> ${config.apiBaseUrl})',
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final secureStorage = SecureStorageService();

      final notificationService = NotificationService(config);
      await notificationService.initializeIfConfigured();

      String appVersion = '0.1.0+1';
      try {
        final info = await PackageInfo.fromPlatform();
        appVersion = '${info.version}+${info.buildNumber}';
      } catch (e) {
        AppLogger.warn('Bootstrap', 'PackageInfo fallback used', e);
      }

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(secureStorage),
          notificationServiceProvider.overrideWithValue(notificationService),
          appVersionProvider.overrideWithValue(appVersion),
        ],
      );

      // Prepare SocketService lazily & restore stored session tokens cleanly (non-blocking UI)
      container.read(socketServiceProvider);
      await container.read(authSessionProvider.notifier).restoreSession();

      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const BuildoraDeliveryApp(),
        ),
      );
    } catch (e, st) {
      AppLogger.error('Bootstrap', 'Startup initialization error', e, st);
      runApp(
        _StartupErrorApp(
          message: ErrorMapper.toSafeUserMessage(e),
          onRetry: () => run(customConfig: customConfig),
        ),
      );
    }
  }
}

class _StartupErrorApp extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _StartupErrorApp({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 56,
                    color: Color(0xFFDC2626),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to Start BUILDORA 60 Delivery Partner',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry Startup'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
