enum SupportTicketStatus {
  open('OPEN', 'Open'),
  inProgress('IN_PROGRESS', 'In Progress'),
  resolved('RESOLVED', 'Resolved'),
  closed('CLOSED', 'Closed');

  final String apiValue;
  final String label;
  const SupportTicketStatus(this.apiValue, this.label);

  static SupportTicketStatus parse(String? raw) {
    return switch ((raw ?? '').trim().toUpperCase()) {
      'IN_PROGRESS' => SupportTicketStatus.inProgress,
      'RESOLVED' => SupportTicketStatus.resolved,
      'CLOSED' => SupportTicketStatus.closed,
      _ => SupportTicketStatus.open,
    };
  }
}

class SupportIssueTypeInfo {
  final String id;
  final String label;
  final String? defaultPriority;

  const SupportIssueTypeInfo({
    required this.id,
    required this.label,
    this.defaultPriority,
  });
}

class SupportCategoryInfo {
  final String? id;
  final String code;
  final String label;
  final String description;
  final List<SupportIssueTypeInfo> issueTypes;

  const SupportCategoryInfo({
    this.id,
    required this.code,
    required this.label,
    this.description = '',
    this.issueTypes = const [],
  });
}

class SupportPriorityOption {
  final String code;
  final String label;

  const SupportPriorityOption({
    required this.code,
    required this.label,
  });
}

class SupportAttachmentRules {
  final bool supported;
  final int maxFiles;
  final int maxSizeBytes;
  final List<String> allowedExtensions;

  const SupportAttachmentRules({
    this.supported = true,
    this.maxFiles = 3,
    this.maxSizeBytes = 5 * 1024 * 1024,
    this.allowedExtensions = const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  });
}

class SupportContactConfig {
  final String? supportPhone;
  final String? supportEmail;
  final String? websiteUrl;
  final String? operatingHours;
  final String? legalName;
  final String? cityState;

  const SupportContactConfig({
    this.supportPhone,
    this.supportEmail,
    this.websiteUrl,
    this.operatingHours,
    this.legalName,
    this.cityState,
  });

  bool get hasAnyChannel =>
      (supportPhone != null && supportPhone!.isNotEmpty) ||
      (supportEmail != null && supportEmail!.isNotEmpty) ||
      (websiteUrl != null && websiteUrl!.isNotEmpty);
}

class SupportMetadataConfig {
  final List<SupportCategoryInfo> categories;
  final List<SupportPriorityOption> priorities;
  final List<String> statuses;
  final SupportAttachmentRules attachmentRules;
  final SupportContactConfig contact;
  final String? refundPolicySummary;

  const SupportMetadataConfig({
    this.categories = const [],
    this.priorities = const [],
    this.statuses = const ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'],
    this.attachmentRules = const SupportAttachmentRules(),
    this.contact = const SupportContactConfig(),
    this.refundPolicySummary,
  });
}

class SupportAttachmentEntity {
  final String id;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final String storageKey;
  final String uploadedAt;

  const SupportAttachmentEntity({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    required this.storageKey,
    this.uploadedAt = '',
  });

  bool get isImage => mimeType.toLowerCase().startsWith('image/');

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'fileName': fileName,
        'mimeType': mimeType,
        'fileSize': fileSize,
        'storageKey': storageKey,
        'uploadedAt': uploadedAt,
      };
}

class SupportMessageEntity {
  final String sender;
  final String message;
  final String timestamp;
  final List<SupportAttachmentEntity> attachments;

  const SupportMessageEntity({
    required this.sender,
    required this.message,
    required this.timestamp,
    this.attachments = const [],
  });

  bool get isCustomer => sender.trim().toUpperCase() == 'CUSTOMER';
}

class SupportTicketEntity {
  final String id;
  final String ticketNumber;
  final String category;
  final String? issueTypeId;
  final String? issueTypeLabel;
  final String? orderId;
  final String? relatedProductId;
  final String? relatedProductName;
  final int? affectedQuantity;
  final String? preferredContactMethod;
  final String? paymentId;
  final String? membershipTransactionId;
  final String priority;
  final String subject;
  final String description;
  final SupportTicketStatus status;
  final List<SupportAttachmentEntity> attachments;
  final List<SupportMessageEntity> messages;
  final String createdAt;
  final String updatedAt;

  const SupportTicketEntity({
    required this.id,
    required this.ticketNumber,
    required this.category,
    this.issueTypeId,
    this.issueTypeLabel,
    this.orderId,
    this.relatedProductId,
    this.relatedProductName,
    this.affectedQuantity,
    this.preferredContactMethod,
    this.paymentId,
    this.membershipTransactionId,
    required this.priority,
    required this.subject,
    required this.description,
    required this.status,
    this.attachments = const [],
    this.messages = const [],
    this.createdAt = '',
    this.updatedAt = '',
  });

  bool get isClosed => status == SupportTicketStatus.closed;
  bool get canReply => !isClosed;
}

class SupportTicketsPageResult {
  final List<SupportTicketEntity> items;
  final int total;
  final int page;
  final int totalPages;
  final bool hasMore;

  const SupportTicketsPageResult({
    required this.items,
    required this.total,
    this.page = 1,
    this.totalPages = 1,
    this.hasMore = false,
  });
}

class FaqItemEntity {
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
}

class KnowledgeArticleEntity {
  final String id;
  final String slug;
  final String title;
  final String category;
  final String summary;
  final String content;
  final int readTimeMinutes;
  final String author;
  final String image;
  final List<String> tags;
  final String publishedAt;

  const KnowledgeArticleEntity({
    required this.id,
    required this.slug,
    required this.title,
    required this.category,
    required this.summary,
    required this.content,
    this.readTimeMinutes = 4,
    this.author = 'BUILDORA 60 Engineering Desk',
    this.image = '',
    this.tags = const [],
    this.publishedAt = '',
  });
}
