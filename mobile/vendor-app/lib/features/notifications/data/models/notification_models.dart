import 'package:equatable/equatable.dart';

enum NotificationCategoryFilter {
  all('ALL', 'All Alerts'),
  order('ORDER', 'Orders'),
  product('PRODUCT', 'Products'),
  stock('STOCK', 'Stock Alerts'),
  warehouse('WAREHOUSE', 'Warehouses'),
  settlement('SETTLEMENT', 'Settlements'),
  support('SUPPORT', 'Support'),
  announcement('ANNOUNCEMENT', 'Announcements');

  const NotificationCategoryFilter(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static NotificationCategoryFilter fromType(
    String? rawType, {
    String? actionUrl,
    Map<String, dynamic>? metadata,
  }) {
    final norm = (rawType ?? '').trim().toUpperCase();
    final url = (actionUrl ?? '').trim();
    if (norm == 'WAREHOUSE' ||
        url.startsWith('/warehouses') ||
        (metadata != null && metadata['warehouseId'] != null)) {
      return NotificationCategoryFilter.warehouse;
    }
    if (url.startsWith('/inventory')) {
      return NotificationCategoryFilter.stock;
    }
    if (url.startsWith('/settlements') || url.startsWith('/earnings')) {
      return NotificationCategoryFilter.settlement;
    }
    if (url.startsWith('/orders')) {
      return NotificationCategoryFilter.order;
    }
    switch (norm) {
      case 'ORDER':
      case 'ORDERS':
      case 'RETURN':
        return NotificationCategoryFilter.order;
      case 'PRODUCT':
        return NotificationCategoryFilter.product;
      case 'STOCK':
      case 'INVENTORY':
      case 'LOW_STOCK':
        return NotificationCategoryFilter.stock;
      case 'SETTLEMENT':
      case 'SETTLEMENTS':
      case 'PAYMENT':
      case 'PAYOUT':
      case 'FINANCE':
        return NotificationCategoryFilter.settlement;
      case 'SUPPORT':
        return NotificationCategoryFilter.support;
      case 'SYSTEM':
      case 'VENDOR_ONBOARDING':
      case 'ACCOUNT':
      case 'MEMBERSHIP':
      case 'DEAL':
        return NotificationCategoryFilter.announcement;
      default:
        return NotificationCategoryFilter.announcement;
    }
  }
}

enum NotificationSeverity {
  info('INFO', 'Info'),
  success('SUCCESS', 'Success'),
  warning('WARNING', 'Warning'),
  critical('CRITICAL', 'Critical');

  const NotificationSeverity(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static NotificationSeverity fromApi(String? raw) {
    final norm = (raw ?? 'INFO').trim().toUpperCase();
    for (final s in values) {
      if (s.apiValue == norm) return s;
    }
    return NotificationSeverity.info;
  }
}

enum NotificationReadFilter {
  all('ALL', 'All'),
  unread('UNREAD', 'Unread'),
  read('READ', 'Read');

  const NotificationReadFilter(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class VendorNotificationItem extends Equatable {
  const VendorNotificationItem({
    required this.id,
    this.type = 'SYSTEM',
    this.category = NotificationCategoryFilter.announcement,
    required this.title,
    required this.message,
    this.severity = NotificationSeverity.info,
    this.isRead = false,
    this.actionUrl,
    this.metadata = const <String, dynamic>{},
    this.createdAt = '',
    this.readAt,
  });

  final String id;
  final String type;
  final NotificationCategoryFilter category;
  final String title;
  final String message;
  final NotificationSeverity severity;
  final bool isRead;
  final String? actionUrl;
  final Map<String, dynamic> metadata;
  final String createdAt;
  final String? readAt;

  String? get orderId => _firstNonEmpty(<dynamic>[
        metadata['orderId'],
        metadata['vendorOrderId'],
      ]);
  String? get orderNumber => _firstNonEmpty(<dynamic>[
        metadata['orderNumber'],
      ]);
  String? get productId => _firstNonEmpty(<dynamic>[metadata['productId']]);
  String? get warehouseId => _firstNonEmpty(<dynamic>[metadata['warehouseId']]);
  String? get settlementId =>
      _firstNonEmpty(<dynamic>[metadata['settlementId']]);
  String? get ticketId => _firstNonEmpty(<dynamic>[metadata['ticketId']]);

  String get dateGroupLabel {
    final dt = DateTime.tryParse(createdAt)?.toLocal();
    if (dt == null) return 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final itemDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(itemDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return 'Earlier';
  }

  VendorNotificationItem copyWith({
    bool? isRead,
    String? readAt,
  }) {
    return VendorNotificationItem(
      id: id,
      type: type,
      category: category,
      title: title,
      message: message,
      severity: severity,
      isRead: isRead ?? this.isRead,
      actionUrl: actionUrl,
      metadata: metadata,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }

  factory VendorNotificationItem.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const <String, dynamic>{};
    final rawType = json['type']?.toString() ?? 'SYSTEM';
    final rawUrl = json['actionUrl']?.toString();
    final readFlag = json['isRead'] == true || json['read'] == true;
    return VendorNotificationItem(
      id: json['id']?.toString() ?? '',
      type: rawType.toUpperCase(),
      category: NotificationCategoryFilter.fromType(
        rawType,
        actionUrl: rawUrl,
        metadata: rawMeta,
      ),
      title: json['title']?.toString().trim().isNotEmpty == true
          ? json['title'].toString().trim()
          : 'Notification',
      message: json['message']?.toString() ?? '',
      severity: NotificationSeverity.fromApi(json['severity']?.toString()),
      isRead: readFlag,
      actionUrl: rawUrl,
      metadata: rawMeta,
      createdAt: json['createdAt']?.toString() ?? '',
      readAt: json['readAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        type,
        category,
        title,
        message,
        severity,
        isRead,
        actionUrl,
        metadata,
        createdAt,
        readAt,
      ];
}

class NotificationFeedPage extends Equatable {
  const NotificationFeedPage({
    this.items = const <VendorNotificationItem>[],
    this.unreadCount = 0,
    this.readCount = 0,
    this.total = 0,
    this.filteredTotal = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
    this.hasMore = false,
  });

  final List<VendorNotificationItem> items;
  final int unreadCount;
  final int readCount;
  final int total;
  final int filteredTotal;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;

  factory NotificationFeedPage.fromJson(Map<String, dynamic> json) {
    final map = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final list = (map['items'] as List<dynamic>? ??
            map['data'] as List<dynamic>? ??
            const <dynamic>[])
        .whereType<Map>()
        .map(
          (e) => VendorNotificationItem.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
    final meta = map['meta'] is Map
        ? Map<String, dynamic>.from(map['meta'] as Map)
        : const <String, dynamic>{};
    final pageNum = _toInt(meta['page']) ?? 1;
    final totalPagesNum = _toInt(meta['totalPages']) ?? 1;

    return NotificationFeedPage(
      items: list,
      unreadCount:
          _toInt(map['unreadCount']) ?? list.where((n) => !n.isRead).length,
      readCount: _toInt(map['readCount']) ?? list.where((n) => n.isRead).length,
      total: _toInt(map['total']) ?? list.length,
      filteredTotal:
          _toInt(map['filteredTotal']) ?? _toInt(meta['total']) ?? list.length,
      page: pageNum,
      limit: _toInt(meta['limit']) ?? 20,
      totalPages: totalPagesNum,
      hasMore: meta['hasMore'] == true || pageNum < totalPagesNum,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        items,
        unreadCount,
        readCount,
        total,
        filteredTotal,
        page,
        totalPages,
        hasMore,
      ];
}

class NotificationPreferencesModel extends Equatable {
  const NotificationPreferencesModel({
    this.inApp = true,
    this.push = true,
    this.email = true,
    this.sms = false,
    this.orderUpdates = true,
    this.productUpdates = true,
    this.stockAlerts = true,
    this.warehouseUpdates = true,
    this.settlementUpdates = true,
    this.supportUpdates = true,
    this.announcements = true,
    this.promotions = false,
    this.mandatoryFields = const <String>['inApp'],
    this.updatedAt = '',
  });

  final bool inApp;
  final bool push;
  final bool email;
  final bool sms;
  final bool orderUpdates;
  final bool productUpdates;
  final bool stockAlerts;
  final bool warehouseUpdates;
  final bool settlementUpdates;
  final bool supportUpdates;
  final bool announcements;
  final bool promotions;
  final List<String> mandatoryFields;
  final String updatedAt;

  bool isMandatory(String field) => mandatoryFields.contains(field);

  NotificationPreferencesModel copyWith({
    bool? inApp,
    bool? push,
    bool? email,
    bool? sms,
    bool? orderUpdates,
    bool? productUpdates,
    bool? stockAlerts,
    bool? warehouseUpdates,
    bool? settlementUpdates,
    bool? supportUpdates,
    bool? announcements,
    bool? promotions,
  }) {
    return NotificationPreferencesModel(
      inApp: isMandatory('inApp') ? true : (inApp ?? this.inApp),
      push: push ?? this.push,
      email: email ?? this.email,
      sms: sms ?? this.sms,
      orderUpdates: orderUpdates ?? this.orderUpdates,
      productUpdates: productUpdates ?? this.productUpdates,
      stockAlerts: stockAlerts ?? this.stockAlerts,
      warehouseUpdates: warehouseUpdates ?? this.warehouseUpdates,
      settlementUpdates: settlementUpdates ?? this.settlementUpdates,
      supportUpdates: supportUpdates ?? this.supportUpdates,
      announcements: announcements ?? this.announcements,
      promotions: promotions ?? this.promotions,
      mandatoryFields: mandatoryFields,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toUpdatePayload() => <String, dynamic>{
        'inApp': inApp,
        'push': push,
        'email': email,
        'sms': sms,
        'orderUpdates': orderUpdates,
        'productUpdates': productUpdates,
        'stockAlerts': stockAlerts,
        'warehouseUpdates': warehouseUpdates,
        'settlementUpdates': settlementUpdates,
        'paymentUpdates': settlementUpdates,
        'supportUpdates': supportUpdates,
        'announcements': announcements,
        'promotions': promotions,
      };

  factory NotificationPreferencesModel.fromJson(Map<String, dynamic> json) {
    final map = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    return NotificationPreferencesModel(
      inApp: map['inApp'] != false,
      push: map['push'] != false,
      email: map['email'] != false,
      sms: map['sms'] == true,
      orderUpdates: map['orderUpdates'] != false,
      productUpdates: map['productUpdates'] != false,
      stockAlerts: map['stockAlerts'] != false,
      warehouseUpdates: map['warehouseUpdates'] != false,
      settlementUpdates: map['settlementUpdates'] != false,
      supportUpdates: map['supportUpdates'] != false,
      announcements: map['announcements'] != false,
      promotions: map['promotions'] == true,
      mandatoryFields:
          (map['mandatoryFields'] as List<dynamic>? ?? const <dynamic>['inApp'])
              .map((e) => e.toString())
              .toList(),
      updatedAt: map['updatedAt']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[
        inApp,
        push,
        email,
        sms,
        orderUpdates,
        productUpdates,
        stockAlerts,
        warehouseUpdates,
        settlementUpdates,
        supportUpdates,
        announcements,
        promotions,
        mandatoryFields,
        updatedAt,
      ];
}

class NotificationDeepLinkTarget extends Equatable {
  const NotificationDeepLinkTarget({
    required this.routePath,
    this.isAvailable = true,
    this.unavailableReason,
  });

  final String routePath;
  final bool isAvailable;
  final String? unavailableReason;

  @override
  List<Object?> get props =>
      <Object?>[routePath, isAvailable, unavailableReason];
}

String? _firstNonEmpty(List<dynamic> candidates) {
  for (final c in candidates) {
    final str = c?.toString().trim() ?? '';
    if (str.isNotEmpty) return str;
  }
  return null;
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}
