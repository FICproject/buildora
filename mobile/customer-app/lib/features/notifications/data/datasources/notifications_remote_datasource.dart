import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/notification_entities.dart';
import '../models/notification_models.dart';

class NotificationsRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const NotificationsRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<NotificationsPageResult> fetchNotifications({
    int page = 1,
    int limit = 20,
    String? type,
    String? readStatus,
    CancelToken? cancelToken,
  }) async {
    final qp = <String, dynamic>{
      'page': page,
      'limit': limit,
      if (type != null && type.isNotEmpty && type != 'ALL') 'type': type,
      if (readStatus != null && readStatus.isNotEmpty && readStatus != 'ALL')
        'readStatus': readStatus,
    };

    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.notifications,
      queryParameters: qp,
      cancelToken: cancelToken,
    );
    return NotificationModels.parsePage(raw, fallbackPage: page);
  }

  Future<int> fetchUnreadCount({CancelToken? cancelToken}) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.notificationsUnreadCount,
      cancelToken: cancelToken,
    );
    if (raw is Map) {
      return (raw['unreadCount'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<CustomerNotificationEntity?> markAsRead(String id) async {
    final raw = await _apiClient.patch<dynamic>(
      ApiEndpoints.notificationRead(id),
    );
    if (raw is Map) {
      return NotificationModels.parseNotification(
        raw.map((k, v) => MapEntry(k.toString(), v)),
      );
    }
    return null;
  }

  Future<int> markAllAsRead() async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.notificationsMarkAllRead,
      data: const <String, dynamic>{},
    );
    if (raw is Map) {
      return (raw['markedCount'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<void> deleteNotification(String id) async {
    await _apiClient.delete<dynamic>(ApiEndpoints.notificationDelete(id));
  }

  Future<int> clearReadNotifications() async {
    final raw = await _apiClient.delete<dynamic>(
      ApiEndpoints.notificationsClearRead,
    );
    if (raw is Map) {
      return (raw['clearedCount'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<NotificationPreferencesEntity> fetchPreferences({
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.notificationsPreferences,
      cancelToken: cancelToken,
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return NotificationModels.parsePreferences(map);
  }

  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  ) async {
    final raw = await _apiClient.put<dynamic>(
      ApiEndpoints.notificationsPreferences,
      data: patch,
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return NotificationModels.parsePreferences(map);
  }

  Future<({bool registered, bool fcmServerConfigured})> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.notificationsDeviceToken,
      data: <String, dynamic>{
        'token': token,
        'platform': platform,
        if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        if (appVersion != null && appVersion.isNotEmpty)
          'appVersion': appVersion,
      },
    );
    if (raw is Map) {
      return (
        registered: raw['registered'] == true,
        fcmServerConfigured: raw['fcmServerConfigured'] == true,
      );
    }
    return (registered: false, fcmServerConfigured: false);
  }

  Future<void> deregisterDeviceToken({String? token}) async {
    await _apiClient.delete<dynamic>(
      ApiEndpoints.notificationsDeviceToken,
      data: token != null && token.isNotEmpty
          ? <String, dynamic>{'token': token}
          : null,
    );
  }
}
