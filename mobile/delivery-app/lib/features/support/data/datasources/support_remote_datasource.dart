import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/support_entities.dart';
import '../models/support_models.dart';

class SupportRemoteDataSource {
  final ApiClient _apiClient;

  const SupportRemoteDataSource(this._apiClient);

  Future<SupportMetadataSnapshot> fetchSupportMetadata() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.supportCategories,
      );
      return SupportPayloadParser.parseMetadata(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SupportTicketsFeedSnapshot> fetchTickets({
    String status = 'ALL',
    String category = 'ALL',
    String search = '',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'status': status,
        'category': category,
        'page': page,
        'limit': limit,
      };
      if (search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.supportTickets,
        queryParameters: params,
      );
      return SupportPayloadParser.parseTicketsFeed(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SupportTicketEntity> fetchTicketDetail(String ticketId) async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.supportTicketDetail(ticketId),
      );
      return SupportPayloadParser.parseTicketResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SupportAttachmentEntity> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: fileName,
          contentType: DioMediaType.parse(mimeType),
        ),
      });
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.supportAttachments,
        data: form,
      );
      return SupportPayloadParser.parseAttachmentResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SupportTicketEntity> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? orderId,
    String? vendorOrderId,
    List<SupportAttachmentEntity> attachments = const [],
    required String idempotencyKey,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.supportTickets,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        data: {
          'category': category,
          'subject': subject,
          'description': description,
          'priority': priority,
          if (orderId != null && orderId.trim().isNotEmpty)
            'orderId': orderId.trim(),
          if (vendorOrderId != null && vendorOrderId.trim().isNotEmpty)
            'vendorOrderId': vendorOrderId.trim(),
          if (attachments.isNotEmpty)
            'attachments': attachments.map((a) => a.toJson()).toList(),
          'idempotencyKey': idempotencyKey,
        },
      );
      return SupportPayloadParser.parseTicketResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SupportTicketEntity> addTicketMessage({
    required String ticketId,
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.supportTicketMessages(ticketId),
        data: {
          'message': message,
          if (attachments.isNotEmpty)
            'attachments': attachments.map((a) => a.toJson()).toList(),
        },
      );
      return SupportPayloadParser.parseTicketResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<List<FaqItemEntity>> fetchFaqs({
    String category = 'ALL',
    String query = '',
  }) async {
    try {
      final params = <String, dynamic>{};
      if (category.isNotEmpty && category.toUpperCase() != 'ALL') {
        params['category'] = category;
      }
      if (query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.faqs,
        queryParameters: params,
      );
      return SupportPayloadParser.parseFaqs(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<List<KnowledgeArticleEntity>> fetchKnowledgeArticles() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(ApiEndpoints.knowledgeHub);
      return SupportPayloadParser.parseArticles(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const InvalidResponseException(
      'Malformed support payload received from backend.',
    );
  }
}
