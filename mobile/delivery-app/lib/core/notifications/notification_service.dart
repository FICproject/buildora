import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../app/config/app_config.dart';
import '../utils/logger.dart';

enum PushNotificationStatus {
  unconfigured,
  initialized,
  permissionDenied,
  error,
}

/// Push notification & Firebase Cloud Messaging foundation.
///
/// Phase 0 verified:
/// - Firebase project native credential files (`google-services.json` / `GoogleService-Info.plist`)
///   are not yet provisioned for `mobile/delivery-app`.
/// - Backend device token registration (`PUT /api/v1/delivery-partner/device-token`) and
///   `'DELIVERY_PARTNER'` recipient role in `PlatformNotificationService` are Phase 12 dependencies.
class NotificationService {
  final AppConfig config;
  PushNotificationStatus _status = PushNotificationStatus.unconfigured;

  NotificationService(this.config);

  PushNotificationStatus get status => _status;

  /// Initializes Firebase Core only when `--dart-define=FIREBASE_CONFIGURED=true`.
  Future<PushNotificationStatus> initializeIfConfigured() async {
    if (!config.firebaseConfigured) {
      _status = PushNotificationStatus.unconfigured;
      AppLogger.info(
        'NotificationService',
        'Firebase not configured (`FIREBASE_CONFIGURED=false`); push init skipped cleanly.',
      );
      return _status;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _status = PushNotificationStatus.initialized;
      AppLogger.info('NotificationService', 'Firebase Core initialized.');
      return _status;
    } catch (e, st) {
      _status = PushNotificationStatus.error;
      AppLogger.warn(
          'NotificationService', 'Firebase initialization unavailable', e);
      if (config.enableDebugLogs) {
        AppLogger.error('NotificationService', 'Firebase stack', e, st);
      }
      return _status;
    }
  }

  /// Requests OS notification permissions when invoked by future Phase 2/12 onboarding/settings flows.
  Future<bool> requestPermission() async {
    if (_status != PushNotificationStatus.initialized) {
      return false;
    }
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!granted) {
        _status = PushNotificationStatus.permissionDenied;
      }
      return granted;
    } catch (e) {
      AppLogger.warn('NotificationService', 'Permission request failed', e);
      return false;
    }
  }

  /// Registers the device with FCM and resolves the registration identifier once ready.
  Future<String?> registerAndFetchToken() async {
    if (_status != PushNotificationStatus.initialized) {
      return null;
    }
    try {
      await FirebaseMessaging.instance.register();
      return await FirebaseMessaging.instance.onRegistered.first.timeout(
        const Duration(seconds: 5),
      );
    } catch (e) {
      AppLogger.warn('NotificationService', 'Failed registering with FCM', e);
      return null;
    }
  }

  /// Stream of push registration token updates when Firebase is initialized.
  Stream<String> get onDeviceRegistered {
    if (_status != PushNotificationStatus.initialized) {
      return const Stream<String>.empty();
    }
    return FirebaseMessaging.instance.onRegistered;
  }
}
