import '../../domain/entities/support_entities.dart';

class SupportModels {
  SupportModels._();

  static Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const <String, dynamic>{};
  }

  static SupportAttachmentEntity parseAttachment(Map<String, dynamic> json) {
    return SupportAttachmentEntity(
      id: (json['id'] ?? '').toString(),
      fileName: (json['fileName'] ?? 'attachment').toString(),
      mimeType: (json['mimeType'] ?? 'application/octet-stream').toString(),
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      storageKey: (json['storageKey'] ?? '').toString(),
      uploadedAt: (json['uploadedAt'] ?? '').toString(),
    );
  }

  static SupportMessageEntity parseMessage(Map<String, dynamic> json) {
    final rawAtt = json['attachments'];
    final attachments = rawAtt is List
        ? rawAtt
            .whereType<Map>()
            .map((e) => parseAttachment(_asMap(e)))
            .where((a) => a.storageKey.isNotEmpty)
            .toList()
        : const <SupportAttachmentEntity>[];

    return SupportMessageEntity(
      sender: (json['sender'] ?? 'SUPPORT_AGENT').toString(),
      message: (json['message'] ?? json['text'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      attachments: attachments,
    );
  }

  static SupportTicketEntity parseTicket(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final messages = rawMsgs is List
        ? rawMsgs.whereType<Map>().map((e) => parseMessage(_asMap(e))).toList()
        : const <SupportMessageEntity>[];

    final rawAtt = json['attachments'];
    final attachments = rawAtt is List
        ? rawAtt
            .whereType<Map>()
            .map((e) => parseAttachment(_asMap(e)))
            .where((a) => a.storageKey.isNotEmpty)
            .toList()
        : const <SupportAttachmentEntity>[];

    return SupportTicketEntity(
      id: (json['id'] ?? '').toString(),
      ticketNumber: (json['ticketNumber'] ?? json['id'] ?? '').toString(),
      category: (json['category'] ?? 'OTHER').toString().toUpperCase(),
      issueTypeId: _nonEmptyOrNull(json['issueTypeId']),
      issueTypeLabel: _nonEmptyOrNull(json['issueTypeLabel']),
      orderId: json['orderId']?.toString() ?? json['relatedOrderId']?.toString(),
      relatedProductId: _nonEmptyOrNull(json['relatedProductId']),
      relatedProductName: _nonEmptyOrNull(json['relatedProductName']),
      affectedQuantity: (json['affectedQuantity'] as num?)?.toInt(),
      preferredContactMethod: _nonEmptyOrNull(json['preferredContactMethod']),
      paymentId: json['paymentId']?.toString(),
      membershipTransactionId: json['membershipTransactionId']?.toString(),
      priority: (json['priority'] ?? 'MEDIUM').toString().toUpperCase(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: SupportTicketStatus.parse(json['status']?.toString()),
      attachments: attachments,
      messages: messages,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? json['createdAt'] ?? '').toString(),
    );
  }

  static SupportTicketsPageResult parseTicketsPage(
    dynamic raw, {
    int fallbackPage = 1,
  }) {
    if (raw is List) {
      final items = raw
          .whereType<Map>()
          .map((e) => parseTicket(_asMap(e)))
          .where((t) => t.id.isNotEmpty)
          .toList();
      return SupportTicketsPageResult(
        items: items,
        total: items.length,
        page: fallbackPage,
        totalPages: 1,
        hasMore: false,
      );
    }

    final map = _asMap(raw);
    final rawList = map['data'] is List
        ? map['data'] as List
        : map['items'] is List
            ? map['items'] as List
            : const <dynamic>[];
    final items = rawList
        .whereType<Map>()
        .map((e) => parseTicket(_asMap(e)))
        .where((t) => t.id.isNotEmpty)
        .toList();
    final meta = _asMap(map['meta']);
    final total = (meta['total'] as num?)?.toInt() ?? items.length;
    final page = (meta['page'] as num?)?.toInt() ?? fallbackPage;
    final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
    final hasMore = meta['hasMore'] == true;

    return SupportTicketsPageResult(
      items: items,
      total: total,
      page: page,
      totalPages: totalPages,
      hasMore: hasMore,
    );
  }

  static SupportMetadataConfig parseMetadata(Map<String, dynamic> json) {
    final catsRaw = json['categories'];
    final cats = catsRaw is List
        ? catsRaw.whereType<Map>().map((e) {
            final m = _asMap(e);
            final rawIssues = m['issueTypes'];
            final issues = rawIssues is List
                ? rawIssues.whereType<Map>().map((it) {
                    final im = _asMap(it);
                    return SupportIssueTypeInfo(
                      id: (im['id'] ?? '').toString(),
                      label: (im['label'] ?? im['id'] ?? '').toString(),
                      defaultPriority: _nonEmptyOrNull(im['defaultPriority']),
                    );
                  }).where((it) => it.id.isNotEmpty).toList()
                : const <SupportIssueTypeInfo>[];
            return SupportCategoryInfo(
              id: _nonEmptyOrNull(m['id']),
              code: (m['code'] ?? 'OTHER').toString(),
              label: (m['label'] ?? m['name'] ?? m['code'] ?? 'Other').toString(),
              description: (m['description'] ?? '').toString(),
              issueTypes: issues,
            );
          }).toList()
        : const <SupportCategoryInfo>[];

    final priosRaw = json['priorities'];
    final prios = priosRaw is List
        ? priosRaw.whereType<Map>().map((e) {
            final m = _asMap(e);
            return SupportPriorityOption(
              code: (m['code'] ?? 'MEDIUM').toString(),
              label: (m['label'] ?? m['code'] ?? 'Medium').toString(),
            );
          }).toList()
        : const <SupportPriorityOption>[];

    final statusesRaw = json['statuses'];
    final statuses = statusesRaw is List
        ? statusesRaw.map((e) => e.toString()).toList()
        : const ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

    final attMap = _asMap(json['attachments']);
    final extsRaw = attMap['allowedExtensions'];
    final attachmentRules = SupportAttachmentRules(
      supported: attMap['supported'] != false,
      maxFiles: (attMap['maxFiles'] as num?)?.toInt() ?? 3,
      maxSizeBytes:
          (attMap['maxSizeBytes'] as num?)?.toInt() ?? 5 * 1024 * 1024,
      allowedExtensions: extsRaw is List
          ? extsRaw.map((e) => e.toString().toLowerCase()).toList()
          : const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );

    final contactMap = _asMap(json['contact']);
    final contact = SupportContactConfig(
      supportPhone: _nonEmptyOrNull(contactMap['supportPhone']),
      supportEmail: _nonEmptyOrNull(contactMap['supportEmail']),
      websiteUrl: _nonEmptyOrNull(contactMap['websiteUrl']),
      operatingHours: _nonEmptyOrNull(contactMap['operatingHours']),
    );

    final rawRefundPolicy = json['refundPolicySummary'];
    final refundPolicySummary = rawRefundPolicy is Map
        ? _nonEmptyOrNull(rawRefundPolicy['note'])
        : _nonEmptyOrNull(rawRefundPolicy);

    return SupportMetadataConfig(
      categories: cats,
      priorities: prios,
      statuses: statuses,
      attachmentRules: attachmentRules,
      contact: contact,
      refundPolicySummary: refundPolicySummary,
    );
  }

  static SupportContactConfig parseStoreConfigContact(
      Map<String, dynamic> json) {
    final deliveryCfg = _asMap(json['deliveryConfig']);
    final city = (json['city'] ?? '').toString().trim();
    final state = (json['state'] ?? '').toString().trim();
    final cityState = [city, state].where((s) => s.isNotEmpty).join(', ');
    return SupportContactConfig(
      supportPhone: _nonEmptyOrNull(json['supportPhone']),
      supportEmail: _nonEmptyOrNull(json['supportEmail']),
      websiteUrl: _nonEmptyOrNull(json['websiteUrl']),
      operatingHours: _nonEmptyOrNull(deliveryCfg['standardEtaText']),
      legalName: _nonEmptyOrNull(json['legalName'] ?? json['storeName']),
      cityState: cityState.isEmpty ? null : cityState,
    );
  }

  static FaqItemEntity parseFaq(Map<String, dynamic> json) {
    return FaqItemEntity(
      id: (json['id'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      question: (json['question'] ?? '').toString(),
      answer: (json['answer'] ?? '').toString(),
    );
  }

  static KnowledgeArticleEntity parseArticle(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return KnowledgeArticleEntity(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: (json['category'] ?? 'Construction Guide').toString(),
      summary: (json['summary'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      readTimeMinutes: (json['readTimeMinutes'] as num?)?.toInt() ?? 4,
      author: (json['author'] ?? 'BUILDORA 60 Engineering Desk').toString(),
      image: (json['image'] ?? '').toString(),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList()
          : const [],
      publishedAt: (json['publishedAt'] ?? '').toString(),
    );
  }

  static String? _nonEmptyOrNull(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }
}
