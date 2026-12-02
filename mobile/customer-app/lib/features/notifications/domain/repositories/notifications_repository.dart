import 'package:dio/dio.dart';
import '../entities/notification_entities.dart';

abstract class NotificationsRepository {
  Future<NotificationsPageResult> getNotifications({
    int page = 1,
    int limit = 20,
    String? type,
    String? readStatus,
    CancelToken? cancelToken,
  });

  Future<int> getUnreadCount({CancelToken? cancelToken});

  Future<CustomerNotificationEntity?> markAsRead(String id);

  Future<int> markAllAsRead();

  Future<void> deleteNotification(String id);

  Future<int> clearReadNotifications();

  Future<NotificationPreferencesEntity> getPreferences({
    CancelToken? cancelToken,
  });

  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  );

  Future<({bool registered, bool fcmServerConfigured})> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  });

  Future<void> deregisterDeviceToken({String? token});
}
