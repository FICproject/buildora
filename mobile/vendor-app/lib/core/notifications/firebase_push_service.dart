import 'dart:async';

import '../utils/app_logger.dart';

/// Current availability state of Firebase Cloud Messaging in the environment.
enum PushServiceStatus {
  unconfigured,
  ready,
  permissionDenied,
}

/// Normalized push notification contract shared across foreground, background,
/// and terminated-launch notification handlers.
class PushNotificationMessage {
  const PushNotificationMessage({
    this.messageId,
    this.title,
    this.body,
    this.data = const <String, dynamic>{},
  });

  final String? messageId;
  final String? title;
  final String? body;
  final Map<String, dynamic> data;
}

/// Push notification service abstraction.
///
/// The NestJS backend (`services/backend/api`) delivers live updates via
/// Socket.IO `/realtime` and persists inbox/preferences/device tokens via
/// `/api/v1/notifications*`. Native Firebase files (`google-services.json`,
/// `GoogleService-Info.plist`) and backend FCM server keys are not yet
/// provisioned in this workspace, so [UnconfiguredFirebasePushService] keeps
/// app startup non-blocking while exposing standard foreground/background/tap
/// and token-lifecycle hooks.
abstract class PushNotificationService {
  bool get isConfigured;
  PushServiceStatus get status;

  Stream<PushNotificationMessage> get onForegroundMessage;
  Stream<PushNotificationMessage> get onMessageOpenedApp;
  Stream<String> get onTokenRefresh;

  Future<PushServiceStatus> initializeSafely();
  Future<String?> getDeviceToken();
  Future<PushNotificationMessage?> getInitialMessage();
  Future<void> clearTokenOnLogout();
}

/// Safe implementation used when native Firebase config files are absent.
class UnconfiguredFirebasePushService implements PushNotificationService {
  UnconfiguredFirebasePushService(this._logger);

  final AppLogger _logger;
  final StreamController<PushNotificationMessage> _foregroundController =
      StreamController<PushNotificationMessage>.broadcast();
  final StreamController<PushNotificationMessage> _openedAppController =
      StreamController<PushNotificationMessage>.broadcast();
  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();

  String? _cachedToken;
  PushNotificationMessage? _initialLaunchMessage;

  @override
  bool get isConfigured => false;

  @override
  PushServiceStatus get status => PushServiceStatus.unconfigured;

  @override
  Stream<PushNotificationMessage> get onForegroundMessage =>
      _foregroundController.stream;

  @override
  Stream<PushNotificationMessage> get onMessageOpenedApp =>
      _openedAppController.stream;

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshController.stream;

  @override
  Future<PushServiceStatus> initializeSafely() async {
    _logger.info(
      'PushNotification',
      'Firebase native config (google-services.json / GoogleService-Info.plist) is absent; relying on Socket.IO /realtime and unified Notification Centre.',
    );
    return PushServiceStatus.unconfigured;
  }

  @override
  Future<String?> getDeviceToken() async => _cachedToken;

  @override
  Future<PushNotificationMessage?> getInitialMessage() async =>
      _initialLaunchMessage;

  @override
  Future<void> clearTokenOnLogout() async {
    _cachedToken = null;
    _initialLaunchMessage = null;
  }

  void dispose() {
    _foregroundController.close();
    _openedAppController.close();
    _tokenRefreshController.close();
  }
}
