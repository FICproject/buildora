import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../domain/entities/support_entities.dart';
import '../../domain/repositories/support_repository.dart';
import '../datasources/support_remote_datasource.dart';

class SupportRepositoryImpl implements SupportRepository {
  final SupportRemoteDataSource _remote;

  const SupportRepositoryImpl({required SupportRemoteDataSource remote})
      : _remote = remote;

  @override
  Future<SupportMetadataConfig> getCategories({CancelToken? cancelToken}) {
    return _remote.fetchCategories(cancelToken: cancelToken);
  }

  @override
  Future<SupportContactConfig> getStoreContactConfig({
    CancelToken? cancelToken,
  }) {
    return _remote.fetchStoreContactConfig(cancelToken: cancelToken);
  }

  @override
  Future<SupportTicketsPageResult> getTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    return _remote.fetchTickets(
      status: status,
      category: category,
      search: search,
      page: page,
      limit: limit,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<SupportTicketEntity> getTicketDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) {
    return _remote.fetchTicketDetails(idOrNumber, cancelToken: cancelToken);
  }

  @override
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
  }) {
    return _remote.createTicket(
      category: category,
      subject: subject,
      description: description,
      priority: priority,
      issueTypeId: issueTypeId,
      orderId: orderId,
      relatedProductId: relatedProductId,
      affectedQuantity: affectedQuantity,
      preferredContactMethod: preferredContactMethod,
      paymentId: paymentId,
      membershipTransactionId: membershipTransactionId,
      attachments: attachments,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<SupportTicketEntity> addMessage(
    String ticketIdOrNumber, {
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) {
    return _remote.addMessage(
      ticketIdOrNumber,
      message: message,
      attachments: attachments,
    );
  }

  @override
  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  }) {
    return _remote.uploadAttachment(
      fileName: fileName,
      bytes: bytes,
      filePath: filePath,
      onProgress: onProgress,
    );
  }

  @override
  Future<Uint8List> downloadAttachmentBytes(String storageKey) {
    return _remote.downloadAttachmentBytes(storageKey);
  }

  @override
  Future<List<FaqItemEntity>> getFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  }) {
    return _remote.fetchFaqs(
      category: category,
      query: query,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<List<KnowledgeArticleEntity>> getKnowledgeArticles({
    CancelToken? cancelToken,
  }) {
    return _remote.fetchKnowledgeArticles(cancelToken: cancelToken);
  }

  @override
  Future<KnowledgeArticleEntity?> getKnowledgeArticle(
    String slug, {
    CancelToken? cancelToken,
  }) {
    return _remote.fetchKnowledgeArticle(slug, cancelToken: cancelToken);
  }

  @override
  Future<String> submitContactInquiry({
    required String name,
    required String phone,
    required String email,
    required String subject,
    required String message,
  }) {
    return _remote.submitContactInquiry(
      name: name,
      phone: phone,
      email: email,
      subject: subject,
      message: message,
    );
  }
}
