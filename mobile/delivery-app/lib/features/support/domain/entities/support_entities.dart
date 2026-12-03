import 'package:equatable/equatable.dart';

class SupportCategoryOption extends Equatable {
  final String code;
  final String label;
  final String description;

  const SupportCategoryOption({
    required this.code,
    required this.label,
    required this.description,
  });

  @override
  List<Object?> get props => [code, label, description];
}

class SupportPriorityOption extends Equatable {
  final String code;
  final String label;

  const SupportPriorityOption({
    required this.code,
    required this.label,
  });

  @override
  List<Object?> get props => [code, label];
}

class SupportAttachmentRules extends Equatable {
  final bool supported;
  final int maxFiles;
  final int maxSizeBytes;
  final List<String> allowedExtensions;

  const SupportAttachmentRules({
    required this.supported,
    required this.maxFiles,
    required this.maxSizeBytes,
    required this.allowedExtensions,
  });

  @override
  List<Object?> get props =>
      [supported, maxFiles, maxSizeBytes, allowedExtensions];
}

class SupportContactInfo extends Equatable {
  final String? supportPhone;
  final String? supportEmail;
  final String? websiteUrl;

  const SupportContactInfo({
    this.supportPhone,
    this.supportEmail,
    this.websiteUrl,
  });

  @override
  List<Object?> get props => [supportPhone, supportEmail, websiteUrl];
}

class SupportMetadataSnapshot extends Equatable {
  final List<SupportCategoryOption> categories;
  final List<SupportPriorityOption> priorities;
  final List<String> statuses;
  final SupportAttachmentRules attachmentRules;
  final SupportContactInfo contact;

  const SupportMetadataSnapshot({
    required this.categories,
    required this.priorities,
    required this.statuses,
    required this.attachmentRules,
    required this.contact,
  });

  @override
  List<Object?> get props =>
      [categories, priorities, statuses, attachmentRules, contact];
}

class SupportAttachmentEntity extends Equatable {
  final String id;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final String storageKey;
  final DateTime? uploadedAt;

  const SupportAttachmentEntity({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    required this.storageKey,
    this.uploadedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'mimeType': mimeType,
        'fileSize': fileSize,
        'storageKey': storageKey,
        if (uploadedAt != null) 'uploadedAt': uploadedAt!.toIso8601String(),
      };

  @override
  List<Object?> get props =>
      [id, fileName, mimeType, fileSize, storageKey, uploadedAt];
}

class SupportMessageEntity extends Equatable {
  final String sender;
  final String? senderName;
  final String message;
  final DateTime? timestamp;
  final List<SupportAttachmentEntity> attachments;

  const SupportMessageEntity({
    required this.sender,
    this.senderName,
    required this.message,
    this.timestamp,
    this.attachments = const [],
  });

  bool get isPartner => sender.toUpperCase() == 'DELIVERY_PARTNER';

  @override
  List<Object?> get props =>
      [sender, senderName, message, timestamp, attachments];
}

class SupportTicketEntity extends Equatable {
  final String id;
  final String ticketNumber;
  final String category;
  final String priority;
  final String subject;
  final String description;
  final String status;
  final String? orderId;
  final String? vendorOrderId;
  final String? resolutionNote;
  final List<SupportAttachmentEntity> attachments;
  final List<SupportMessageEntity> messages;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SupportTicketEntity({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.priority,
    required this.subject,
    required this.description,
    required this.status,
    this.orderId,
    this.vendorOrderId,
    this.resolutionNote,
    this.attachments = const [],
    this.messages = const [],
    this.createdAt,
    this.updatedAt,
  });

  bool get isClosedOrResolved {
    final s = status.trim().toUpperCase();
    return s == 'CLOSED' || s == 'RESOLVED';
  }

  @override
  List<Object?> get props => [
        id,
        ticketNumber,
        category,
        priority,
        subject,
        description,
        status,
        orderId,
        vendorOrderId,
        resolutionNote,
        attachments,
        messages,
        createdAt,
        updatedAt,
      ];
}

class SupportTicketsPagination extends Equatable {
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasMore;

  const SupportTicketsPagination({
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.hasMore,
  });

  @override
  List<Object?> get props => [total, page, limit, totalPages, hasMore];
}

class SupportTicketsFeedSnapshot extends Equatable {
  final List<SupportTicketEntity> items;
  final SupportTicketsPagination meta;

  const SupportTicketsFeedSnapshot({
    required this.items,
    required this.meta,
  });

  @override
  List<Object?> get props => [items, meta];
}

class FaqItemEntity extends Equatable {
  final String id;
  final String category;
  final String question;
  final String answer;

  const FaqItemEntity({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  @override
  List<Object?> get props => [id, category, question, answer];
}

class KnowledgeArticleEntity extends Equatable {
  final String id;
  final String slug;
  final String title;
  final String summary;
  final String category;
  final String? body;

  const KnowledgeArticleEntity({
    required this.id,
    required this.slug,
    required this.title,
    required this.summary,
    required this.category,
    this.body,
  });

  @override
  List<Object?> get props => [id, slug, title, summary, category, body];
}
