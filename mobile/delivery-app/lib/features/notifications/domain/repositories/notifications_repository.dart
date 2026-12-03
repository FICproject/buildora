import '../entities/notification_entities.dart';

abstract class NotificationsRepository {
  Future<NotificationsFeedSnapshot> fetchNotifications({
    String readStatus = 'ALL',
    String type = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  });

  Future<AppNotificationEntity> markRead(String notificationId);
  Future<int> markAllRead();
  Future<int> clearRead();
  Future<void> clearOne(String notificationId);

  Future<NotificationPreferencesEntity> fetchPreferences();
  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  );

  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  });

  Future<void> deregisterDeviceToken({String? token});
}
