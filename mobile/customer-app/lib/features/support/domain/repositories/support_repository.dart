import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../entities/support_entities.dart';

abstract class SupportRepository {
  Future<SupportMetadataConfig> getCategories({CancelToken? cancelToken});

  Future<SupportContactConfig> getStoreContactConfig({
    CancelToken? cancelToken,
  });

  Future<SupportTicketsPageResult> getTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  });

  Future<SupportTicketEntity> getTicketDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  });

  Future<SupportTicketEntity> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? issueTypeId,
    String? orderId,
    String? relatedProductId,
    int? affectedQuantity,
    String? preferredContactMethod,
    String? paymentId,
    String? membershipTransactionId,
    List<SupportAttachmentEntity> attachments = const [],
    String? idempotencyKey,
  });

  Future<SupportTicketEntity> addMessage(
    String ticketIdOrNumber, {
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  });

  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  });

  Future<Uint8List> downloadAttachmentBytes(String storageKey);

  Future<List<FaqItemEntity>> getFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  });

  Future<List<KnowledgeArticleEntity>> getKnowledgeArticles({
    CancelToken? cancelToken,
  });

  Future<KnowledgeArticleEntity?> getKnowledgeArticle(
    String slug, {
    CancelToken? cancelToken,
  });

  Future<String> submitContactInquiry({
    required String name,
    required String phone,
    required String email,
    required String subject,
    required String message,
  });
}
