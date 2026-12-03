import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/support_entities.dart';

class SupportPayloadParser {
  SupportPayloadParser._();

  static SupportMetadataSnapshot parseMetadata(Map<String, dynamic> raw) {
    final data = _asMap(raw['data']);
    final catsRaw = data['categories'];
    final cats = catsRaw is List
        ? catsRaw.whereType<Map>().map((e) {
            final m = Map<String, dynamic>.from(e);
            return SupportCategoryOption(
              code: _asString(m['code']) ?? 'OTHER',
              label: _asString(m['label']) ?? 'Other',
              description: _asString(m['description']) ?? '',
            );
          }).toList()
        : const <SupportCategoryOption>[];

    final priosRaw = data['priorities'];
    final prios = priosRaw is List
        ? priosRaw.whereType<Map>().map((e) {
            final m = Map<String, dynamic>.from(e);
            return SupportPriorityOption(
              code: _asString(m['code']) ?? 'MEDIUM',
              label: _asString(m['label']) ?? 'Medium',
            );
          }).toList()
        : const <SupportPriorityOption>[];

    final statusesRaw = data['statuses'];
    final statuses = statusesRaw is List
        ? statusesRaw.map((e) => e.toString()).toList()
        : const <String>['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

    final attMap = _asMap(data['attachments']);
    final extsRaw = attMap['allowedExtensions'];
    final exts = extsRaw is List
        ? extsRaw.map((e) => e.toString()).toList()
        : const <String>['pdf', 'jpg', 'jpeg', 'png', 'webp'];

    final contactMap = _asMap(data['contact']);

    return SupportMetadataSnapshot(
      categories: cats,
      priorities: prios,
      statuses: statuses,
      attachmentRules: SupportAttachmentRules(
        supported: attMap['supported'] != false,
        maxFiles: _asInt(attMap['maxFiles']) ?? 3,
        maxSizeBytes: _asInt(attMap['maxSizeBytes']) ?? 5 * 1024 * 1024,
        allowedExtensions: exts,
      ),
      contact: SupportContactInfo(
        supportPhone: _asString(contactMap['supportPhone']),
        supportEmail: _asString(contactMap['supportEmail']),
        websiteUrl: _asString(contactMap['websiteUrl']),
      ),
    );
  }

  static SupportTicketsFeedSnapshot parseTicketsFeed(Map<String, dynamic> raw) {
    final itemsRaw = raw['data'];
    final items = itemsRaw is List
        ? itemsRaw
            .whereType<Map>()
            .map((e) => parseTicket(Map<String, dynamic>.from(e)))
            .toList()
        : const <SupportTicketEntity>[];

    final metaMap = _asMap(raw['meta']);
    return SupportTicketsFeedSnapshot(
      items: items,
      meta: SupportTicketsPagination(
        total: _asInt(metaMap['total']) ?? items.length,
        page: _asInt(metaMap['page']) ?? 1,
        limit: _asInt(metaMap['limit']) ?? 20,
        totalPages: _asInt(metaMap['totalPages']) ?? (items.isEmpty ? 0 : 1),
        hasMore: metaMap['hasMore'] == true,
      ),
    );
  }

  static SupportTicketEntity parseTicketResponse(Map<String, dynamic> raw) {
    final data = raw['data'];
    if (data is Map) {
      return parseTicket(Map<String, dynamic>.from(data));
    }
    throw const InvalidResponseException(
      'Malformed support ticket response from backend.',
    );
  }

  static SupportTicketEntity parseTicket(Map<String, dynamic> map) {
    final attRaw = map['attachments'];
    final attachments = attRaw is List
        ? attRaw
            .whereType<Map>()
            .map((e) => parseAttachment(Map<String, dynamic>.from(e)))
            .toList()
        : const <SupportAttachmentEntity>[];

    final msgRaw = map['messages'];
    final messages = msgRaw is List
        ? msgRaw
            .whereType<Map>()
            .map((e) => _parseMessage(Map<String, dynamic>.from(e)))
            .toList()
        : const <SupportMessageEntity>[];

    final id = _asString(map['id']) ?? '';
    return SupportTicketEntity(
      id: id,
      ticketNumber: _asString(map['ticketNumber']) ?? id,
      category: _asString(map['category']) ?? 'OTHER',
      priority: _asString(map['priority']) ?? 'MEDIUM',
      subject: _asString(map['subject']) ?? 'Support Request',
      description: _asString(map['description']) ?? '',
      status: _asString(map['status']) ?? 'OPEN',
      orderId: _asString(map['orderNumber']) ?? _asString(map['orderId']),
      vendorOrderId: _asString(map['vendorOrderId']),
      resolutionNote: _asString(map['resolutionNote']),
      attachments: attachments,
      messages: messages,
      createdAt: _asDateTime(map['createdAt']),
      updatedAt: _asDateTime(map['updatedAt']),
    );
  }

  static SupportAttachmentEntity parseAttachmentResponse(
    Map<String, dynamic> raw,
  ) {
    final data = raw['data'];
    if (data is Map) {
      return parseAttachment(Map<String, dynamic>.from(data));
    }
    throw const InvalidResponseException(
      'Malformed support attachment response.',
    );
  }

  static SupportAttachmentEntity parseAttachment(Map<String, dynamic> map) {
    return SupportAttachmentEntity(
      id: _asString(map['id']) ?? '',
      fileName: _asString(map['fileName']) ?? 'attachment',
      mimeType: _asString(map['mimeType']) ?? 'application/octet-stream',
      fileSize: _asInt(map['fileSize']) ?? 0,
      storageKey: _asString(map['storageKey']) ?? '',
      uploadedAt: _asDateTime(map['uploadedAt']),
    );
  }

  static SupportMessageEntity _parseMessage(Map<String, dynamic> map) {
    final attRaw = map['attachments'];
    final attachments = attRaw is List
        ? attRaw
            .whereType<Map>()
            .map((e) => parseAttachment(Map<String, dynamic>.from(e)))
            .toList()
        : const <SupportAttachmentEntity>[];

    return SupportMessageEntity(
      sender: _asString(map['sender']) ?? 'SUPPORT',
      senderName: _asString(map['senderName']),
      message: _asString(map['message']) ?? '',
      timestamp: _asDateTime(map['timestamp']),
      attachments: attachments,
    );
  }

  static List<FaqItemEntity> parseFaqs(Map<String, dynamic> raw) {
    final listRaw = raw['data'];
    if (listRaw is! List) return const <FaqItemEntity>[];
    return listRaw.whereType<Map>().map((e) {
      final m = Map<String, dynamic>.from(e);
      return FaqItemEntity(
        id: _asString(m['id']) ?? '',
        category: _asString(m['category']) ?? 'General',
        question: _asString(m['question']) ?? '',
        answer: _asString(m['answer']) ?? '',
      );
    }).toList();
  }

  static List<KnowledgeArticleEntity> parseArticles(Map<String, dynamic> raw) {
    final listRaw = raw['data'];
    if (listRaw is! List) return const <KnowledgeArticleEntity>[];
    return listRaw.whereType<Map>().map((e) {
      final m = Map<String, dynamic>.from(e);
      return KnowledgeArticleEntity(
        id: _asString(m['id']) ?? '',
        slug: _asString(m['slug']) ?? '',
        title: _asString(m['title']) ?? '',
        summary: _asString(m['summary']) ?? _asString(m['excerpt']) ?? '',
        category: _asString(m['category']) ?? 'Guide',
        body: _asString(m['content']) ?? _asString(m['body']),
      );
    }).toList();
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
