import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/support_entities.dart';
import '../models/support_models.dart';

class SupportRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const SupportRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<SupportMetadataConfig> fetchCategories({
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.supportCategories,
      cancelToken: cancelToken,
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseMetadata(map);
  }

  Future<SupportContactConfig> fetchStoreContactConfig({
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.storeConfig,
      cancelToken: cancelToken,
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseStoreConfigContact(map);
  }

  Future<SupportTicketsPageResult> fetchTickets({
    String? status,
    String? category,
    String? search,
    int page = 1,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final qp = <String, dynamic>{
      'page': page,
      'limit': limit,
      if (status != null && status.isNotEmpty && status != 'ALL')
        'status': status,
      if (category != null && category.isNotEmpty && category != 'ALL')
        'category': category,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.supportTickets,
      queryParameters: qp,
      unwrap: false,
      cancelToken: cancelToken,
    );
    return SupportModels.parseTicketsPage(raw, fallbackPage: page);
  }

  Future<SupportTicketEntity> fetchTicketDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.supportTicketById(idOrNumber),
      cancelToken: cancelToken,
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseTicket(map);
  }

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
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.supportTickets,
      headers: idempotencyKey != null && idempotencyKey.isNotEmpty
          ? <String, dynamic>{'idempotency-key': idempotencyKey}
          : null,
      data: <String, dynamic>{
        'category': category,
        'priority': priority,
        'subject': subject.trim(),
        'description': description.trim(),
        if (issueTypeId != null && issueTypeId.trim().isNotEmpty)
          'issueTypeId': issueTypeId.trim(),
        if (orderId != null && orderId.trim().isNotEmpty)
          'orderId': orderId.trim(),
        if (relatedProductId != null && relatedProductId.trim().isNotEmpty)
          'relatedProductId': relatedProductId.trim(),
        if (affectedQuantity != null && affectedQuantity > 0)
          'affectedQuantity': affectedQuantity,
        if (preferredContactMethod != null &&
            preferredContactMethod.trim().isNotEmpty)
          'preferredContactMethod': preferredContactMethod.trim(),
        if (paymentId != null && paymentId.trim().isNotEmpty)
          'paymentId': paymentId.trim(),
        if (membershipTransactionId != null &&
            membershipTransactionId.trim().isNotEmpty)
          'membershipTransactionId': membershipTransactionId.trim(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'idempotencyKey': idempotencyKey,
      },
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseTicket(map);
  }

  Future<SupportTicketEntity> addMessage(
    String ticketIdOrNumber, {
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.supportTicketMessages(ticketIdOrNumber),
      data: <String, dynamic>{
        'message': message.trim(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
      },
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseTicket(map);
  }

  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  }) async {
    final MultipartFile multipart;
    if (bytes != null && bytes.isNotEmpty) {
      multipart = MultipartFile.fromBytes(bytes, filename: fileName);
    } else if (filePath != null && filePath.isNotEmpty) {
      multipart = await MultipartFile.fromFile(filePath, filename: fileName);
    } else {
      throw ArgumentError('Attachment bytes or filePath must be provided.');
    }

    final formData = FormData.fromMap(<String, dynamic>{
      'file': multipart,
    });
    final raw = await _apiClient.postMultipart<dynamic>(
      ApiEndpoints.supportAttachments,
      formData: formData,
      onSendProgress: (sent, total) {
        if (total > 0 && onProgress != null) {
          onProgress((sent / total).clamp(0.0, 1.0));
        }
      },
    );
    final map = raw is Map
        ? raw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    return SupportModels.parseAttachment(map);
  }

  Future<Uint8List> downloadAttachmentBytes(String storageKey) async {
    final res = await _apiClient.dio.get<List<int>>(
      ApiEndpoints.supportAttachmentByKey(storageKey),
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(res.data ?? const <int>[]);
  }

  Future<List<FaqItemEntity>> fetchFaqs({
    String? category,
    String? query,
    CancelToken? cancelToken,
  }) async {
    final qp = <String, dynamic>{
      if (category != null && category.isNotEmpty && category != 'All')
        'category': category,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    };
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.faqs,
      queryParameters: qp.isEmpty ? null : qp,
      cancelToken: cancelToken,
    );
    if (raw is! List) return const <FaqItemEntity>[];
    return raw
        .whereType<Map>()
        .map((e) => SupportModels.parseFaq(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .toList();
  }

  Future<List<KnowledgeArticleEntity>> fetchKnowledgeArticles({
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.knowledgeHub,
      cancelToken: cancelToken,
    );
    if (raw is! List) return const <KnowledgeArticleEntity>[];
    return raw
        .whereType<Map>()
        .map((e) => SupportModels.parseArticle(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .toList();
  }

  Future<KnowledgeArticleEntity?> fetchKnowledgeArticle(
    String slug, {
    CancelToken? cancelToken,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.knowledgeHubArticle(slug),
      cancelToken: cancelToken,
    );
    if (raw is Map) {
      return SupportModels.parseArticle(
        raw.map((k, v) => MapEntry(k.toString(), v)),
      );
    }
    return null;
  }

  Future<String> submitContactInquiry({
    required String name,
    required String phone,
    required String email,
    required String subject,
    required String message,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.contact,
      unwrap: false,
      data: <String, dynamic>{
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'subject': subject.trim(),
        'message': message.trim(),
      },
    );
    if (raw is Map && raw['message'] != null) {
      return raw['message'].toString();
    }
    return 'Inquiry received. Our support team will contact you shortly.';
  }
}
