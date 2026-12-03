import 'dart:typed_data';
import '../../domain/entities/support_entities.dart';
import '../../domain/repositories/support_repository.dart';
import '../datasources/support_remote_datasource.dart';

class SupportRepositoryImpl implements SupportRepository {
  final SupportRemoteDataSource _remoteDataSource;

  const SupportRepositoryImpl(this._remoteDataSource);

  @override
  Future<SupportMetadataSnapshot> fetchSupportMetadata() {
    return _remoteDataSource.fetchSupportMetadata();
  }

  @override
  Future<SupportTicketsFeedSnapshot> fetchTickets({
    String status = 'ALL',
    String category = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  }) {
    return _remoteDataSource.fetchTickets(
      status: status,
      category: category,
      search: search,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<SupportTicketEntity> fetchTicketDetail(String ticketId) {
    return _remoteDataSource.fetchTicketDetail(ticketId);
  }

  @override
  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) {
    return _remoteDataSource.uploadAttachment(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  @override
  Future<SupportTicketEntity> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? orderId,
    String? vendorOrderId,
    List<SupportAttachmentEntity> attachments = const [],
    required String idempotencyKey,
  }) {
    return _remoteDataSource.createTicket(
      category: category,
      subject: subject,
      description: description,
      priority: priority,
      orderId: orderId,
      vendorOrderId: vendorOrderId,
      attachments: attachments,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<SupportTicketEntity> addTicketMessage({
    required String ticketId,
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) {
    return _remoteDataSource.addTicketMessage(
      ticketId: ticketId,
      message: message,
      attachments: attachments,
    );
  }

  @override
  Future<List<FaqItemEntity>> fetchFaqs({
    String category = 'ALL',
    String query = '',
  }) {
    return _remoteDataSource.fetchFaqs(category: category, query: query);
  }

  @override
  Future<List<KnowledgeArticleEntity>> fetchKnowledgeArticles() {
    return _remoteDataSource.fetchKnowledgeArticles();
  }
}
