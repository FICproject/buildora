import '../utils/app_logger.dart';

/// Current availability state of Firebase Cloud Messaging in the environment.
enum PushServiceStatus {
  unconfigured,
  ready,
  permissionDenied,
}

/// Normalized push notification contract shared across foreground/background handlers.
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
/// The NestJS backend (`services/backend/api`) currently delivers live updates
/// via Socket.IO `/realtime` and stores in-app notifications without FCM integration.
/// This contract keeps Phase 1 startup non-blocking while providing a drop-in seam
/// when Firebase (`google-services.json`, `GoogleService-Info.plist`, and backend
/// FCM dispatch) is provisioned in a later phase.
abstract class PushNotificationService {
  bool get isConfigured;
  PushServiceStatus get status;

  Future<PushServiceStatus> initializeSafely();
  Future<String?> getDeviceToken();
}

/// Safe Phase 1 implementation used when Firebase native config files are absent.
class UnconfiguredFirebasePushService implements PushNotificationService {
  UnconfiguredFirebasePushService(this._logger);

  final AppLogger _logger;

  @override
  bool get isConfigured => false;

  @override
  PushServiceStatus get status => PushServiceStatus.unconfigured;

  @override
  Future<PushServiceStatus> initializeSafely() async {
    _logger.info(
      'PushNotification',
      'Firebase push notifications are unconfigured in Phase 1; relying on Socket.IO /realtime.',
    );
    return PushServiceStatus.unconfigured;
  }

  @override
  Future<String?> getDeviceToken() async => null;
}
