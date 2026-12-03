import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/notification_entities.dart';
import '../models/notification_models.dart';

class NotificationsRemoteDataSource {
  final ApiClient _apiClient;

  const NotificationsRemoteDataSource(this._apiClient);

  Future<NotificationsFeedSnapshot> fetchNotifications({
    String readStatus = 'ALL',
    String type = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'readStatus': readStatus,
        'type': type,
        'page': page,
        'limit': limit,
      };
      if (search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.notifications,
        queryParameters: params,
      );
      return NotificationPayloadParser.parseFeed(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<AppNotificationEntity> markRead(String notificationId) async {
    try {
      final res = await _apiClient.dio.patch<dynamic>(
        ApiEndpoints.markNotificationRead(notificationId),
      );
      return NotificationPayloadParser.parseSingleResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<int> markAllRead() async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.markAllNotificationsRead,
      );
      final map = _asMap(res.data);
      final data = map['data'];
      if (data is Map && data['markedCount'] is num) {
        return (data['markedCount'] as num).toInt();
      }
      return 0;
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<int> clearRead() async {
    try {
      final res = await _apiClient.dio.delete<dynamic>(
        ApiEndpoints.clearReadNotifications,
      );
      final map = _asMap(res.data);
      final data = map['data'];
      if (data is Map && data['clearedCount'] is num) {
        return (data['clearedCount'] as num).toInt();
      }
      return 0;
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<void> clearOne(String notificationId) async {
    try {
      await _apiClient.dio.delete<dynamic>(
        ApiEndpoints.deleteNotification(notificationId),
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<NotificationPreferencesEntity> fetchPreferences() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.notificationPreferences,
      );
      return NotificationPayloadParser.parsePreferences(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<NotificationPreferencesEntity> updatePreferences(
    Map<String, dynamic> patch,
  ) async {
    try {
      final res = await _apiClient.dio.put<dynamic>(
        ApiEndpoints.notificationPreferences,
        data: patch,
      );
      return NotificationPayloadParser.parsePreferences(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceId,
    String? appVersion,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.notificationDeviceToken,
        data: {
          'token': token,
          'platform': platform,
          if (deviceId != null) 'deviceId': deviceId,
          if (appVersion != null) 'appVersion': appVersion,
        },
      );
      final map = _asMap(res.data);
      final data = map['data'];
      if (data is Map) {
        return data['fcmServerConfigured'] == true;
      }
      return false;
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<void> deregisterDeviceToken({String? token}) async {
    try {
      await _apiClient.dio.delete<dynamic>(
        ApiEndpoints.notificationDeviceToken,
        data: token != null ? {'token': token} : null,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const InvalidResponseException(
      'Malformed notification payload received from backend.',
    );
  }
}
