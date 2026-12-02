import '../../domain/entities/notification_entities.dart';

class NotificationModels {
  NotificationModels._();

  static String sanitizePreviewText(String raw) {
    return raw
        .replaceAll(
          RegExp(r'\bOTP[:\s\(]*\d{4,6}\)?', caseSensitive: false),
          'OTP (view in Tracking)',
        )
        .replaceAll(
          RegExp(r'Bearer\s+[A-Za-z0-9\-_\.]+', caseSensitive: false),
          '[REDACTED]',
        );
  }

  static CustomerNotificationEntity parseNotification(
      Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    final meta = rawMeta is Map
        ? rawMeta.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    final rawDelivery = json['deliveryStatus'];
    final deliveryMap = <String, String>{};
    if (rawDelivery is Map) {
      for (final entry in rawDelivery.entries) {
        deliveryMap[entry.key.toString()] = entry.value.toString();
      }
    }

    return CustomerNotificationEntity(
      id: (json['id'] ?? '').toString().trim(),
      type: (json['type'] ?? 'SYSTEM').toString().trim(),
      title: sanitizePreviewText((json['title'] ?? '').toString().trim()),
      message: sanitizePreviewText((json['message'] ?? '').toString().trim()),
      severity: (json['severity'] ?? 'INFO').toString().trim().toUpperCase(),
      read: json['isRead'] == true || json['read'] == true,
      isCleared: json['isCleared'] == true,
      actionUrl: json['actionUrl']?.toString().trim(),
      metadata: meta,
      deliveryStatus: deliveryMap,
      createdAt: (json['createdAt'] ?? '').toString().trim(),
      readAt: json['readAt']?.toString().trim(),
    );
  }

  static NotificationsPageResult parsePage(dynamic raw,
      {int fallbackPage = 1}) {
    if (raw is List) {
      final items = raw
          .whereType<Map>()
          .map((e) =>
              parseNotification(e.map((k, v) => MapEntry(k.toString(), v))))
          .where((n) => n.id.isNotEmpty)
          .toList();
      final unread = items.where((n) => !n.read).length;
      return NotificationsPageResult(
        items: items,
        unreadCount: unread,
        readCount: items.length - unread,
        total: items.length,
        page: fallbackPage,
        totalPages: 1,
        hasMore: false,
      );
    }

    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    final rawItems = map['items'] is List
        ? map['items'] as List
        : map['notifications'] is List
            ? map['notifications'] as List
            : const <dynamic>[];

    final items = rawItems
        .whereType<Map>()
        .map((e) =>
            parseNotification(e.map((k, v) => MapEntry(k.toString(), v))))
        .where((n) => n.id.isNotEmpty)
        .toList();

    final meta = map['meta'] is Map
        ? (map['meta'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    final unread = (map['unreadCount'] as num?)?.toInt() ??
        items.where((n) => !n.read).length;
    final total = (map['total'] as num?)?.toInt() ?? items.length;
    final readCount =
        (map['readCount'] as num?)?.toInt() ?? (total - unread).clamp(0, total);
    final page = (meta['page'] as num?)?.toInt() ?? fallbackPage;
    final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
    final hasMore = meta['hasMore'] == true;

    return NotificationsPageResult(
      items: items,
      unreadCount: unread,
      readCount: readCount,
      total: total,
      page: page,
      totalPages: totalPages,
      hasMore: hasMore,
    );
  }

  static NotificationPreferencesEntity parsePreferences(
      Map<String, dynamic> json) {
    final rawMandatory = json['mandatoryFields'];
    final mandatory = rawMandatory is List
        ? rawMandatory.map((e) => e.toString()).toList()
        : const ['inApp', 'orderUpdates', 'paymentUpdates'];

    return NotificationPreferencesEntity(
      inApp: json['inApp'] != false,
      push: json['push'] != false,
      email: json['email'] != false,
      sms: json['sms'] == true,
      orderUpdates: json['orderUpdates'] != false,
      paymentUpdates: json['paymentUpdates'] != false,
      membershipUpdates: json['membershipUpdates'] != false,
      promotions: json['promotions'] == true,
      announcements: json['announcements'] != false,
      mandatoryFields: mandatory,
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}
