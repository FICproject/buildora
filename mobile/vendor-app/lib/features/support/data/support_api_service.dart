import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import 'models/support_models.dart';

class SupportApiService {
  const SupportApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<SupportFaqEntry>> fetchFaqs({
    String? category,
    String? query,
  }) async {
    return _apiClient.get<List<SupportFaqEntry>>(
      ApiEndpoints.faqs,
      queryParameters: <String, dynamic>{
        if (category != null && category.trim().isNotEmpty && category != 'All')
          'category': category.trim(),
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map((e) => SupportFaqEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      },
    );
  }

  Future<List<SupportKnowledgeArticle>> fetchKnowledgeArticles() async {
    return _apiClient.get<List<SupportKnowledgeArticle>>(
      ApiEndpoints.knowledgeHub,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) => SupportKnowledgeArticle.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(growable: false);
      },
    );
  }

  Future<List<VendorSupportTicket>> fetchTickets({
    String? status,
    String? category,
    String? search,
  }) async {
    return _apiClient.get<List<VendorSupportTicket>>(
      ApiEndpoints.vendorSupportTickets,
      queryParameters: <String, dynamic>{
        if (status != null && status.isNotEmpty && status != 'ALL')
          'status': status,
        if (category != null && category.isNotEmpty && category != 'ALL')
          'category': category,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) => VendorSupportTicket.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false);
      },
    );
  }

  Future<VendorSupportTicket> fetchTicketById(String ticketId) {
    return _apiClient.get<VendorSupportTicket>(
      ApiEndpoints.vendorSupportTicketDetail(ticketId),
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorSupportTicket.fromJson(map);
      },
    );
  }

  Future<SupportAttachment> uploadAttachment({
    required Uint8List bytes,
    required String fileName,
  }) {
    final formData = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    return _apiClient.uploadMultipart<SupportAttachment>(
      ApiEndpoints.vendorSupportAttachments,
      formData: formData,
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return SupportAttachment.fromJson(map);
      },
    );
  }

  Future<VendorSupportTicket> createTicket(
    CreateSupportTicketPayload payload,
  ) {
    return _apiClient.post<VendorSupportTicket>(
      ApiEndpoints.vendorSupportTickets,
      data: payload.toJson(),
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorSupportTicket.fromJson(map);
      },
    );
  }

  Future<SupportTicketMessage> addTicketMessage({
    required String ticketId,
    required String text,
    List<SupportAttachment> attachments = const <SupportAttachment>[],
  }) {
    return _apiClient.post<SupportTicketMessage>(
      ApiEndpoints.vendorSupportTicketMessages(ticketId),
      data: <String, dynamic>{
        'text': text.trim(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
      },
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return SupportTicketMessage.fromJson(map);
      },
    );
  }
}
