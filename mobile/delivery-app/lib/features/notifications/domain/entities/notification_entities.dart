import 'package:equatable/equatable.dart';

class AppNotificationEntity extends Equatable {
  final String id;
  final String type;
  final String title;
  final String message;
  final String severity;
  final bool read;
  final String? actionUrl;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;
  final DateTime? readAt;

  const AppNotificationEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.severity,
    required this.read,
    this.actionUrl,
    this.metadata = const <String, dynamic>{},
    this.createdAt,
    this.readAt,
  });

  String? get referenceLabel {
    final orderNo = metadata['orderNumber']?.toString();
    if (orderNo != null && orderNo.isNotEmpty) return '#$orderNo';
    final ticketNo = metadata['ticketNumber']?.toString();
    if (ticketNo != null && ticketNo.isNotEmpty) return ticketNo;
    return null;
  }

  AppNotificationEntity copyWith({bool? read, DateTime? readAt}) {
    return AppNotificationEntity(
      id: id,
      type: type,
      title: title,
      message: message,
      severity: severity,
      read: read ?? this.read,
      actionUrl: actionUrl,
      metadata: metadata,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        type,
        title,
        message,
        severity,
        read,
        actionUrl,
        metadata,
        createdAt,
        readAt,
      ];
}

class NotificationsPagination extends Equatable {
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;

  const NotificationsPagination({
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.hasMore,
  });

  @override
  List<Object?> get props => [total, page, limit, totalPages, hasMore];
}

class NotificationsFeedSnapshot extends Equatable {
  final List<AppNotificationEntity> items;
  final int unreadCount;
  final int readCount;
  final int total;
  final NotificationsPagination meta;

  const NotificationsFeedSnapshot({
    required this.items,
    required this.unreadCount,
    required this.readCount,
    required this.total,
    required this.meta,
  });

  @override
  List<Object?> get props => [items, unreadCount, readCount, total, meta];
}

class NotificationPreferencesEntity extends Equatable {
  final bool inApp;
  final bool push;
  final bool email;
  final bool sms;
  final bool orderUpdates;
  final bool settlementUpdates;
  final bool announcements;
  final bool promotions;
  final List<String> mandatoryFields;
  final DateTime? updatedAt;

  const NotificationPreferencesEntity({
    required this.inApp,
    required this.push,
    required this.email,
    required this.sms,
    required this.orderUpdates,
    required this.settlementUpdates,
    required this.announcements,
    required this.promotions,
    this.mandatoryFields = const <String>[],
    this.updatedAt,
  });

  bool isMandatory(String field) => mandatoryFields.contains(field);

  NotificationPreferencesEntity copyWith({
    bool? push,
    bool? email,
    bool? sms,
    bool? settlementUpdates,
    bool? announcements,
    bool? promotions,
  }) {
    return NotificationPreferencesEntity(
      inApp: inApp,
      push: push ?? this.push,
      email: email ?? this.email,
      sms: sms ?? this.sms,
      orderUpdates: orderUpdates,
      settlementUpdates: settlementUpdates ?? this.settlementUpdates,
      announcements: announcements ?? this.announcements,
      promotions: promotions ?? this.promotions,
      mandatoryFields: mandatoryFields,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        inApp,
        push,
        email,
        sms,
        orderUpdates,
        settlementUpdates,
        announcements,
        promotions,
        mandatoryFields,
        updatedAt,
      ];
}
