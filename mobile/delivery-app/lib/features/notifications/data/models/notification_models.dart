import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/notification_entities.dart';

class NotificationPayloadParser {
  NotificationPayloadParser._();

  static NotificationsFeedSnapshot parseFeed(Map<String, dynamic> raw) {
    final data = _asMap(raw['data']);
    final itemsRaw = data['items'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseItem(Map<String, dynamic>.from(e)))
            .toList()
        : const <AppNotificationEntity>[];

    final metaMap = _asMap(data['meta']);
    return NotificationsFeedSnapshot(
      items: items,
      unreadCount: _asInt(data['unreadCount']) ?? 0,
      readCount: _asInt(data['readCount']) ?? 0,
      total: _asInt(data['total']) ?? items.length,
      meta: NotificationsPagination(
        total: _asInt(metaMap['total']) ?? items.length,
        page: _asInt(metaMap['page']) ?? 1,
        limit: _asInt(metaMap['limit']) ?? 20,
        totalPages: _asInt(metaMap['totalPages']) ?? (items.isEmpty ? 0 : 1),
        hasMore: metaMap['hasMore'] == true,
      ),
    );
  }

  static AppNotificationEntity parseSingleResponse(Map<String, dynamic> raw) {
    final data = raw['data'];
    if (data is Map) {
      return parseItem(Map<String, dynamic>.from(data));
    }
    throw const InvalidResponseException(
      'Malformed notification response from backend.',
    );
  }

  static AppNotificationEntity parseItem(Map<String, dynamic> map) {
    final metaRaw = map['metadata'];
    final meta =
        metaRaw is Map ? _sanitizeMetadata(metaRaw) : <String, dynamic>{};

    return AppNotificationEntity(
      id: _asString(map['id']) ?? '',
      type: _asString(map['type']) ?? 'SYSTEM',
      title: _asString(map['title']) ?? 'Notification',
      message: _asString(map['message']) ?? '',
      severity: _asString(map['severity']) ?? 'INFO',
      read: map['isRead'] == true || map['read'] == true,
      actionUrl: _asString(map['actionUrl']),
      metadata: meta,
      createdAt: _asDateTime(map['createdAt']),
      readAt: _asDateTime(map['readAt']),
    );
  }

  static NotificationPreferencesEntity parsePreferences(
    Map<String, dynamic> raw,
  ) {
    final data = _asMap(raw['data']);
    final mandatoryRaw = data['mandatoryFields'];
    final mandatory = mandatoryRaw is List
        ? mandatoryRaw.map((e) => e.toString()).toList()
        : const <String>['inApp', 'orderUpdates'];

    return NotificationPreferencesEntity(
      inApp: data['inApp'] != false,
      push: data['push'] != false,
      email: data['email'] != false,
      sms: data['sms'] == true,
      orderUpdates: data['orderUpdates'] != false,
      settlementUpdates: data['settlementUpdates'] != false,
      announcements: data['announcements'] != false,
      promotions: data['promotions'] == true,
      mandatoryFields: mandatory,
      updatedAt: _asDateTime(data['updatedAt']),
    );
  }

  static Map<String, dynamic> _sanitizeMetadata(Map<dynamic, dynamic> raw) {
    const forbidden = {
      'otp',
      'deliveryotp',
      'password',
      'token',
      'accesstoken',
      'refreshtoken',
      'accountnumber',
      'secret',
    };
    final out = <String, dynamic>{};
    raw.forEach((k, v) {
      final keyStr = k.toString();
      if (!forbidden.contains(keyStr.toLowerCase())) {
        out[keyStr] = v;
      }
    });
    return out;
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static DateTime? _asDateTime(dynamic value) {
    final raw = _asString(value);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
