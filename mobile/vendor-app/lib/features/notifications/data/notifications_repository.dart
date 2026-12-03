import 'package:dio/dio.dart';

import 'models/notification_models.dart';
import 'notifications_api_service.dart';

abstract class NotificationsRepository {
  Future<NotificationFeedPage> fetchNotifications({
    NotificationCategoryFilter category = NotificationCategoryFilter.all,
    NotificationReadFilter readFilter = NotificationReadFilter.all,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

  Future<int> fetchUnreadCount();

  Future<VendorNotificationItem> fetchNotificationById(String id);

  Future<VendorNotificationItem> markAsRead(String id);

  Future<int> markAllAsRead();

  Future<void> clearOne(String id);

  Future<int> clearRead();

  Future<int> clearAll();

  Future<NotificationPreferencesModel> fetchPreferences();

  Future<NotificationPreferencesModel> updatePreferences(
    NotificationPreferencesModel next,
  );

  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  });

  Future<void> deregisterDeviceToken({String? token});

  Future<NotificationDeepLinkTarget> verifyAndResolveDeepLinkTarget(
    VendorNotificationItem item,
  );
}

class RemoteNotificationsRepository implements NotificationsRepository {
  RemoteNotificationsRepository(this._apiService);

  final NotificationsApiService _apiService;

  @override
  Future<NotificationFeedPage> fetchNotifications({
    NotificationCategoryFilter category = NotificationCategoryFilter.all,
    NotificationReadFilter readFilter = NotificationReadFilter.all,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) =>
      _apiService.fetchNotifications(
        category: category,
        readFilter: readFilter,
        search: search,
        page: page,
        limit: limit,
        cancelToken: cancelToken,
      );

  @override
  Future<int> fetchUnreadCount() => _apiService.fetchUnreadCount();

  @override
  Future<VendorNotificationItem> fetchNotificationById(String id) =>
      _apiService.fetchNotificationById(id);

  @override
  Future<VendorNotificationItem> markAsRead(String id) =>
      _apiService.markAsRead(id);

  @override
  Future<int> markAllAsRead() => _apiService.markAllAsRead();

  @override
  Future<void> clearOne(String id) => _apiService.clearOne(id);

  @override
  Future<int> clearRead() => _apiService.clearRead();

  @override
  Future<int> clearAll() => _apiService.clearAll();

  @override
  Future<NotificationPreferencesModel> fetchPreferences() =>
      _apiService.fetchPreferences();

  @override
  Future<NotificationPreferencesModel> updatePreferences(
    NotificationPreferencesModel next,
  ) =>
      _apiService.updatePreferences(next);

  @override
  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) =>
      _apiService.registerDeviceToken(
        token: token,
        platform: platform,
        deviceId: deviceId,
        appVersion: appVersion,
      );

  @override
  Future<void> deregisterDeviceToken({String? token}) =>
      _apiService.deregisterDeviceToken(token: token);

  @override
  Future<NotificationDeepLinkTarget> verifyAndResolveDeepLinkTarget(
    VendorNotificationItem item,
  ) =>
      _apiService.verifyAndResolveDeepLinkTarget(item);
}
