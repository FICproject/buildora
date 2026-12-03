import 'dart:async';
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

/// Sanitized push message representation; omits raw tokens/OTPs/secrets.
class PushNotificationPayload {
  final String? messageId;
  final String? title;
  final String? body;
  final String? type;
  final String? actionUrl;
  final Map<String, String> safeData;

  const PushNotificationPayload({
    this.messageId,
    this.title,
    this.body,
    this.type,
    this.actionUrl,
    this.safeData = const <String, String>{},
  });

  factory PushNotificationPayload.fromRemoteMessage(RemoteMessage msg) {
    final cleaned = <String, String>{};
    const forbiddenKeys = {
      'otp',
      'deliveryotp',
      'token',
      'accesstoken',
      'refreshtoken',
      'accountnumber',
      'password',
      'secret',
    };
    msg.data.forEach((k, v) {
      final lower = k.trim().toLowerCase();
      if (!forbiddenKeys.contains(lower) && v != null) {
        cleaned[k] = v.toString();
      }
    });

    return PushNotificationPayload(
      messageId: msg.messageId,
      title: msg.notification?.title ?? cleaned['title'],
      body: msg.notification?.body ?? cleaned['message'] ?? cleaned['body'],
      type: cleaned['type'],
      actionUrl: cleaned['actionUrl'] ?? cleaned['route'],
      safeData: cleaned,
    );
  }
}

@pragma('vm:entry-point')
Future<void> buildoraBackgroundPushHandler(RemoteMessage message) async {
  AppLogger.info(
    'PushBackground',
    'Received background notification id=${message.messageId ?? 'unknown'}',
  );
}

/// Push notification & Firebase Cloud Messaging foundation.
///
/// Handles Android 13+ notification permissions, foreground/background/terminated
/// push callbacks, token registration, token refresh, and safe skipping when
/// `FIREBASE_CONFIGURED=false` (native credentials unprovisioned).
class NotificationService {
  final AppConfig config;
  PushNotificationStatus _status = PushNotificationStatus.unconfigured;

  NotificationService(this.config);

  PushNotificationStatus get status => _status;

  bool get isConfigured => _status == PushNotificationStatus.initialized;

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
      FirebaseMessaging.onBackgroundMessage(buildoraBackgroundPushHandler);
      _status = PushNotificationStatus.initialized;
      AppLogger.info('NotificationService', 'Firebase Core & FCM initialized.');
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

  /// Requests OS notification permissions (including Android 13+ & iOS).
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

  /// Registers the device with FCM and resolves the device push token.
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

  Stream<String> get onDeviceRegistered {
    if (_status != PushNotificationStatus.initialized) {
      return const Stream<String>.empty();
    }
    return FirebaseMessaging.instance.onRegistered;
  }

  Stream<PushNotificationPayload> get onForegroundMessage {
    if (_status != PushNotificationStatus.initialized) {
      return const Stream<PushNotificationPayload>.empty();
    }
    return FirebaseMessaging.onMessage
        .map(PushNotificationPayload.fromRemoteMessage);
  }

  Stream<PushNotificationPayload> get onNotificationOpenedApp {
    if (_status != PushNotificationStatus.initialized) {
      return const Stream<PushNotificationPayload>.empty();
    }
    return FirebaseMessaging.onMessageOpenedApp
        .map(PushNotificationPayload.fromRemoteMessage);
  }

  Future<PushNotificationPayload?> getInitialNotification() async {
    if (_status != PushNotificationStatus.initialized) {
      return null;
    }
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial == null) return null;
      return PushNotificationPayload.fromRemoteMessage(initial);
    } catch (e) {
      AppLogger.warn(
          'NotificationService', 'Initial push message lookup failed', e);
      return null;
    }
  }
}
