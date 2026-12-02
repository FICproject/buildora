import 'package:dio/dio.dart';
import '../../domain/entities/notification_entities.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_datasource.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  final NotificationsRemoteDataSource _remote;

  const NotificationsRepositoryImpl({
    required NotificationsRemoteDataSource remote,
  }) : _remote = remote;

  @override
  Future<NotificationsPageResult> getNotifications({
    int page = 1,
    int limit = 20,
    String? type,
    String? readStatus,
    CancelToken? cancelToken,
  }) {
    return _remote.fetchNotifications(
      page: page,
      limit: limit,
      type: type,
      readStatus: readStatus,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<int> getUnreadCount({CancelToken? cancelToken}) {
    return _remote.fetchUnreadCount(cancelToken: cancelToken);
  }

  @override
  Future<CustomerNotificationEntity?> markAsRead(String id) {
    return _remote.markAsRead(id);
  }

  @override
  Future<int> markAllAsRead() => _remote.markAllAsRead();

  @override
  Future<void> deleteNotification(String id) => _remote.deleteNotification(id);

  @override
  Future<int> clearReadNotifications() => _remote.clearReadNotifications();

  @override
  Future<NotificationPreferencesEntity> getPreferences({
    CancelToken? cancelToken,
  }) {
    return _remote.fetchPreferences(cancelToken: cancelToken);
  }

  @override
  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  ) {
    return _remote.updatePreferences(patch);
  }

  @override
  Future<({bool registered, bool fcmServerConfigured})> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) {
    return _remote.registerDeviceToken(
      token: token,
      platform: platform,
      deviceId: deviceId,
      appVersion: appVersion,
    );
  }

  @override
  Future<void> deregisterDeviceToken({String? token}) {
    return _remote.deregisterDeviceToken(token: token);
  }
}
