import 'dart:typed_data';
import '../entities/support_entities.dart';

abstract class SupportRepository {
  Future<SupportMetadataSnapshot> fetchSupportMetadata();

  Future<SupportTicketsFeedSnapshot> fetchTickets({
    String status = 'ALL',
    String category = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  });

  Future<SupportTicketEntity> fetchTicketDetail(String ticketId);

  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  });

  Future<SupportTicketEntity> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? orderId,
    String? vendorOrderId,
    List<SupportAttachmentEntity> attachments = const [],
    required String idempotencyKey,
  });

  Future<SupportTicketEntity> addTicketMessage({
    required String ticketId,
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  });

  Future<List<FaqItemEntity>> fetchFaqs({
    String category = 'ALL',
    String query = '',
  });

  Future<List<KnowledgeArticleEntity>> fetchKnowledgeArticles();
}
