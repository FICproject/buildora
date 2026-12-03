import '../../domain/entities/notification_entities.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_datasource.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  final NotificationsRemoteDataSource _remoteDataSource;

  const NotificationsRepositoryImpl(this._remoteDataSource);

  @override
  Future<NotificationsFeedSnapshot> fetchNotifications({
    String readStatus = 'ALL',
    String type = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  }) {
    return _remoteDataSource.fetchNotifications(
      readStatus: readStatus,
      type: type,
      search: search,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<AppNotificationEntity> markRead(String notificationId) {
    return _remoteDataSource.markRead(notificationId);
  }

  @override
  Future<int> markAllRead() => _remoteDataSource.markAllRead();

  @override
  Future<int> clearRead() => _remoteDataSource.clearRead();

  @override
  Future<void> clearOne(String notificationId) {
    return _remoteDataSource.clearOne(notificationId);
  }

  @override
  Future<NotificationPreferencesEntity> fetchPreferences() {
    return _remoteDataSource.fetchPreferences();
  }

  @override
  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  ) {
    return _remoteDataSource.updatePreferences(patch);
  }

  @override
  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) {
    return _remoteDataSource.registerDeviceToken(
      token: token,
      platform: platform,
      deviceId: deviceId,
      appVersion: appVersion,
    );
  }

  @override
  Future<void> deregisterDeviceToken({String? token}) {
    return _remoteDataSource.deregisterDeviceToken(token: token);
  }
}
