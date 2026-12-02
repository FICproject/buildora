enum NotificationCategoryFilter {
  all('ALL', 'All'),
  order('ORDER', 'Orders'),
  payment('PAYMENT', 'Payments'),
  membership('MEMBERSHIP', 'Membership'),
  deal('DEAL', 'Deals & Offers'),
  support('SUPPORT', 'Support'),
  account('ACCOUNT', 'Account');

  final String apiValue;
  final String label;
  const NotificationCategoryFilter(this.apiValue, this.label);
}

enum DeviceNotificationPermission {
  unconfigured('Push Not Provisioned'),
  notDetermined('Permission Not Requested'),
  authorized('Allowed'),
  provisional('Quiet / Provisional'),
  denied('Blocked in Device Settings');

  final String label;
  const DeviceNotificationPermission(this.label);

  bool get isGranted =>
      this == DeviceNotificationPermission.authorized ||
      this == DeviceNotificationPermission.provisional;
}

class CustomerNotificationEntity {
  final String id;
  final String type;
  final String title;
  final String message;
  final String severity;
  final bool read;
  final bool isCleared;
  final String? actionUrl;
  final Map<String, dynamic> metadata;
  final Map<String, String> deliveryStatus;
  final String createdAt;
  final String? readAt;

  const CustomerNotificationEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.severity = 'INFO',
    this.read = false,
    this.isCleared = false,
    this.actionUrl,
    this.metadata = const {},
    this.deliveryStatus = const {},
    this.createdAt = '',
    this.readAt,
  });

  String? get orderNumber {
    final v = metadata['orderNumber']?.toString().trim();
    if (v != null && v.isNotEmpty) return v;
    final url = actionUrl?.trim() ?? '';
    final match = RegExp(r'^/orders/([A-Za-z0-9_-]+)').firstMatch(url);
    return match?.group(1);
  }

  String? get ticketId {
    final tid = metadata['ticketId']?.toString().trim();
    if (tid != null && tid.isNotEmpty) return tid;
    final tnum = metadata['ticketNumber']?.toString().trim();
    if (tnum != null && tnum.isNotEmpty) return tnum;
    return null;
  }

  String get normalizedCategory {
    final t = type.trim().toUpperCase();
    final url = (actionUrl ?? '').trim().toLowerCase();
    if (t == 'MEMBERSHIP' || url.startsWith('/membership')) return 'MEMBERSHIP';
    if (t == 'DEAL' ||
        t == 'OFFER' ||
        url.startsWith('/deals') ||
        url.startsWith('/new-launches')) {
      return 'DEAL';
    }
    if (t == 'ORDER') return 'ORDER';
    if (t == 'PAYMENT') return 'PAYMENT';
    if (t == 'SUPPORT') return 'SUPPORT';
    if (t == 'ACCOUNT' || url.startsWith('/profile')) return 'ACCOUNT';
    return 'SYSTEM';
  }

  String get categoryLabel => switch (normalizedCategory) {
        'ORDER' => 'Order Update',
        'PAYMENT' => 'Payment & Wallet',
        'MEMBERSHIP' => 'Membership',
        'DEAL' => 'Deals & Launches',
        'SUPPORT' => 'Customer Support',
        'ACCOUNT' => 'Account & Security',
        _ => 'Announcement',
      };

  CustomerNotificationEntity copyWith({
    bool? read,
    bool? isCleared,
    String? readAt,
  }) {
    return CustomerNotificationEntity(
      id: id,
      type: type,
      title: title,
      message: message,
      severity: severity,
      read: read ?? this.read,
      isCleared: isCleared ?? this.isCleared,
      actionUrl: actionUrl,
      metadata: metadata,
      deliveryStatus: deliveryStatus,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }
}

class NotificationsPageResult {
  final List<CustomerNotificationEntity> items;
  final int unreadCount;
  final int readCount;
  final int total;
  final int page;
  final int totalPages;
  final bool hasMore;

  const NotificationsPageResult({
    required this.items,
    required this.unreadCount,
    required this.readCount,
    required this.total,
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
  });
}

class NotificationPreferencesEntity {
  final bool inApp;
  final bool push;
  final bool email;
  final bool sms;
  final bool orderUpdates;
  final bool paymentUpdates;
  final bool membershipUpdates;
  final bool promotions;
  final bool announcements;
  final List<String> mandatoryFields;
  final String? updatedAt;

  const NotificationPreferencesEntity({
    this.inApp = true,
    this.push = true,
    this.email = true,
    this.sms = false,
    this.orderUpdates = true,
    this.paymentUpdates = true,
    this.membershipUpdates = true,
    this.promotions = false,
    this.announcements = true,
    this.mandatoryFields = const ['inApp', 'orderUpdates', 'paymentUpdates'],
    this.updatedAt,
  });

  bool isMandatory(String fieldKey) => mandatoryFields.contains(fieldKey);

  NotificationPreferencesEntity copyWith({
    bool? inApp,
    bool? push,
    bool? email,
    bool? sms,
    bool? orderUpdates,
    bool? paymentUpdates,
    bool? membershipUpdates,
    bool? promotions,
    bool? announcements,
    List<String>? mandatoryFields,
    String? updatedAt,
  }) {
    return NotificationPreferencesEntity(
      inApp: inApp ?? this.inApp,
      push: push ?? this.push,
      email: email ?? this.email,
      sms: sms ?? this.sms,
      orderUpdates: orderUpdates ?? this.orderUpdates,
      paymentUpdates: paymentUpdates ?? this.paymentUpdates,
      membershipUpdates: membershipUpdates ?? this.membershipUpdates,
      promotions: promotions ?? this.promotions,
      announcements: announcements ?? this.announcements,
      mandatoryFields: mandatoryFields ?? this.mandatoryFields,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class PushRegistrationStatus {
  final bool firebaseConfigured;
  final DeviceNotificationPermission permissionStatus;
  final String? deviceTokenMasked;
  final bool backendRegistered;
  final bool fcmServerConfigured;

  const PushRegistrationStatus({
    this.firebaseConfigured = false,
    this.permissionStatus = DeviceNotificationPermission.unconfigured,
    this.deviceTokenMasked,
    this.backendRegistered = false,
    this.fcmServerConfigured = false,
  });
}
