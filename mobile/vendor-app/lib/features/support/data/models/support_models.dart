import 'package:equatable/equatable.dart';

class SupportFaqEntry extends Equatable {
  const SupportFaqEntry({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  final String id;
  final String category;
  final String question;
  final String answer;

  factory SupportFaqEntry.fromJson(Map<String, dynamic> json) {
    return SupportFaqEntry(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString().trim().isNotEmpty == true
          ? json['category'].toString().trim()
          : 'General',
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => <Object?>[id, category, question, answer];
}

class SupportKnowledgeArticle extends Equatable {
  const SupportKnowledgeArticle({
    required this.id,
    required this.slug,
    required this.title,
    this.summary = '',
    this.category = 'Guides',
    this.readTimeMinutes = 3,
  });

  final String id;
  final String slug;
  final String title;
  final String summary;
  final String category;
  final int readTimeMinutes;

  factory SupportKnowledgeArticle.fromJson(Map<String, dynamic> json) {
    return SupportKnowledgeArticle(
      id: json['id']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      summary: json['summary']?.toString() ?? json['excerpt']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Guides',
      readTimeMinutes: (json['readTimeMinutes'] as num?)?.toInt() ?? 3,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, slug, title, summary, category, readTimeMinutes];
}

class SupportAttachment extends Equatable {
  const SupportAttachment({
    required this.id,
    required this.fileName,
    required this.storageKey,
    this.mimeType = 'application/octet-stream',
    this.fileSize = 0,
    this.url = '',
  });

  final String id;
  final String fileName;
  final String storageKey;
  final String mimeType;
  final int fileSize;
  final String url;

  factory SupportAttachment.fromJson(Map<String, dynamic> json) {
    return SupportAttachment(
      id: json['id']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? '',
      storageKey: json['storageKey']?.toString() ?? '',
      mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      url: json['url']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'fileName': fileName,
        'storageKey': storageKey,
        'mimeType': mimeType,
        'fileSize': fileSize,
        'url': url,
      };

  @override
  List<Object?> get props =>
      <Object?>[id, fileName, storageKey, mimeType, fileSize, url];
}

class SupportTicketMessage extends Equatable {
  const SupportTicketMessage({
    required this.id,
    required this.sender,
    required this.senderRole,
    required this.text,
    required this.timestamp,
    this.attachments = const <SupportAttachment>[],
  });

  final String id;
  final String sender;
  final String senderRole;
  final String text;
  final String timestamp;
  final List<SupportAttachment> attachments;

  bool get isVendor => senderRole.toUpperCase() == 'VENDOR';

  factory SupportTicketMessage.fromJson(Map<String, dynamic> json) {
    final rawSenderRole = json['senderRole']?.toString().trim();
    final rawSender = json['sender']?.toString().trim();
    final resolvedRole = (rawSenderRole != null && rawSenderRole.isNotEmpty)
        ? rawSenderRole.toUpperCase()
        : (rawSender?.toUpperCase() == 'SUPPORT' ? 'ADMIN' : 'VENDOR');
    final resolvedSender =
        json['senderName']?.toString().trim().isNotEmpty == true
            ? json['senderName'].toString().trim()
            : (rawSender != null && rawSender.isNotEmpty
                ? rawSender
                : (resolvedRole == 'VENDOR' ? 'Vendor' : 'Partner Support'));

    final rawAtt = json['attachments'];
    final atts = rawAtt is List
        ? rawAtt
            .whereType<Map>()
            .map(
                (m) => SupportAttachment.fromJson(Map<String, dynamic>.from(m)))
            .toList(growable: false)
        : const <SupportAttachment>[];

    return SupportTicketMessage(
      id: json['id']?.toString() ??
          'msg-${json['timestamp'] ?? DateTime.now().millisecondsSinceEpoch}',
      sender: resolvedSender,
      senderRole: resolvedRole,
      text: json['text']?.toString() ?? json['message']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      attachments: atts,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, sender, senderRole, text, timestamp, attachments];
}

class VendorSupportTicket extends Equatable {
  const VendorSupportTicket({
    required this.id,
    required this.ticketNumber,
    required this.subject,
    required this.category,
    required this.priority,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.vendorId = '',
    this.relatedOrderId,
    this.relatedProductId,
    this.relatedWarehouseId,
    this.relatedSettlementId,
    this.resolutionNote,
    this.attachments = const <SupportAttachment>[],
    this.messages = const <SupportTicketMessage>[],
  });

  final String id;
  final String ticketNumber;
  final String vendorId;
  final String subject;
  final String category;
  final String priority;
  final String description;
  final String status;
  final String createdAt;
  final String updatedAt;
  final String? relatedOrderId;
  final String? relatedProductId;
  final String? relatedWarehouseId;
  final String? relatedSettlementId;
  final String? resolutionNote;
  final List<SupportAttachment> attachments;
  final List<SupportTicketMessage> messages;

  bool get isClosed => status.trim().toUpperCase() == 'CLOSED';

  factory VendorSupportTicket.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final msgs = rawMsgs is List
        ? rawMsgs
            .whereType<Map>()
            .map(
              (m) =>
                  SupportTicketMessage.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList(growable: false)
        : const <SupportTicketMessage>[];
    final rawAtt = json['attachments'];
    final atts = rawAtt is List
        ? rawAtt
            .whereType<Map>()
            .map(
                (m) => SupportAttachment.fromJson(Map<String, dynamic>.from(m)))
            .toList(growable: false)
        : const <SupportAttachment>[];

    return VendorSupportTicket(
      id: json['id']?.toString() ?? '',
      ticketNumber:
          json['ticketNumber']?.toString() ?? json['id']?.toString() ?? 'TKT',
      vendorId: json['vendorId']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      category: (json['category']?.toString() ?? 'TECHNICAL').toUpperCase(),
      priority: (json['priority']?.toString() ?? 'MEDIUM').toUpperCase(),
      description: json['description']?.toString() ?? '',
      status: (json['status']?.toString() ?? 'OPEN').toUpperCase(),
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt:
          json['updatedAt']?.toString() ?? json['createdAt']?.toString() ?? '',
      relatedOrderId: json['relatedOrderId']?.toString(),
      relatedProductId: json['relatedProductId']?.toString(),
      relatedWarehouseId: json['relatedWarehouseId']?.toString(),
      relatedSettlementId: json['relatedSettlementId']?.toString(),
      resolutionNote: json['resolutionNote']?.toString(),
      attachments: atts,
      messages: msgs,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        ticketNumber,
        vendorId,
        subject,
        category,
        priority,
        description,
        status,
        createdAt,
        updatedAt,
        relatedOrderId,
        relatedProductId,
        relatedWarehouseId,
        relatedSettlementId,
        resolutionNote,
        attachments,
        messages,
      ];
}

class CreateSupportTicketPayload {
  const CreateSupportTicketPayload({
    required this.subject,
    required this.category,
    required this.priority,
    required this.description,
    this.relatedOrderId,
    this.relatedProductId,
    this.relatedWarehouseId,
    this.relatedSettlementId,
    this.attachments = const <SupportAttachment>[],
  });

  final String subject;
  final String category;
  final String priority;
  final String description;
  final String? relatedOrderId;
  final String? relatedProductId;
  final String? relatedWarehouseId;
  final String? relatedSettlementId;
  final List<SupportAttachment> attachments;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'subject': subject.trim(),
        'category': category,
        'priority': priority,
        'description': description.trim(),
        if (relatedOrderId != null && relatedOrderId!.trim().isNotEmpty)
          'relatedOrderId': relatedOrderId!.trim(),
        if (relatedProductId != null && relatedProductId!.trim().isNotEmpty)
          'relatedProductId': relatedProductId!.trim(),
        if (relatedWarehouseId != null && relatedWarehouseId!.trim().isNotEmpty)
          'relatedWarehouseId': relatedWarehouseId!.trim(),
        if (relatedSettlementId != null &&
            relatedSettlementId!.trim().isNotEmpty)
          'relatedSettlementId': relatedSettlementId!.trim(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
      };
}

abstract final class SupportCategoryOptions {
  static const List<({String apiValue, String label})> values =
      <({String apiValue, String label})>[
    (apiValue: 'DARK_STORE_LOGISTICS', label: 'Warehouse & Logistics'),
    (apiValue: 'ORDERS', label: 'Orders & Dispatch'),
    (apiValue: 'PAYMENT_SETTLEMENT', label: 'Payments & Settlements'),
    (apiValue: 'CATALOG', label: 'Catalog & Pricing'),
    (apiValue: 'KYC_COMPLIANCE', label: 'KYC & Documents'),
    (apiValue: 'TECHNICAL', label: 'Technical Issue'),
  ];

  static String labelFor(String apiValue) {
    final upper = apiValue.trim().toUpperCase();
    for (final item in values) {
      if (item.apiValue == upper) return item.label;
    }
    return upper.replaceAll('_', ' ');
  }
}
